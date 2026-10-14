import SwiftUI

struct WidgetWall: View {
    @EnvironmentObject var model: AppModel
    let size: CGSize
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black
            ForEach(model.layout.widgetPlacements(in: size), id: \.0) { kind, rect in
                WidgetCard(kind: kind)
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
            }
        }.frame(width: size.width, height: size.height)
    }
}

struct WidgetCard: View {
    @EnvironmentObject var model: AppModel
    let kind: WidgetKind
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(kind.title, systemImage: kind.symbol).font(.caption).foregroundStyle(.white.opacity(0.6))
            switch kind {
            case .clock:
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(context.date, format: .dateTime.hour().minute()).font(.system(size: 32, weight: .medium, design: .rounded)).monospacedDigit()
                }
            case .note:
                TextField("Keep a thought here…", text: $model.layout.note, axis: .vertical)
                    .textFieldStyle(.plain).lineLimit(2...3).font(.callout)
            case .focus:
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = model.focusEnd.map { max(0, $0.timeIntervalSince(context.date)) } ?? model.focusRemaining
                    HStack {
                        Text(String(format: "%02d:%02d", Int(remaining)/60, Int(remaining)%60))
                            .font(.system(size: 28, weight: .medium, design: .rounded)).monospacedDigit()
                        Spacer()
                        Button { model.toggleFocus() } label: { Image(systemName: model.focusEnd == nil || remaining <= 0 ? "play.fill" : "pause.fill") }
                            .buttonStyle(.bordered).accessibilityLabel(model.focusEnd == nil ? "Start focus timer" : "Pause focus timer")
                    }
                }
            case .calendar:
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.date, format: .dateTime.weekday(.wide)).font(.headline)
                        Text(context.date, format: .dateTime.month(.wide).day()).font(.title2)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16).foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(white: 0.12), in: RoundedRectangle(cornerRadius: 16))
        .environment(\.colorScheme, .dark)
    }
}
