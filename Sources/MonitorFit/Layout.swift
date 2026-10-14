import Foundation
import CoreGraphics

struct UnitRect: Codable, Equatable {
    var x: Double, y: Double, width: Double, height: Double

    func clamped() -> UnitRect {
        let w = min(1, max(0.18, width.isFinite ? width : 0.8))
        let h = min(1, max(0.16, height.isFinite ? height : 0.6))
        return UnitRect(x: min(1-w, max(0, x.isFinite ? x : 0)), y: min(1-h, max(0, y.isFinite ? y : 0)), width: w, height: h)
    }

    func rect(in size: CGSize) -> CGRect {
        CGRect(x: x * size.width, y: y * size.height, width: width * size.width, height: height * size.height)
    }

    func resized(corner: Corner, delta: CGSize) -> UnitRect {
        var left = x, top = y, right = x + width, bottom = y + height
        if corner.isLeft { left = min(right-0.18, max(0, left+delta.width)) }
        else { right = max(left+0.18, min(1, right+delta.width)) }
        if corner.isTop { top = min(bottom-0.16, max(0, top+delta.height)) }
        else { bottom = max(top+0.16, min(1, bottom+delta.height)) }
        return UnitRect(x: left, y: top, width: right-left, height: bottom-top)
    }
}

enum Corner: String, CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight
    var isLeft: Bool { self == .topLeft || self == .bottomLeft }
    var isTop: Bool { self == .topLeft || self == .topRight }
}

enum NativeSizing {
    /// Project a corner drag onto the diagonal of a centered, proportional
    /// rectangle. Width and height describe the physical full-size picture.
    static func scale(start: Double, corner: Corner, translation: CGSize, canvas: CGSize) -> Double {
        let w = canvas.width, h = canvas.height
        guard start.isFinite, w.isFinite, h.isFinite, w > 0, h > 0,
              translation.width.isFinite, translation.height.isFinite else { return start }
        let dx = translation.width * (corner.isLeft ? -1 : 1)
        let dy = translation.height * (corner.isTop ? -1 : 1)
        return start + 2 * (dx * w + dy * h) / (w*w + h*h)
    }
}

enum Region: String, CaseIterable, Identifiable {
    case desktop, laptop
    var id: String { rawValue }
    var title: String { self == .desktop ? "Main desktop" : "MacBook overlap" }
}

enum WidgetKind: String, Codable, CaseIterable, Identifiable {
    case clock, note, focus, calendar
    var id: String { rawValue }
    var title: String {
        switch self { case .clock: "Clock"; case .note: "Quick note"; case .focus: "Focus timer"; case .calendar: "Today" }
    }
    var symbol: String {
        switch self { case .clock: "clock"; case .note: "note.text"; case .focus: "timer"; case .calendar: "calendar" }
    }
}

struct Layout: Codable, Equatable {
    var desktop = UnitRect(x: 0, y: 0, width: 1, height: 0.671386)
    var laptop = UnitRect(x: 0.264989, y: 0.676184, width: 0.406448, height: 0.294948)
    var widgets: [WidgetKind] = WidgetKind.allCases
    var note = ""
    var overlaps: Bool { desktop.rect(in: CGSize(width: 1, height: 1)).intersection(laptop.rect(in: CGSize(width: 1, height: 1))).hasArea }

    subscript(region: Region) -> UnitRect {
        get { region == .desktop ? desktop : laptop }
        set { if region == .desktop { desktop = newValue.clamped() } else { laptop = newValue.clamped() } }
    }

    mutating func sanitize() {
        desktop = desktop.clamped(); laptop = laptop.clamped()
        widgets = WidgetKind.allCases.filter { widgets.contains($0) }
    }

    /// Partition visible space by the exact edges of the two occupied regions.
    /// Merge adjacent cells into free rectangles; no widget may cross either region.
    func widgetPlacements(in size: CGSize) -> [(WidgetKind, CGRect)] {
        guard size.width > 0, size.height > 0 else { return [] }
        let occupied = [desktop.rect(in: size), laptop.rect(in: size)]
        let xs = Set([0, size.width] + occupied.flatMap { [$0.minX, $0.maxX] }).sorted()
        let ys = Set([0, size.height] + occupied.flatMap { [$0.minY, $0.maxY] }).sorted()
        var spaces: [CGRect] = []
        for row in 0..<ys.count-1 {
            var run: CGRect?
            for column in 0..<xs.count-1 {
                let cell = CGRect(x: xs[column], y: ys[row], width: xs[column+1]-xs[column], height: ys[row+1]-ys[row])
                if !occupied.contains(where: { $0.intersection(cell).hasArea }) {
                    run = run.map { $0.union(cell) } ?? cell
                } else if let r = run { spaces.append(r); run = nil }
            }
            if let r = run { spaces.append(r) }
        }
        var merged = true
        while merged {
            merged = false
            outer: for i in spaces.indices {
                for j in spaces.indices where j > i {
                    let a = spaces[i], b = spaces[j]
                    if abs(a.minX-b.minX)<0.01 && abs(a.width-b.width)<0.01 && (abs(a.maxY-b.minY)<0.01 || abs(b.maxY-a.minY)<0.01) {
                        spaces[i] = a.union(b); spaces.remove(at: j); merged = true; break outer
                    }
                }
            }
        }
        let gap: CGFloat = 12
        var slotGroups: [[CGRect]] = []
        for space in spaces.sorted(by: { $0.width*$0.height > $1.width*$1.height }) {
            let columns = Int((space.width-gap) / (210+gap))
            let rows = Int((space.height-gap) / (116+gap))
            guard columns > 0, rows > 0 else { continue }
            let w = min(320, (space.width-gap*CGFloat(columns+1))/CGFloat(columns))
            let h = min(150, (space.height-gap*CGFloat(rows+1))/CGFloat(rows))
            var slots: [CGRect] = []
            for row in 0..<rows {
                for column in 0..<columns {
                    slots.append(CGRect(x: space.minX+gap+CGFloat(column)*(w+gap), y: space.minY+gap+CGFloat(row)*(h+gap), width: w, height: h))
                }
            }
            slotGroups.append(slots)
        }
        // Spread widgets between spare strips before filling a second row.
        let slots = (0..<(slotGroups.map(\.count).max() ?? 0)).flatMap { index in
            slotGroups.compactMap { index < $0.count ? $0[index] : nil }
        }
        return Array(zip(widgets, slots))
    }
}

extension CGRect {
    var hasArea: Bool { !isNull && width > 0.0000001 && height > 0.0000001 }
}

struct PointerGeometry {
    let viewport: CGRect
    let virtual: CGRect
    func toVirtual(_ point: CGPoint) -> CGPoint {
        CGPoint(x: virtual.minX+(point.x-viewport.minX)/viewport.width*virtual.width,
                y: virtual.minY+(point.y-viewport.minY)/viewport.height*virtual.height)
    }
    func toPhysical(_ point: CGPoint) -> CGPoint {
        CGPoint(x: viewport.minX+(point.x-virtual.minX)/virtual.width*viewport.width,
                y: viewport.minY+(point.y-virtual.minY)/virtual.height*viewport.height)
    }
}
