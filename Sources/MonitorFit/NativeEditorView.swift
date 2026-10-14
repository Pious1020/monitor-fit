import AppKit
import SwiftUI

struct NativeEditorView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Label("NATIVE DISPLAY SIZING", systemImage: "display")
                    .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                Text("Drag a corner. Fit your screen.")
                    .font(.system(size: 27, weight: .semibold))
                Text("The whole desktop resizes on your monitor as you drag.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            NativeSizeCanvas(scale: model.pictureScale) { model.adjustScale($0) }
                .frame(height: 248)
                .disabled(!model.isSupported || model.isBusy)
            HStack(alignment: .firstTextBaseline) {
                Text("\(Int((model.pictureScale*100).rounded()))%")
                    .font(.system(size: 30, weight: .medium, design: .rounded)).monospacedDigit()
                Text("of the full picture").font(.callout).foregroundStyle(.secondary)
                Spacer()
                if model.displayID != 0 {
                    let bounds = CGDisplayBounds(model.displayID)
                    Text("\(Int((bounds.width * model.pictureScale).rounded())) × \(Int((bounds.height * model.pictureScale).rounded()))")
                        .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            VStack(spacing: 6) {
                Slider(value: Binding(get: { model.pictureScale }, set: { model.adjustScale($0) }), in: model.minimumScale...model.maximumScale, step: 0.01)
                    .accessibilityLabel("Native picture size")
                HStack {
                    Text("\(Int((model.minimumScale*100).rounded()))% · smallest supported")
                    Spacer()
                    Text("100% · full size")
                }.font(.caption).foregroundStyle(.secondary)
            }.disabled(!model.isSupported || model.isBusy)
            VStack(alignment: .leading, spacing: 10) {
                if let error = model.error {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange).textSelection(.enabled)
                } else {
                    Text(model.isPreviewing ? "Restoring in \(model.secondsRemaining) seconds…" : model.status)
                        .foregroundStyle(model.isRunning ? .primary : .secondary)
                }
                HStack {
                    if model.isPreviewing {
                        Button("Keep this size") { model.keepSize() }.buttonStyle(.borderedProminent)
                    } else if !model.isRunning {
                        Button("Preview size") { Task { await model.start() } }
                            .buttonStyle(.borderedProminent).disabled(!model.canStart)
                    }
                    if model.isRunning {
                        Button("Restore original size") { Task { await model.stop() } }.disabled(model.isBusy)
                    }
                    Spacer()
                    if model.isBusy { ProgressView().controlSize(.small) }
                }.controlSize(.large)
            }.font(.callout)
            Divider()
            Text("Native sizing scales from the center. The black borders are outside the desktop, so they cannot contain widgets. Picture positioning is unavailable through this display control.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(28)
        .frame(width: 640)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Monitor", selection: Binding(get: { model.displayID }, set: model.selectDisplay)) {
                    ForEach(model.displays) { Text($0.name).tag($0.id) }
                }.frame(width: 210).disabled(model.isRunning || model.isBusy)
            }
        }
    }
}

/// This is a sizing control, not a captured desktop. Its corners change the
/// native system setting; no image stream or pointer interception is involved.
private struct NativeSizeCanvas: View {
    let scale: Double
    let onChange: (Double) -> Void
    @State private var dragStart: Double?

    var body: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width - 32, (proxy.size.height - 28) * 16 / 9)
            let size = CGSize(width: width, height: width * 9 / 16)
            let desktop = CGSize(width: size.width * scale, height: size.height * scale)
            ZStack {
                RoundedRectangle(cornerRadius: 9).fill(Color.black)
                    .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(.white.opacity(0.15)) }
                    .frame(width: size.width, height: size.height)
                ZStack(alignment: .top) {
                    Rectangle().fill(Color(white: 0.20))
                    HStack(spacing: 6) {
                        Image(systemName: "apple.logo")
                        RoundedRectangle(cornerRadius: 2).frame(width: 30, height: 3)
                        Spacer()
                        Image(systemName: "wifi")
                        RoundedRectangle(cornerRadius: 2).frame(width: 24, height: 3)
                    }.font(.system(size: 8)).foregroundStyle(.white.opacity(0.65)).padding(9)
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color(white: 0.30)).overlay {
                            Image(systemName: "macwindow").font(.system(size: 25, weight: .light)).foregroundStyle(.white.opacity(0.6))
                        }.frame(width: desktop.width * 0.46, height: desktop.height * 0.44)
                        .position(x: desktop.width / 2, y: desktop.height / 2)
                }
                .frame(width: desktop.width, height: desktop.height)
                .overlay { Rectangle().strokeBorder(Color.accentColor.opacity(0.8), lineWidth: 1) }
                ForEach(Corner.allCases, id: \.rawValue) { corner in
                    Circle().fill(.white)
                        .overlay { Circle().strokeBorder(Color.accentColor, lineWidth: 2) }
                        .frame(width: 13, height: 13)
                        .padding(8).contentShape(Rectangle())
                        .position(x: size.width/2 + (corner.isLeft ? -1 : 1)*desktop.width/2,
                                  y: size.height/2 + (corner.isTop ? -1 : 1)*desktop.height/2)
                        .gesture(DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                if dragStart == nil { dragStart = scale }
                                onChange(NativeSizing.scale(start: dragStart ?? scale, corner: corner, translation: value.translation, canvas: size))
                            }
                            .onEnded { _ in dragStart = nil })
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(corner.accessibilityName) picture resize handle")
                        .accessibilityValue("\(Int((scale * 100).rounded())) percent")
                        .accessibilityAdjustableAction { direction in
                            switch direction {
                            case .increment: onChange(scale + 0.01)
                            case .decrement: onChange(scale - 0.01)
                            @unknown default: break
                            }
                        }
                }
                .frame(width: size.width, height: size.height)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

extension Corner {
    var accessibilityName: String {
        switch self {
        case .topLeft: "Top left"
        case .topRight: "Top right"
        case .bottomLeft: "Bottom left"
        case .bottomRight: "Bottom right"
        }
    }
}
