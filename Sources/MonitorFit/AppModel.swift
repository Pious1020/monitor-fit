import AppKit
import Combine
import NativeDisplayBridge

struct DisplayInfo: Identifiable, Equatable {
    let id: CGDirectDisplayID
    let name: String
    let storageKey: String
}

extension NSScreen {
    var displayID: CGDirectDisplayID { (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0 }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var displays: [DisplayInfo] = []
    @Published var displayID: CGDirectDisplayID = 0
    @Published var pictureScale = 0.9
    @Published var minimumScale = 0.75
    @Published var maximumScale = 1.0
    @Published var isSupported = false
    @Published var isRunning = false
    @Published var isBusy = false
    @Published var secondsRemaining = 0
    @Published var error: String?
    @Published var status = "Choose a size, then preview it on your monitor."
    let session = DesktopSession()
    private var screenObserver: NSObjectProtocol?
    private var timer: Timer?
    private var restoreAt: Date?
    private var resizeTask: Task<Void, Never>?
    var display: DisplayInfo? { displays.first { $0.id == displayID } }
    var isPreviewing: Bool { isRunning && restoreAt != nil }
    var canStart: Bool { isSupported && !isRunning && !isBusy }

    init() {
        refreshDisplays()
        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshDisplays() }
        }
    }

    func refreshDisplays() {
        displays = NSScreen.screens.filter { CGDisplayIsBuiltin($0.displayID) == 0 && CGDisplayVendorNumber($0.displayID) != 0x4D46 }.map {
            DisplayInfo(id: $0.displayID, name: $0.localizedName, storageKey: CFUUIDCreateString(nil, CGDisplayCreateUUIDFromDisplayID($0.displayID).takeRetainedValue()) as String)
        }
        if !displays.contains(where: { $0.id == displayID }) {
            if isRunning { timer?.invalidate(); timer = nil; restoreAt = nil; secondsRemaining = 0; error = "The monitor disconnected. Reconnect it and use Restore original size."; return }
            let preferred = UserDefaults.standard.string(forKey: "preferredDisplay")
            selectDisplay(displays.first(where: { $0.storageKey == preferred })?.id ?? displays.first?.id ?? 0)
        }
    }

    func selectDisplay(_ id: CGDirectDisplayID) {
        guard !isRunning && !isBusy else { return }
        resizeTask?.cancel(); resizeTask = nil
        displayID = id; isSupported = false; error = nil
        guard let display else { status = "Connect an external monitor to begin."; return }
        UserDefaults.standard.set(display.storageKey, forKey: "preferredDisplay")
        do {
            let control = try MFNativeDisplayControl(displayID: id)
            minimumScale = control.minimumScale; maximumScale = control.maximumScale
            let preferred = UserDefaults.standard.object(forKey: "nativeScale.\(display.storageKey)") as? Double ?? 0.9
            pictureScale = min(maximumScale, max(minimumScale, preferred))
            isSupported = true
            status = "Choose a size, then preview it on your monitor."
        } catch { self.error = error.localizedDescription }
    }

    func start() async {
        guard canStart else { return }
        error = nil; isBusy = true
        defer { isBusy = false }
        do {
            try session.start(displayID: displayID, scale: pictureScale)
            isRunning = true
            armPreview()
            status = "Keep this size if it looks right. Otherwise it restores automatically."
        } catch {
            self.error = error.localizedDescription
            do { try session.stop() }
            catch { self.error = "The display setting could not be restored: \(error.localizedDescription)"; isRunning = true }
        }
    }

    private func armPreview() {
        restoreAt = Date().addingTimeInterval(20)
        secondsRemaining = 20
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self, let end = self.restoreAt else { return }
                    self.secondsRemaining = max(0, Int(ceil(end.timeIntervalSinceNow)))
                    if self.secondsRemaining == 0 { await self.stop() }
                }
            }
    }

    /// Coalesce edits while dragging. Normal desktop rendering never goes through
    /// the app; the only work here is changing the system's underscan setting.
    func adjustScale(_ value: Double) {
        guard isSupported, !isBusy, value.isFinite else { return }
        let next = min(maximumScale, max(minimumScale, (value * 100).rounded() / 100))
        guard next != pictureScale else { return }
        pictureScale = next
        guard resizeTask == nil else { return }
        resizeTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(65))
            guard !Task.isCancelled, let self else { return }
            self.resizeTask = nil
            if !self.isRunning { await self.start(); return }
            self.armPreview()
            self.isBusy = true
            defer { self.isBusy = false }
            do {
                try self.session.resize(scale: self.pictureScale)
                self.error = nil
            } catch { self.error = error.localizedDescription }
        }
    }

    func keepSize() {
        guard isPreviewing else { return }
        // Apply the last drag value before saving it, even inside the debounce.
        resizeTask?.cancel(); resizeTask = nil
        do { try session.resize(scale: pictureScale) }
        catch { self.error = error.localizedDescription; return }
        timer?.invalidate(); timer = nil; restoreAt = nil; secondsRemaining = 0
        status = "Native sizing is active. Your original size returns when you quit."
        if let display { UserDefaults.standard.set(pictureScale, forKey: "nativeScale.\(display.storageKey)") }
    }

    func stop() async {
        guard !isBusy else { return }
        resizeTask?.cancel(); resizeTask = nil
        timer?.invalidate(); timer = nil; restoreAt = nil; secondsRemaining = 0
        isBusy = true
        defer { isBusy = false }
        do {
            try session.stop()
            isRunning = false; error = nil
            status = "Original picture size restored."
            refreshDisplays()
        } catch { self.error = error.localizedDescription }
    }
}
