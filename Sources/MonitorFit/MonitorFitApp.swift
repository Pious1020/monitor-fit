import AppKit
import SwiftUI

@main
struct MonitorFitApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("Monitor Fit", id: "editor") {
            NativeEditorView().environmentObject(model)
                .onAppear { delegate.model = model }
        }
        .defaultSize(width: 640, height: 680)
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Restore original size") { Task { await model.stop() } }
                    .keyboardShortcut(.escape, modifiers: [.command, .option, .control])
                    .disabled(!model.isRunning)
            }
        }
        MenuBarExtra("Monitor Fit", systemImage: "display") {
            MenuContents().environmentObject(model)
        }
    }
}

struct MenuContents: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Text(model.isRunning ? "Native sizing is active" : "Monitor Fit")
        Button("Show controls…") { openWindow(id: "editor"); NSApp.activate(ignoringOtherApps: true) }
        if model.isPreviewing { Button("Keep this size") { model.keepSize() } }
        if model.isRunning {
            Button("Restore original size") { Task { await model.stop() } }
        }
        Divider()
        Button("Quit Monitor Fit") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var model: AppModel?
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model else { return .terminateNow }
        // Restore the original native display setting before quitting.
        Task {
            while model.isBusy { try? await Task.sleep(for: .milliseconds(100)) }
            await model.stop()
            if model.isRunning {
                model.error = "Restore the display size before quitting, or retry Restore original size."
                sender.reply(toApplicationShouldTerminate: false)
                return
            }
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
