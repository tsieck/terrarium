import AppKit
import WebKit

// Capture only the wallpaper's own WebKit canvas and native controls. The window
// list provides layer metadata. No microphone or screen-recording access is used.
private func logCheck(_ message: String) {
    print(message)
    fflush(stdout)
}

private func layers(_ model: Controller) {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String:Any]] ?? []
    let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first?.processIdentifier
    let icons = Int(CGWindowLevelForKey(.desktopIconWindow))
    let desktop = Int(CGWindowLevelForKey(.desktopWindow))
    let finderLayers = list.enumerated().compactMap { index, item -> String? in
        guard let pid = item[kCGWindowOwnerPID as String] as? Int32, pid == finder,
              let level = item[kCGWindowLayer as String] as? Int, level < -1 else { return nil }
        return "index=\(index) level=\(level)"
    }
    logCheck("System desktop=\(desktop) icons=\(icons) Finder=\(finderLayers)")
    for (id, scene) in model.desktops {
        let w = scene.window
        let order = list.firstIndex { ($0[kCGWindowNumber as String] as? Int) == w.windowNumber } ?? -1
        let level = w.level.rawValue
        logCheck("screen=\(id) frame=\(w.frame) desktopFrame=\(String(describing: w.screen?.frame)) order=\(order) layer=\(level) belowIcons=\(desktop < level && level < icons) mouseThrough=\(w.ignoresMouseEvents) allSpaces=\(w.collectionBehavior.contains(.canJoinAllSpaces)) key=\(w.canBecomeKey) visible=\(w.isVisible) unoccluded=\(w.occlusionState.contains(.visible))")
    }
}

func runChecks(_ model: Controller, _ menu: MenuHost) {
    var failures = [String]()
    var frames = [UInt32: Int]()
    var pausedDistance = [UInt32: Double]()
    var snapshots = 0
    func expect(_ ok: Bool, _ name: String) {
        if !ok { failures.append(name) }
        logCheck("\(ok ? "PASS" : "FAIL") \(name)")
    }
    func at(_ t: Double, _ f: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + t, execute: f)
    }
    func inspect(_ label: String, save: Bool = false) {
        let audio = model.audio.status
        logCheck("\(label) audio \(audio)")
        if label == "maximum" { expect(audio.hasPrefix("paused"), "sound paused after mute") }
        if label == "first" || label == "restored" {
            expect(audio.hasPrefix("running") && audio.contains("loops="), "\(label) two-channel mix")
        }
        let amount = model.amount, speed = model.speed, light = model.brightness, playing = model.motion
        for (id, scene) in model.desktops {
            scene.web.evaluateJavaScript("window.wallpaper?.status()") { result, error in
                guard let status = result as? [String: Any] else {
                    expect(false, "\(label) \(id) renderer \(String(describing: error))")
                    return
                }
                logCheck("\(label) \(id) \(status)")
                expect(status["amount"] as? Double == amount && status["speed"] as? Double == speed &&
                       status["brightness"] as? Double == light && status["playing"] as? Bool == playing,
                       "\(label) \(id) scene settings")
                if let count = status["frames"] as? Int {
                    if label == "first" { frames[id] = count }
                    if label == "second" && status["visible"] as? Bool == true {
                        expect(count > (frames[id] ?? count), "\(id) scene animates")
                    }
                }
                if let distance = status["distance"] as? Double {
                    if label == "paused" { pausedDistance[id] = distance }
                    if label == "still" {
                        expect(abs(distance - (pausedDistance[id] ?? -1)) < 0.001, "\(id) motion held on pause")
                    }
                }
            }
            if save {
                scene.web.evaluateJavaScript("window.wallpaper?.snapshot?.() ?? document.querySelector('canvas')?.toDataURL()") { result, _ in
                    guard let url = result as? String, let part = url.split(separator: ",").last,
                          let data = Data(base64Encoded: String(part)), NSImage(data: data) != nil else {
                        expect(false, "\(label) scene capture")
                        return
                    }
                    do {
                        try data.write(to: URL(fileURLWithPath: "wallpaper-\(id)-\(label).png"))
                        snapshots += 1
                    } catch { expect(false, error.localizedDescription) }
                }
            }
        }
    }

    at(0.9) {
        menu.show()
        logCheck("Menu visible=\(menu.item.isVisible) popup=\(menu.popup.isShown)")
    }
    at(2.1) {
        expect(!model.desktops.isEmpty, "desktop created")
        layers(model)
        inspect("first", save: true)
    }
    at(2.7) {
        expect(menu.preview.image != nil, "live menu preview")
        if let view = menu.currentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            logCheck("Panel size \(view.bounds)")
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "controls-preview.png"))
        }
    }
    at(3.6) { inspect("second", save: true) }
    at(4.1) {
        let before = model.position.distance
        model.speed = 1.3
        expect(abs(model.position.distance - before) < 0.1, "speed changed without jumping")
        model.amount = 0
        model.brightness = 0.7
    }
    at(4.9) { inspect("minimum", save: true) }
    at(5.4) { model.motion = false }
    at(5.8) { inspect("paused") }
    at(6.5) { inspect("still") }
    at(6.8) {
        model.speed = 0.8
        model.amount = 1.0
        model.brightness = 1.1
        model.detail = 1.33
        model.economy = true
        model.motion = true
        model.sound = false
    }
    at(7.9) { inspect("maximum", save: true) }
    at(8.5) {
        menu.dismiss()
        model.sound = true
        model.wallpaper = false
    }
    at(9.0) {
        expect(model.desktops.isEmpty, "wallpaper hidden")
        expect(menu.preview.image == nil, "preview released")
        model.detail = 1
        model.economy = false
        model.amount = 0.65
        model.brightness = 1
        model.speed = 1
        model.wallpaper = true
    }
    at(10.8) { inspect("restored") }
    at(12) {
        expect(snapshots >= 4, "scene captures")
        expect(model.soundProblem == nil && model.pictureProblem == nil, "no playback errors")
        logCheck("RESULT \(failures.isEmpty ? "PASS" : "FAIL") \(failures)")
        NSApp.terminate(nil)
    }
}
