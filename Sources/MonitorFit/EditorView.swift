import SwiftUI

struct EditorView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Make room for your view.").font(.title2.weight(.semibold))
                        Text("Fit the desktop above your MacBook. Keep the rest useful.").foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                if let display = model.display {
                    LayoutCanvas(size: display.size).aspectRatio(display.size.width/display.size.height, contentMode: .fit)
                    HStack(spacing: 18) {
                        Label("Desktop", systemImage: "rectangle.inset.filled").foregroundStyle(.blue)
                        Label("MacBook overlap", systemImage: "laptopcomputer").foregroundStyle(.secondary)
                        Label("Widgets", systemImage: "square.grid.2x2")
                        Spacer()
                    }.font(.caption)
                    Text("Drag a region to move it. Drag its corner handles to resize.").font(.callout).foregroundStyle(.secondary)
                } else {
                    ContentUnavailableView("Connect an external monitor", systemImage: "display", description: Text("Your MacBook display stays available while Monitor Fit uses the external screen."))
                }
                Spacer(minLength: 0)
                if let error = model.error {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red).textSelection(.enabled)
                }
                HStack {
                    Label(model.isRunning ? "Desktop is live" : "Layout saved on this Mac", systemImage: model.isRunning ? "circle.inset.filled" : "checkmark.circle")
                        .font(.callout).foregroundStyle(model.isRunning ? .green : .secondary)
                    Spacer()
                    if model.isBusy { ProgressView().controlSize(.small) }
                    Button(model.isEditingOnMonitor ? "Finish monitor editing" : "Edit on monitor") {
                        if model.isEditingOnMonitor { model.finishMonitorEditing() }
                        else { Task { await model.editOnMonitor() } }
                    }.disabled(model.display == nil || model.isBusy)
                    if model.isRunning {
                        Button("Stop desktop") { Task { await model.stop() } }.buttonStyle(.borderedProminent)
                    } else {
                        Button("Start desktop") { Task { await model.start() } }.buttonStyle(.borderedProminent).disabled(!model.canStart)
                    }
                }
            }.padding(26).frame(maxWidth: .infinity)
            Divider()
            inspector.frame(width: 276).background(.background.secondary)
        }
        .frame(minWidth: 920, minHeight: 700)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Monitor", selection: Binding(get: { model.displayID }, set: { model.selectDisplay($0) })) {
                    ForEach(model.displays) { Text($0.name).tag($0.id) }
                }.frame(width: 240).disabled(model.isRunning || model.isBusy || model.isEditingOnMonitor)
            }
        }
    }

    private var inspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Adjust layout").font(.headline)
                    Picker("Region", selection: $model.region) {
                        ForEach(Region.allCases) { Text($0.title).tag($0) }
                    }.labelsHidden().pickerStyle(.segmented)
                    ForEach([("Left", "x"), ("Top", "y"), ("Width", "width"), ("Height", "height")], id: \.1) { label, key in
                        dimension(label, key: key)
                    }
                    if model.layout.overlaps {
                        Label("The desktop extends behind your MacBook.", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                    } else if model.desktopSize.width < 640 || model.desktopSize.height < 360 {
                        Text("Make the desktop at least 640 × 360 points.").font(.caption).foregroundStyle(.orange)
                    }
                    if model.display != nil { Text("Desktop: \(Int(model.desktopSize.width)) × \(Int(model.desktopSize.height)) points").font(.caption).foregroundStyle(.secondary).monospacedDigit() }
                }.disabled(model.isRunning || model.isBusy)
                Divider()
                VStack(alignment: .leading, spacing: 10) {
                    Text("Use the spare space").font(.headline)
                    ForEach(WidgetKind.allCases) { kind in
                        Toggle(isOn: Binding(get: { model.layout.widgets.contains(kind) }, set: { enabled in
                            if enabled { model.layout.widgets.append(kind) }
                            else { model.layout.widgets.removeAll { $0 == kind } }
                        })) { Label(kind.title, systemImage: kind.symbol) }
                    }
                    Text("Widgets fit around the desktop and the MacBook overlap. Small gaps stay black.").font(.caption).foregroundStyle(.secondary)
                }.disabled(model.isRunning || model.isBusy)
                Divider()
                VStack(alignment: .leading, spacing: 10) {
                    Text("Ready for the live desktop").font(.headline)
                    permissionRow("Screen recording", ready: model.screenPermission, action: model.requestScreenPermission)
                    permissionRow("Accessibility", ready: model.inputPermission, action: model.requestInputPermission)
                    Text("Screen recording displays the virtual desktop. Accessibility routes the pointer and moves your windows. Everything stays on this Mac.").font(.caption).foregroundStyle(.secondary)
                }
                Divider()
                Label("Stop anytime: ⌃⌥⌘ Esc", systemImage: "escape").font(.caption)
            }.padding(20)
        }
    }

    private func permissionRow(_ title: String, ready: Bool, action: @escaping () -> Void) -> some View {
        HStack {
            Image(systemName: ready ? "checkmark.circle.fill" : "circle").foregroundStyle(ready ? .green : .secondary)
            Text(title).font(.callout)
            Spacer()
            if !ready { Button("Allow", action: action).controlSize(.small) }
        }
    }

    private func dimension(_ label: String, key: String) -> some View {
        let rect = model.layout[model.region]
        let value = key == "x" ? rect.x : key == "y" ? rect.y : key == "width" ? rect.width : rect.height
        let upper = key == "x" ? 1-rect.width : key == "y" ? 1-rect.height : key == "width" ? 1-rect.x : 1-rect.y
        let lower = key == "width" ? 0.18 : key == "height" ? 0.16 : 0
        return VStack(spacing: 3) {
            HStack { Text(label); Spacer(); Text("\(Int((value*100).rounded()))%").foregroundStyle(.secondary).monospacedDigit() }.font(.caption)
            Slider(value: Binding(get: { value }, set: { new in
                var r = model.layout[model.region]
                switch key { case "x": r.x = new; case "y": r.y = new; case "width": r.width = new; default: r.height = new }
                model.layout[model.region] = r
            }), in: lower...max(lower+0.0001, upper)).accessibilityLabel("\(model.region.title) \(label)")
        }
    }
}

