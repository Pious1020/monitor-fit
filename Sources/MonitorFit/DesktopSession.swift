import AppKit
import NativeDisplayBridge

/// Native display sizing only. There is no streamed desktop or pointer routing.
@MainActor
final class DesktopSession {
    private var control: MFNativeDisplayControl?
    private(set) var targetID: CGDirectDisplayID?
    var originalScale: Double? { control?.originalScale }

    func start(displayID: CGDirectDisplayID, scale: Double) throws {
        let control = try MFNativeDisplayControl(displayID: displayID)
        // Retain the original setting before any write, including partial failures.
        self.control = control
        targetID = displayID
        try control.setScale(scale)
    }

    func stop() throws {
        guard let control else { return }
        try control.restore()
        self.control = nil
        targetID = nil
    }

    func resize(scale: Double) throws {
        guard let control else { return }
        try control.setScale(scale)
    }
}
