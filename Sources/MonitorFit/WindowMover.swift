import AppKit
import ApplicationServices

@MainActor
final class WindowMover {
    private struct SavedWindow { let element: AXUIElement; let frame: CGRect }
    private var saved: [SavedWindow] = []

    func moveWindows(from source: CGRect, into target: CGRect) {
        let usable = target.insetBy(dx: 10, dy: 36)
        for application in NSWorkspace.shared.runningApplications where application.activationPolicy == .regular && application.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            let app = AXUIElementCreateApplication(application.processIdentifier)
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success, let windows = value as? [AXUIElement] else { continue }
            for window in windows {
                guard let frame = frame(of: window), source.contains(CGPoint(x: frame.midX, y: frame.midY)), !boolAttribute(window, kAXMinimizedAttribute), !boolAttribute(window, "AXFullScreen") else { continue }
                let width = min(frame.width, usable.width), height = min(frame.height, usable.height)
                let x = usable.minX+min(max(0,(frame.minX-source.minX)/source.width),1)*max(0,usable.width-width)
                let y = usable.minY+min(max(0,(frame.minY-source.minY)/source.height),1)*max(0,usable.height-height)
                if setFrame(CGRect(x: x, y: y, width: width, height: height), of: window) { saved.append(SavedWindow(element: window, frame: frame)) }
            }
        }
    }

    func restore(from virtual: CGRect) {
        for entry in saved {
            guard let current = frame(of: entry.element), virtual.contains(CGPoint(x: current.midX, y: current.midY)) else { continue }
            _ = setFrame(entry.frame, of: entry.element)
        }
        saved.removeAll()
    }

    private func frame(of window: AXUIElement) -> CGRect? {
        var p: CFTypeRef?, s: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window,kAXPositionAttribute as CFString,&p) == .success,
              AXUIElementCopyAttributeValue(window,kAXSizeAttribute as CFString,&s) == .success,
              let p, let s, CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero, size = CGSize.zero
        guard AXValueGetValue(p as! AXValue,.cgPoint,&point), AXValueGetValue(s as! AXValue,.cgSize,&size) else { return nil }
        return CGRect(origin: point,size: size)
    }

    private func setFrame(_ rect: CGRect, of window: AXUIElement) -> Bool {
        var point = rect.origin, size = rect.size
        guard let p = AXValueCreate(.cgPoint,&point), let s = AXValueCreate(.cgSize,&size) else { return false }
        _ = AXUIElementSetAttributeValue(window,kAXSizeAttribute as CFString,s)
        return AXUIElementSetAttributeValue(window,kAXPositionAttribute as CFString,p) == .success
    }
    private func boolAttribute(_ element: AXUIElement, _ name: String) -> Bool {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element,name as CFString,&value) == .success && (value as? Bool == true)
    }
}
