import AppKit
import SwiftUI

private final class LayoutPanel: NSPanel {
    var onFinish: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { onFinish?() }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onFinish?() }
        else { super.keyDown(with: event) }
    }
}

@MainActor
final class MonitorLayoutOverlay {
    private var panel: LayoutPanel?
    private(set) var displayID: CGDirectDisplayID?
    private(set) var displayFrame: CGRect?

    func show(on screen: NSScreen, model: AppModel) {
        close()
        displayID = screen.displayID
        displayFrame = screen.frame
        let panel = LayoutPanel(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        panel.title = "Monitor Fit — Edit on monitor"
        panel.setFrame(screen.frame, display: false)
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue+2)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.onFinish = { [weak model] in model?.finishMonitorEditing() }
        panel.contentView = NSHostingView(rootView: MonitorLayoutView(size: screen.frame.size).environmentObject(model))
        self.panel = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        panel?.onFinish = nil
        panel?.orderOut(nil)
        panel?.close()
        panel = nil
        displayID = nil
        displayFrame = nil
    }
}

private struct MonitorLayoutView: View {
    @EnvironmentObject var model: AppModel
    let size: CGSize
    var body: some View {
        ZStack(alignment: .top) {
            LayoutCanvas(size: size, onMonitor: true)
            VStack(spacing: 10) {
                HStack(spacing: 16) {
                    Label("Fit your monitor", systemImage: "display").font(.headline)
                    Picker("Adjust", selection: $model.region) {
                        ForEach(Region.allCases) { Text($0.title).tag($0) }
                    }.pickerStyle(.segmented).frame(width: 290)
                    Text("Drag corners to resize").foregroundStyle(.secondary)
                    Button("Done · Esc") { model.finishMonitorEditing() }.keyboardShortcut(.escape, modifiers: [])
                    Button("Start desktop") { Task { await model.start() } }
                        .buttonStyle(.borderedProminent).disabled(!model.canStart)
                }
                if model.layout.overlaps {
                    Label("The desktop extends behind your MacBook.", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                } else if !model.screenPermission || !model.inputPermission {
                    Text("Finish editing, then allow Screen Recording and Accessibility in the editor to start the desktop.").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            .padding(.top, 30)
            .padding(.horizontal, 24)
        }
        .frame(width: size.width, height: size.height)
        .onExitCommand { model.finishMonitorEditing() }
    }
}
