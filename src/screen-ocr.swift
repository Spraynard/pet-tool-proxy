// screen-ocr: capture the frontmost real window (skipping the desk pet itself)
// and print {"app","title","text"} as JSON, using macOS's built-in Vision OCR.
//
// Build: swiftc -O src/screen-ocr.swift -o bin/screen-ocr
// Needs Screen Recording permission for whichever app launched it
// (MiniCPM Desk Pet when run by the proxy; your terminal when run by hand).

import CoreGraphics
import Foundation
import Vision

let skipOwners: Set<String> = [
    "MiniCPM Desk Pet", "Window Server", "Dock", "Control Center",
    "Notification Center", "SystemUIServer", "Spotlight", "screencaptureui",
]

func emit(_ obj: [String: Any]) -> Never {
    let data = try! JSONSerialization.data(withJSONObject: obj, options: [])
    FileHandle.standardOutput.write(data)
    FileHandle.standardOutput.write("\n".data(using: .utf8)!)
    exit(0)
}

let opts: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
guard let infos = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else {
    emit(["error": "could not list windows"])
}

// Windows come front-to-back; take the first normal-layer, reasonably sized one.
var target: [String: Any]? = nil
for w in infos {
    let layer = w[kCGWindowLayer as String] as? Int ?? -1
    let owner = w[kCGWindowOwnerName as String] as? String ?? ""
    let alpha = w[kCGWindowAlpha as String] as? Double ?? 1
    guard layer == 0, alpha > 0.1, !skipOwners.contains(owner) else { continue }
    if let b = w[kCGWindowBounds as String] as? [String: Any],
       let width = b["Width"] as? Double, let height = b["Height"] as? Double,
       width >= 240, height >= 160 {
        target = w
        break
    }
}
guard let win = target, let wid = win[kCGWindowNumber as String] as? Int else {
    emit(["error": "no suitable window on screen"])
}
let app = win[kCGWindowOwnerName as String] as? String ?? ""
let title = win[kCGWindowName as String] as? String ?? ""   // empty without Screen Recording permission

let png = FileManager.default.temporaryDirectory
    .appendingPathComponent("pet-screen-\(getpid()).png")
defer { try? FileManager.default.removeItem(at: png) }

let cap = Process()
cap.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
cap.arguments = ["-x", "-o", "-l", String(wid), png.path]
do { try cap.run(); cap.waitUntilExit() } catch {
    emit(["app": app, "title": title, "error": "screencapture failed: \(error)"])
}
guard cap.terminationStatus == 0, FileManager.default.fileExists(atPath: png.path) else {
    emit(["app": app, "title": title,
          "error": "screencapture failed (is Screen Recording allowed for MiniCPM Desk Pet?)"])
}

let request = VNRecognizeTextRequest()
request.recognitionLevel = .accurate
request.usesLanguageCorrection = true
if #available(macOS 13.0, *) { request.automaticallyDetectsLanguage = true }

let handler = VNImageRequestHandler(url: png, options: [:])
do { try handler.perform([request]) } catch {
    emit(["app": app, "title": title, "error": "OCR failed: \(error)"])
}

// Sort top-to-bottom, then left-to-right (Vision's origin is bottom-left).
let obs = (request.results ?? []).sorted { a, b in
    let dy = a.boundingBox.midY - b.boundingBox.midY
    if abs(dy) > 0.01 { return dy > 0 }
    return a.boundingBox.minX < b.boundingBox.minX
}
let lines = obs.compactMap { $0.topCandidates(1).first?.string }
emit(["app": app, "title": title, "text": lines.joined(separator: "\n")])
