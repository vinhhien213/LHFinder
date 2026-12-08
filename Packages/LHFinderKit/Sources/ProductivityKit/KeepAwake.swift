import Foundation
import IOKit.pwr_mgt

/// Keeps the Mac and its display awake, for a duration or until stopped.
public final class KeepAwake {
    public static let reason = "LHFinder Keep Awake"
    private var assertionIDs: [IOPMAssertionID] = []
    private var timer: DispatchSourceTimer?
    private(set) public var endsAt: Date?

    public init() {}

    deinit { stop() }

    public var isActive: Bool { !assertionIDs.isEmpty }

    /// Starts (or restarts) keeping awake. `duration == nil` means until `stop()`.
    /// - Throws: `KeepAwakeError.cannotCreateAssertion` if the system refuses.
    public func start(duration: TimeInterval? = nil, onFinish: (() -> Void)? = nil) throws {
        stop()
        for type in [kIOPMAssertionTypePreventUserIdleSystemSleep, kIOPMAssertionTypePreventUserIdleDisplaySleep] {
            var id = IOPMAssertionID(0)
            guard IOPMAssertionCreateWithName(type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), Self.reason as CFString, &id) == kIOReturnSuccess else {
                stop()
                throw KeepAwakeError.cannotCreateAssertion
            }
            assertionIDs.append(id)
        }
        guard let duration else { return }
        endsAt = Date().addingTimeInterval(duration)
        let source = DispatchSource.makeTimerSource(queue: .main)
        source.schedule(deadline: .now() + duration)
        source.setEventHandler { [weak self] in
            self?.stop()
            onFinish?()
        }
        source.resume()
        timer = source
    }

    public func stop() {
        timer?.cancel()
        timer = nil
        endsAt = nil
        assertionIDs.forEach { IOPMAssertionRelease($0) }
        assertionIDs = []
    }
}

public enum KeepAwakeError: Error, LocalizedError, Equatable {
    case cannotCreateAssertion

    public var errorDescription: String? { "Không bật được chế độ giữ máy thức." }
}