struct LayoutCanvas: View {
    @EnvironmentObject var model: AppModel
    let size: CGSize
    var onMonitor = false
    @State private var gestureStart: UnitRect?
    var body: some View {
        GeometryReader { proxy in
            let canvas = proxy.size
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: onMonitor ? 0 : 8).fill(onMonitor ? Color.black.opacity(0.52) : Color(white: 0.035))
                ForEach(model.layout.widgetPlacements(in: size), id: \.0) { kind, rect in
                    let r = CGRect(x: rect.minX/size.width*canvas.width, y: rect.minY/size.height*canvas.height, width: rect.width/size.width*canvas.width, height: rect.height/size.height*canvas.height)
                    Group {
                        if onMonitor { WidgetCard(kind: kind).allowsHitTesting(false) }
                        else {
                            RoundedRectangle(cornerRadius: 5).fill(.white.opacity(0.14)).overlay {
                                Label(kind.title, systemImage: kind.symbol).font(.system(size: 10)).lineLimit(1).foregroundStyle(.white.opacity(0.85)).padding(3)
                            }
                        }
                    }.frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY)
                }
                region(.desktop, in: canvas)
                region(.laptop, in: canvas)
            }
            .coordinateSpace(name: "monitor-layout")
        }.padding(onMonitor ? 0 : 8).background(Color.primary.opacity(onMonitor ? 0 : 0.2), in: RoundedRectangle(cornerRadius: 13))
            .disabled(model.isRunning || model.isBusy)
    }

    private func region(_ region: Region, in size: CGSize) -> some View {
        let unit = model.layout[region], rect = unit.rect(in: size), selected = model.region == region
        let color: Color = region == .desktop ? .blue : .gray
        return ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(region == .desktop ? Color(red: 0.13, green: 0.22, blue: 0.35).opacity(onMonitor ? 0.32 : 1) : Color(white: 0.23).opacity(onMonitor ? 0.9 : 1))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(color.opacity(selected ? 1 : 0.65), style: StrokeStyle(lineWidth: selected ? 2 : 1, dash: region == .laptop ? [5,3] : [])))
            VStack(spacing: 5) {
                Image(systemName: region == .desktop ? "macwindow" : "laptopcomputer").font(.title3)
                Text(region.title).font(.callout)
                if region == .desktop { Text("Apps, menu bar & Dock").font(.caption2).foregroundStyle(.white.opacity(0.6)) }
            }.foregroundStyle(.white).allowsHitTesting(false)
            ForEach(Corner.allCases, id: \.self) { corner in
                RoundedRectangle(cornerRadius: 2).fill(.white).frame(width: 9, height: 9)
                    .overlay(RoundedRectangle(cornerRadius: 2).stroke(color, lineWidth: 2))
                    .frame(width: 26, height: 26).contentShape(Rectangle())
                    .position(x: corner.isLeft ? 8 : rect.width-8, y: corner.isTop ? 8 : rect.height-8)
                    .highPriorityGesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("monitor-layout")).onChanged { value in
                        model.region = region
                        if gestureStart == nil { gestureStart = model.layout[region] }
                        model.layout[region] = gestureStart!.resized(corner: corner, delta: CGSize(width: value.translation.width/size.width, height: value.translation.height/size.height))
                    }.onEnded { _ in gestureStart = nil })
                    .accessibilityLabel("Resize \(region.title) \(corner.rawValue)")
            }
        }
        .frame(width: rect.width, height: rect.height)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .named("monitor-layout")).onChanged { value in
            model.region = region
            if gestureStart == nil { gestureStart = model.layout[region] }
            var r = gestureStart!
            r.x += value.translation.width/size.width; r.y += value.translation.height/size.height
            model.layout[region] = r
        }.onEnded { _ in gestureStart = nil })
        .onTapGesture { model.region = region }
        .position(x: rect.midX, y: rect.midY)
    }
}
