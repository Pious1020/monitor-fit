// Read-only probe. Does not set modes, mirror displays, or write preferences.
import AppKit
import Darwin

let paths = ["/System/Library/Frameworks/CoreDisplay.framework/CoreDisplay", "/System/Library/PrivateFrameworks/CoreDisplay.framework/CoreDisplay"]
let handle = paths.compactMap { dlopen($0, RTLD_LAZY) }.first
typealias CopyInfo = @convention(c) (UInt32) -> Unmanaged<CFDictionary>?
let copyInfo = handle.flatMap { dlsym($0, "CoreDisplay_DisplayCreateInfoDictionary") }.map { unsafeBitCast($0, to: CopyInfo.self) }
for screen in NSScreen.screens {
    let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! NSNumber).uint32Value
    print("Display: \(screen.localizedName), id \(id), builtin \(CGDisplayIsBuiltin(id)), bounds \(CGDisplayBounds(id))")
    guard let info = copyInfo?(id)?.takeRetainedValue() as? [String: Any] else { print("No CoreDisplay info"); continue }
    func relevant(_ dictionary: [String: Any], path: String = "") {
        for key in dictionary.keys.sorted() {
            let name = path+key
            if let nested = dictionary[key] as? [String: Any] { relevant(nested, path: name+".") }
            else if ["underscan", "overscan", "scal", "mirror", "timing", "bounds", "rotation"].contains(where: { key.lowercased().contains($0) }) {
                print("  \(name): \(dictionary[key]!)")
            }
        }
    }
    relevant(info)
}
