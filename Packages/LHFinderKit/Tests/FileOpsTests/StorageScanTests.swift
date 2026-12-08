import XCTest
@testable import FileOps

final class StorageScanTests: XCTestCase {
    private let fm = FileManager.default
    private var root: URL!

    override func setUpWithError() throws {
        root = fm.temporaryDirectory.appendingPathComponent("lh-storage-\(UUID().uuidString)")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: root) }

    private func file(_ path: String, kilobytes: Int) throws {
        let url = root.appendingPathComponent(path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(count: kilobytes * 1024).write(to: url)
    }

    func testFolderSizeIsTheSumOfItsChildrenAndChildrenAreSortedLargestFirst() throws {
        try file("small.bin", kilobytes: 16); try file("big/a.bin", kilobytes: 400); try file("big/b.bin", kilobytes: 100)
        let tree = try StorageScan.scan(root)
        XCTAssertEqual(tree.children.map(\.name), ["big", "small.bin"])
        XCTAssertGreaterThanOrEqual(tree.size, tree.children.reduce(0) { $0 + $1.size }, "a folder is at least the sum of its children")
        let big = try XCTUnwrap(tree.children.first)
        XCTAssertEqual(big.children.map(\.name), ["a.bin", "b.bin"])
        XCTAssertGreaterThanOrEqual(big.size, 500 * 1024)
        XCTAssertGreaterThan(tree.size, big.size)
    }

    func testDepthLimitSumsDeeperFoldersWithoutListingThem() throws {
        try file("a/b/c/deep.bin", kilobytes: 300)
        let full = try StorageScan.scan(root, depth: 5)
        let shallow = try StorageScan.scan(root, depth: 1)
        XCTAssertEqual(shallow.size, full.size)
        XCTAssertEqual(shallow.children.count, 1)
        XCTAssertTrue(shallow.children[0].children.isEmpty, "depth 1 keeps `a` but not its children")
        XCTAssertGreaterThanOrEqual(shallow.children[0].size, 300 * 1024)
    }

    func testSymlinksAreNotFollowed() throws {
        try file("target/huge.bin", kilobytes: 2000)
        try fm.createDirectory(at: root.appendingPathComponent("holder"), withIntermediateDirectories: true)
        try fm.createSymbolicLink(at: root.appendingPathComponent("holder/link"), withDestinationURL: root.appendingPathComponent("target"))
        let holder = try XCTUnwrap(try StorageScan.scan(root).children.first { $0.name == "holder" })
        XCTAssertLessThan(holder.size, 100 * 1024)
    }

    func testAFileIsALeafWithItsOwnSize() throws {
        try file("one.bin", kilobytes: 64)
        let node = try StorageScan.scan(root.appendingPathComponent("one.bin"))
        XCTAssertFalse(node.isDirectory)
        XCTAssertGreaterThanOrEqual(node.size, 64 * 1024)
    }

    func testScanningChangesNothing() throws {
        try file("a.bin", kilobytes: 8)
        _ = try StorageScan.scan(root)
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: root.path), ["a.bin"])
    }

    func testCancellationStopsTheScan() async throws {
        try file("a/b/c.bin", kilobytes: 8)
        let root = self.root!
        let task = Task { () -> StorageNode in
            withUnsafeCurrentTask { $0?.cancel() }
            return try StorageScan.scan(root)
        }
        let result = await task.result
        XCTAssertThrowsError(try result.get()) { XCTAssertTrue($0 is CancellationError) }
    }
}
