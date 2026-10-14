import AppKit
import ApplicationServices

/// Input stays native on the virtual desktop: transform the mouse coordinates
/// before WindowServer hit-tests them, rather than synthesizing clicks on a video.
final class PointerRouter {
    var geometry: PointerGeometry
    let blocked: CGRect
    let laptop: CGRect?
    var onEmergencyStop: (() -> Void)?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var insideDesktop = false
    private var physicalPoint: CGPoint = .zero

    init(geometry: PointerGeometry, blocked: CGRect, laptop: CGRect?) {
        self.geometry = geometry; self.blocked = blocked; self.laptop = laptop
    }

    func start() throws {
        let types: [CGEventType] = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged, .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp, .scrollWheel, .keyDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }
        let callback: CGEventTapCallBack = { _, type, event, info in
            guard let info else { return Unmanaged.passUnretained(event) }
            return Unmanaged<PointerRouter>.fromOpaque(info).takeUnretainedValue().handle(type: type, event: event)
        }
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask, callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            throw SessionError.message("Pointer control could not start. Enable Monitor Fit in System Settings → Privacy & Security → Accessibility, then reopen the app.")
        }
        self.tap = tap
        source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    func stop() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false); CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        tap = nil; source = nil
        if insideDesktop {
            CGWarpMouseCursorPosition(laptop.map { CGPoint(x: $0.midX, y: $0.midY) } ?? geometry.viewport.origin)
        }
        insideDesktop = false
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        if type == .keyDown {
            if event.getIntegerValueField(.keyboardEventKeycode) == 53,
               event.flags.contains([.maskCommand, .maskAlternate, .maskControl]) {
                onEmergencyStop?(); return nil
            }
            return Unmanaged.passUnretained(event)
        }
        let motion = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged].contains(type)
        if insideDesktop {
            if motion {
                // Deltas let the pointer leave an edge even when macOS clamps the
                // real cursor to the edge of an isolated virtual display.
                physicalPoint.x += CGFloat(event.getIntegerValueField(.mouseEventDeltaX))*geometry.viewport.width/geometry.virtual.width
                physicalPoint.y += CGFloat(event.getIntegerValueField(.mouseEventDeltaY))*geometry.viewport.height/geometry.virtual.height
            }
            if !geometry.viewport.contains(physicalPoint) {
                insideDesktop = false
                var destination = physicalPoint
                if blocked.contains(destination), let laptop {
                    destination = CGPoint(x: laptop.minX+min(1,max(0,(destination.x-blocked.minX)/blocked.width))*laptop.width, y: laptop.minY+4)
                }
                CGWarpMouseCursorPosition(destination); event.location = destination
            } else {
                let destination = geometry.toVirtual(physicalPoint)
                CGWarpMouseCursorPosition(destination); event.location = destination
            }
        } else if geometry.viewport.contains(event.location) {
            physicalPoint = event.location; insideDesktop = true
            let destination = geometry.toVirtual(physicalPoint)
            CGWarpMouseCursorPosition(destination); event.location = destination
        } else if geometry.virtual.contains(event.location) {
            // Entering the virtual display through macOS's own arrangement also
            // works; adopt that native cursor position before routing deltas.
            physicalPoint = geometry.toPhysical(event.location); insideDesktop = true
        } else if motion, let laptop {
            let movingUp = event.getIntegerValueField(.mouseEventDeltaY) < 0
            if movingUp && ((laptop.contains(event.location) && event.location.y <= laptop.minY+2) || blocked.contains(event.location)) {
                let x = laptop.contains(event.location)
                    ? blocked.minX+(event.location.x-laptop.minX)/laptop.width*blocked.width
                    : event.location.x
                physicalPoint = CGPoint(x: min(geometry.viewport.maxX-1,max(geometry.viewport.minX+1,x)),y: geometry.viewport.maxY-2)
                insideDesktop = true
                let destination = geometry.toVirtual(physicalPoint)
                CGWarpMouseCursorPosition(destination); event.location = destination
            } else if blocked.contains(event.location) {
                let destination = CGPoint(x: laptop.minX+min(1,max(0,(event.location.x-blocked.minX)/blocked.width))*laptop.width, y: laptop.minY+4)
                CGWarpMouseCursorPosition(destination); event.location = destination
            }
        }
        return Unmanaged.passUnretained(event)
    }

    deinit { stop() }
}
