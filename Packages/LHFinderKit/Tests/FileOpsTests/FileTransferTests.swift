import XCTest
@testable import FileOps

private final class TrashFake: Trashing {
    let dir: URL
    private(set) var trashed: [URL] = []
    init(dir: URL) { self.dir = dir }

    func trash(_ url: URL) throws -> URL {
        let target = dir.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)
        try FileManager.default.moveItem(at: url, to: target)
        trashed.append(target)
        return target
    }
}

private struct FailingTrash: Trashing {
    func trash(_ url: URL) throws -> URL { throw CocoaError(.fileWriteNoPermission) }
}

final class FileTransferTests: XCTestCase {
    private let fm = FileManager.default
    private var root: URL!, src: URL!, dst: URL!, trashDir: URL!
    private var trash: TrashFake!

    override func setUpWithError() throws {
        root = fm.temporaryDirectory.appendingPathComponent("lh-transfer-\(UUID().uuidString)")
        src = root.appendingPathComponent("src")
        dst = root.appendingPathComponent("dst")
        trashDir = root.appendingPathComponent("trash")
        for dir in [src!, dst!, trashDir!] { try fm.createDirectory(at: dir, withIntermediateDirectories: true) }
        trash = TrashFake(dir: trashDir)
    }

    override func tearDownWithError() throws {
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dst.path)
        try? fm.removeItem(at: root)
    }

    @discardableResult
    private func file(_ name: String, in dir: URL? = nil, _ text: String = "x") throws -> URL {
        let url = (dir ?? src).appendingPathComponent(name)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func exists(_ url: URL) -> Bool { fm.fileExists(atPath: url.path) }
    private func text(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }
    private func names(_ dir: URL) throws -> [String] { try fm.contentsOfDirectory(atPath: dir.path).sorted() }

    private func run(_ kind: TransferKind, _ sources: [URL], into folder: URL? = nil, policy: ConflictPolicy = .keepBoth) throws -> [TransferItem] {
        let plan = try FileTransfer.plan(sources: sources, into: folder ?? dst, kind: kind, onConflict: policy)
        return try FileTransfer.perform(plan, trash: trash)
    }

    // MARK: happy paths

    func testCopyKeepsTheSourceAndCreatesTheDestination() throws {
        let a = try file("a.txt", "hello")
        let done = try run(.copy, [a])
        XCTAssertEqual(done.map(\.destination), [dst.appendingPathComponent("a.txt")])
        XCTAssertEqual(try text(a), "hello")
        XCTAssertEqual(try text(dst.appendingPathComponent("a.txt")), "hello")
    }

    func testMoveRemovesTheSourceFromItsOldFolder() throws {
        let a = try file("a.txt", "hello")
        _ = try run(.move, [a])
        XCTAssertFalse(exists(a))
        XCTAssertEqual(try text(dst.appendingPathComponent("a.txt")), "hello")
    }

    func testCopyFolderRecursively() throws {
        let folder = src.appendingPathComponent("docs")
        try fm.createDirectory(at: folder.appendingPathComponent("inner"), withIntermediateDirectories: true)
        try "deep".write(to: folder.appendingPathComponent("inner/b.txt"), atomically: true, encoding: .utf8)
        _ = try run(.copy, [folder])
        XCTAssertEqual(try text(dst.appendingPathComponent("docs/inner/b.txt")), "deep")
    }

    func testCopyKeepsTheModificationDate() throws {
        let a = try file("a.txt")
        let old = Date(timeIntervalSince1970: 1_000_000_000)
        try fm.setAttributes([.modificationDate: old], ofItemAtPath: a.path)
        _ = try run(.copy, [a])
        let attrs = try fm.attributesOfItem(atPath: dst.appendingPathComponent("a.txt").path)
        XCTAssertEqual((attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0, old.timeIntervalSince1970, accuracy: 1)
    }

    func testSymlinkIsCopiedAsASymlink() throws {
        let target = try file("real.txt")
        let link = src.appendingPathComponent("link.txt")
        try fm.createSymbolicLink(at: link, withDestinationURL: target)
        _ = try run(.copy, [link])
        XCTAssertNotNil(try? fm.destinationOfSymbolicLink(atPath: dst.appendingPathComponent("link.txt").path))
    }

    func testDuplicateSourcesAreDropped() throws {
        let a = try file("a.txt")
        let plan = try FileTransfer.plan(sources: [a, a], into: dst, kind: .copy)
        XCTAssertEqual(plan.items.count, 1)
    }

    // MARK: conflicts

    func testKeepBothNamesFollowTheSequence() throws {
        try file("a.txt", in: dst, "old")
        let a = try file("a.txt", "new1")
        _ = try run(.copy, [a])
        try "new2".write(to: a, atomically: true, encoding: .utf8)
        _ = try run(.copy, [a])
        XCTAssertEqual(try names(dst), ["a 2.txt", "a 3.txt", "a.txt"])
        XCTAssertEqual(try text(dst.appendingPathComponent("a.txt")), "old")
    }

    func testKeepBothNamesAFolderWithoutAnExtension() throws {
        try fm.createDirectory(at: dst.appendingPathComponent("docs"), withIntermediateDirectories: true)
        let folder = src.appendingPathComponent("docs")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        _ = try run(.copy, [folder])
        XCTAssertEqual(try names(dst), ["docs", "docs 2"])
    }

    func testSkipPolicyListsConflictsAndTouchesNothing() throws {
        try file("a.txt", in: dst, "old")
        let a = try file("a.txt", "new"), b = try file("b.txt")
        let plan = try FileTransfer.plan(sources: [a, b], into: dst, kind: .copy, onConflict: .skip)
        XCTAssertEqual(plan.skipped, [a])
        XCTAssertEqual(plan.items.map(\.source), [b])
        XCTAssertEqual(try names(dst), ["a.txt"])
    }

    func testReplaceSendsTheExistingFileToTheTrash() throws {
        try file("a.txt", in: dst, "old")
        let a = try file("a.txt", "new")
        let done = try run(.copy, [a], policy: .replace)
        XCTAssertEqual(try text(dst.appendingPathComponent("a.txt")), "new")
        let trashed = try XCTUnwrap(done.first?.replacedTrashURL)
        XCTAssertEqual(try text(trashed), "old")
        XCTAssertEqual(trash.trashed, [trashed])
    }

    // MARK: plan failures happen before anything changes

    func testMissingSourceFailsThePlanBeforeTouchingAnything() throws {
        let a = try file("a.txt")
        let ghost = src.appendingPathComponent("ghost.txt")
        XCTAssertThrowsError(try FileTransfer.plan(sources: [a, ghost], into: dst, kind: .move)) {
            XCTAssertEqual($0 as? FileOpsError, .sourceMissing(ghost))
        }
        XCTAssertTrue(exists(a))
        XCTAssertEqual(try names(dst), [])
    }

    func testDestinationThatIsAFileIsRejected() throws {
        let a = try file("a.txt")
        let notAFolder = try file("plain.txt", in: dst)
        XCTAssertThrowsError(try FileTransfer.plan(sources: [a], into: notAFolder, kind: .copy)) {
            XCTAssertEqual($0 as? FileOpsError, .destinationNotAFolder(notAFolder))
        }
    }

    func testDestinationThatIsNotWritableIsRejected() throws {
        let a = try file("a.txt")
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dst.path)
        XCTAssertThrowsError(try FileTransfer.plan(sources: [a], into: dst, kind: .copy)) {
            XCTAssertEqual($0 as? FileOpsError, .destinationNotWritable(dst))
        }
    }

    func testFolderCannotGoIntoItselfOrItsSubfolder() throws {
        let folder = src.appendingPathComponent("docs")
        let sub = folder.appendingPathComponent("sub")
        try fm.createDirectory(at: sub, withIntermediateDirectories: true)
        for target in [folder, sub] {
            XCTAssertThrowsError(try FileTransfer.plan(sources: [folder], into: target, kind: .copy)) {
                XCTAssertEqual($0 as? FileOpsError, .insideItself(folder))
            }
        }
    }

    func testMoveIntoTheSameFolderIsRejected() throws {
        let a = try file("a.txt")
        XCTAssertThrowsError(try FileTransfer.plan(sources: [a], into: src, kind: .move)) {
            XCTAssertEqual($0 as? FileOpsError, .sameFolder(a))
        }
    }

    func testCaseVariantOfItsOwnFolderIsStillInsideItself() throws {
        let folder = src.appendingPathComponent("Docs")
        try fm.createDirectory(at: folder.appendingPathComponent("sub"), withIntermediateDirectories: true)
        let variant = src.appendingPathComponent("docs/sub")
        try XCTSkipUnless(fm.fileExists(atPath: variant.path), "this volume is case-sensitive")
        XCTAssertThrowsError(try FileTransfer.plan(sources: [folder], into: variant, kind: .copy)) {
            XCTAssertEqual($0 as? FileOpsError, .insideItself(folder))
        }
    }

    func testCaseVariantOfTheSameFolderIsStillTheSameFolder() throws {
        let a = try file("a.txt")
        let variant = root.appendingPathComponent("SRC")
        try XCTSkipUnless(fm.fileExists(atPath: variant.path), "this volume is case-sensitive")
        XCTAssertThrowsError(try FileTransfer.plan(sources: [a], into: variant, kind: .move)) {
            XCTAssertEqual($0 as? FileOpsError, .sameFolder(a))
        }
    }

    func testCopyWithReplaceIntoItsOwnFolderNeverTrashesTheSource() throws {
        let a = try file("a.txt", "keep me")
        let done = try run(.copy, [a], into: src, policy: .replace)
        XCTAssertEqual(done.map(\.destination.lastPathComponent), ["a 2.txt"])
        XCTAssertEqual(try text(a), "keep me")
        XCTAssertTrue(trash.trashed.isEmpty)
    }

    // MARK: all or nothing

    func testFailureOnTheThirdItemRollsBackACopy() throws {
        let files = try (1...5).map { try file("f\($0).txt") }
        let plan = try FileTransfer.plan(sources: files, into: dst, kind: .copy)
        try fm.removeItem(at: files[2])
        XCTAssertThrowsError(try FileTransfer.perform(plan, trash: trash)) {
            XCTAssertEqual($0 as? FileOpsError, .sourceMissing(files[2]))
        }
        XCTAssertEqual(try names(dst), [])
        XCTAssertEqual(try names(src), ["f1.txt", "f2.txt", "f4.txt", "f5.txt"])
    }

    func testFailureOnTheThirdItemRollsBackAMove() throws {
        let files = try (1...5).map { try file("f\($0).txt") }
        let plan = try FileTransfer.plan(sources: files, into: dst, kind: .move)
        try fm.removeItem(at: files[2])
        XCTAssertThrowsError(try FileTransfer.perform(plan, trash: trash))
        XCTAssertEqual(try names(dst), [])
        XCTAssertEqual(try names(src), ["f1.txt", "f2.txt", "f4.txt", "f5.txt"])
    }

    func testWhenTheRollbackItselfFailsTheErrorListsWhatIsLeftBehind() throws {
        let files = try (1...3).map { try file("f\($0).txt") }
        let plan = try FileTransfer.plan(sources: files, into: dst, kind: .copy)
        try fm.removeItem(at: files[2])
        XCTAssertThrowsError(try FileTransfer.perform(plan, trash: FailingTrash())) {
            guard case .rollbackIncomplete(let left)? = $0 as? FileOpsError else { return XCTFail("got \($0)") }
            XCTAssertEqual(Set(left.map(\.lastPathComponent)), ["f1.txt", "f2.txt"])
        }
        XCTAssertEqual(try names(dst), ["f1.txt", "f2.txt"])
    }

    func testCancellingRollsBackTheItemsAlreadyDone() async throws {
        let files = try (1...4).map { try file("f\($0).txt") }
        let plan = try FileTransfer.plan(sources: files, into: dst, kind: .copy)
        let trash = self.trash!
        let task = Task { () -> [TransferItem] in
            var count = 0
            return try FileTransfer.perform(plan, trash: trash) { _ in
                count += 1
                if count == 2 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        let result = await task.result
        XCTAssertThrowsError(try result.get()) { XCTAssertTrue($0 is CancellationError) }
        XCTAssertEqual(try names(dst), [])
    }

    // MARK: undo

    func testUndoOfACopySendsTheCopiesToTheTrash() throws {
        let a = try file("a.txt")
        let done = try run(.copy, [a])
        try FileTransfer.undo(done, kind: .copy, trash: trash)
        XCTAssertEqual(try names(dst), [])
        XCTAssertTrue(exists(a))
        XCTAssertEqual(trash.trashed.count, 1)
    }

    func testUndoOfAMoveBringsTheFilesBack() throws {
        let a = try file("a.txt", "hello")
        let done = try run(.move, [a])
        try FileTransfer.undo(done, kind: .move, trash: trash)
        XCTAssertEqual(try text(a), "hello")
        XCTAssertEqual(try names(dst), [])
    }

    func testUndoOfAReplaceRestoresTheOldFile() throws {
        try file("a.txt", in: dst, "old")
        let a = try file("a.txt", "new")
        let done = try run(.copy, [a], policy: .replace)
        try FileTransfer.undo(done, kind: .copy, trash: trash)
        XCTAssertEqual(try text(dst.appendingPathComponent("a.txt")), "old")
    }

    func testUndoIsRefusedWhenTheCreatedFileWasChanged() throws {
        let a = try file("a.txt", "hello")
        let done = try run(.copy, [a])
        let copy = dst.appendingPathComponent("a.txt")
        try "hello, edited later".write(to: copy, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try FileTransfer.undo(done, kind: .copy, trash: trash)) {
            XCTAssertEqual($0 as? FileOpsError, .changedSinceTransfer(copy))
        }
        XCTAssertEqual(try text(copy), "hello, edited later")
        XCTAssertTrue(trash.trashed.isEmpty)
    }

    func testMovingSystemAndHomeFoldersIsRefusedButCopyingIsAllowed() throws {
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent("lh-deny-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dest) }
        let home = FileManager.default.homeDirectoryForCurrentUser
        for path in ["/System", "/Applications", "/Users", "/Library", home.path, home.appendingPathComponent("Documents").path,
                     home.appendingPathComponent("Library").path, "/usr"] where FileManager.default.fileExists(atPath: path) {
            XCTAssertThrowsError(try FileTransfer.plan(sources: [URL(fileURLWithPath: path)], into: dest, kind: .move), path) {
                XCTAssertEqual($0 as? FileOpsError, .protectedItem(URL(fileURLWithPath: path)))
            }
        }
        XCTAssertNoThrow(try FileTransfer.plan(sources: [home.appendingPathComponent("Documents")], into: dest, kind: .copy))
    }
}
