import Foundation

// Standalone checks work with Apple's Command Line Tools, without Xcode/XCTest.
@main
enum LayoutChecks {
    static func main() {
        let layout = Layout()
        precondition(!layout.overlaps, "Accepted layout must keep the desktop visible")
        let initial = layout.widgetPlacements(in: CGSize(width: 1920,height: 1080))
        precondition(initial.count == 4, "All four widgets should fit on the connected monitor")
        precondition(initial.contains { $0.1.midX < 960 } && initial.contains { $0.1.midX > 960 }, "Widgets should use both spare strips")

        let rect = UnitRect(x: 0.2,y: 0.2,width: 0.6,height: 0.5)
        let expanded = rect.resized(corner: .topLeft,delta: CGSize(width: -4,height: -3))
        precondition(expanded.x == 0 && expanded.y == 0)
        check(expanded.width,0.8); check(expanded.height,0.7)
        let shrunk = rect.resized(corner: .bottomRight,delta: CGSize(width: -4,height: -3))
        check(shrunk.width,0.18); check(shrunk.height,0.16)
        let invalid = UnitRect(x: .nan,y: -.infinity,width: .infinity,height: -100).clamped()
        precondition(invalid == UnitRect(x: 0,y: 0,width: 0.8,height: 0.16))

        for size in [CGSize(width: 1920,height: 1080),CGSize(width: 3840,height: 2160),CGSize(width: 1080,height: 1920)] {
            for step in 0..<100 {
                var candidate = Layout()
                candidate.desktop = UnitRect(x: Double(step%7)/10,y: Double(step%5)/10,width: Double(step%6+2)/10,height: Double(step%4+2)/10).clamped()
                candidate.laptop = UnitRect(x: Double(step%3)/10,y: Double(step%9)/10,width: 0.35,height: 0.3).clamped()
                let occupied = [candidate.desktop.rect(in: size),candidate.laptop.rect(in: size)]
                let placements = candidate.widgetPlacements(in: size)
                for (index,placement) in placements.enumerated() {
                    precondition(CGRect(origin: .zero,size: size).contains(placement.1))
                    for obstacle in occupied { precondition(!obstacle.intersection(placement.1).hasArea, "Widget covers desktop or hidden area") }
                    for other in placements.dropFirst(index+1) { precondition(!other.1.intersection(placement.1).hasArea, "Widgets overlap") }
                }
            }
        }
        let geometry = PointerGeometry(viewport: CGRect(x: -1920,y: -800,width: 1500,height: 700),virtual: CGRect(x: 1512,y: -1080,width: 1500,height: 700))
        for point in [CGPoint(x: -1920,y: -800),CGPoint(x: -500,y: -200),CGPoint(x: -1200,y: -400)] {
            let result = geometry.toPhysical(geometry.toVirtual(point))
            check(result.x,point.x); check(result.y,point.y)
        }
        var boundary = Layout()
        boundary.desktop = UnitRect(x: 0,y: 0,width: 1,height: 0.6)
        boundary.laptop = UnitRect(x: 0.3,y: 0.6,width: 0.4,height: 0.4)
        precondition(!boundary.overlaps)
        boundary.laptop.y = 0.59
        precondition(boundary.overlaps)
        // A centered corner moves by half the scale delta in both axes.
        for corner in Corner.allCases {
            let dx = 20.0 * (corner.isLeft ? 1.0 : -1.0)
            let dy = 11.25 * (corner.isTop ? 1.0 : -1.0)
            check(NativeSizing.scale(start: 0.9, corner: corner, translation: CGSize(width: dx, height: dy), canvas: CGSize(width: 400, height: 225)), 0.8)
        }
        check(NativeSizing.scale(start: 0.9, corner: .bottomRight, translation: .zero, canvas: .zero), 0.9)
        check(NativeSizing.scale(start: 0.9, corner: .bottomRight, translation: CGSize(width: Double.nan, height: 0), canvas: CGSize(width: 400, height: 225)), 0.9)
        print("Passed: native corner-drag geometry and invalid input, layout limits, saved-state repair, 300 widget layouts, pointer coordinate round trips, and overlap boundaries.")
    }

    private static func check(_ actual: Double, _ expected: Double) {
        precondition(abs(actual-expected)<0.00001,"Expected \(expected), got \(actual)")
    }
}
