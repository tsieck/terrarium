import Cocoa
import SwiftUI
import ServiceManagement

final class Controller: NSObject, ObservableObject {
    private let prefs: UserDefaults
    let diagnostics: Bool
    let birth: Double
    let audio = StationAudio()
    private(set) var desktops = [UInt32: Desktop]()
    private var offset = 0.0
    private var start = ProcessInfo.processInfo.systemUptime
    private var refreshJob: DispatchWorkItem?
    private var track = 0.0
    var previewing = false { didSet { if previewing != oldValue { refresh() } } }
    @Published var pictureProblem: String?
    @Published var soundProblem: String?
    @Published var loginMessage: String?
    @Published var login = false
    @Published var displaySleeping = false
    @Published var lowPower = false
    @Published var wallpaper = true {
        didSet { prefs.set(wallpaper, forKey: "wallpaper"); rebuild() }
    }
    @Published var motion = true {
        didSet {
            advanceClock(running: oldValue, pace: speed)
            prefs.set(motion, forKey: "motion")
            refresh()
        }
    }
    @Published var everyDisplay = true {
        didSet { prefs.set(everyDisplay, forKey:"everyDisplay"); rebuild() }
    }
    @Published var economy = false {
        didSet { prefs.set(economy, forKey: "economy"); refresh() }
    }
    @Published var detail = 1.0 {
        didSet { prefs.set(detail, forKey: "detail"); refresh() }
    }
    @Published var sound = true {
        didSet { prefs.set(sound, forKey:"sound"); mix() }
    }
    @Published var station = 0.38 {
        didSet { prefs.set(station, forKey: "station"); mix() }
    }
    @Published var ocean = 0.50 {
        didSet { prefs.set(ocean, forKey: "ocean"); mix() }
    }
    @Published var amount = 0.65 {
        didSet { prefs.set(amount, forKey: "amount"); refresh() }
    }
    @Published var speed = 1.0 {
        didSet {
            advanceClock(running: motion, pace: oldValue)
            prefs.set(speed, forKey: "speed")
            refresh()
        }
    }
    @Published var brightness = 1.0 {
        didSet { prefs.set(brightness, forKey: "brightness"); refresh() }
    }

    // The scene has a real-time clock and a variable-speed animation clock.
    // Commit the previous interval before changing speed or pausing.
    private func advanceClock(running: Bool, pace: Double) {
        let now = ProcessInfo.processInfo.systemUptime
        if running {
            let seconds = now - start
            track += seconds * pace
            offset += seconds
        }
        start = now
    }
    var position: (seconds: Double, distance: Double) {
        let delta = motion ? ProcessInfo.processInfo.systemUptime - start : 0
        return (offset + delta, track + delta * speed)
    }
    var effectiveRate: Int { (economy || lowPower) ? 15 : 30 }

    init(testing: Bool) {
        diagnostics = testing
        let settings = testing ? UserDefaults(suiteName: "local.terrarium.test.\(ProcessInfo.processInfo.processIdentifier)")! : .standard
        prefs = settings
        let startDate = settings.double(forKey: "firstLaunch")
        birth = startDate > 0 ? startDate : Date().timeIntervalSince1970
        settings.set(birth, forKey: "firstLaunch")
        settings.register(defaults: ["wallpaper": true, "motion": true, "everyDisplay": true, "economy": false,
                                     "detail": 1.0, "speed": 1.0, "brightness": 1.0, "amount": 0.65, "sound": true,
                                     "station": 0.38, "ocean": 0.50])
        func level(_ key: String, _ range: ClosedRange<Double> = 0...1) -> Double {
            let value = settings.double(forKey: key)
            return value.isFinite ? min(range.upperBound, max(value, range.lowerBound)) : range.lowerBound
        }
        wallpaper = settings.bool(forKey: "wallpaper")
        motion = settings.bool(forKey: "motion")
        everyDisplay = settings.bool(forKey: "everyDisplay")
        economy = settings.bool(forKey: "economy")
        detail = level("detail", 0.77...1.33)
        sound = settings.bool(forKey: "sound")
        station = level("station")
        ocean = level("ocean")
        speed = level("speed", 0.6...1.4)
        amount = level("amount")
        brightness = level("brightness", 0.5...1.3)
        super.init()
        lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        audio.diagnostics = testing
        audio.onError = { [weak self] reason in self?.soundProblem = reason }
    }

    func begin() {
        let local = NotificationCenter.default
        let space = NSWorkspace.shared.notificationCenter
        local.addObserver(self, selector: #selector(screenChange), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        local.addObserver(self, selector: #selector(power), name: .NSProcessInfoPowerStateDidChange, object: nil)
        space.addObserver(self, selector: #selector(sleepScreens), name: NSWorkspace.screensDidSleepNotification, object: nil)
        space.addObserver(self, selector: #selector(wakeScreens), name: NSWorkspace.screensDidWakeNotification, object: nil)
        space.addObserver(self, selector: #selector(wakeMachine), name: NSWorkspace.didWakeNotification, object: nil)
        space.addObserver(self, selector: #selector(screenChange), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        space.addObserver(self, selector: #selector(endSession), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        space.addObserver(self, selector: #selector(resumeSession), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        readLogin()
        rebuild()
        mix()
    }
    @objc private func endSession() { audio.stop(); sleepScreens() }
    @objc private func resumeSession() { wakeScreens(); mix() }
    @objc private func power() { lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled; refresh() }
    @objc private func sleepScreens() { displaySleeping = true; refresh() }
    @objc private func wakeScreens() { displaySleeping = false; screenChange() }
    @objc private func wakeMachine() { wakeScreens(); mix() }
    @objc private func screenChange() {
        refreshJob?.cancel()
        let job = DispatchWorkItem { [weak self] in self?.rebuild() }
        refreshJob = job
        DispatchQueue.main.asyncAfter(deadline: .now()+0.25, execute: job)
    }

    func rebuild() {
        let displays = wallpaper ? (everyDisplay ? NSScreen.screens : Array(NSScreen.screens.prefix(1))) : []
        for id in Array(desktops.keys) where !displays.contains(where: { $0.identity == id }) {
            desktops.removeValue(forKey: id)?.close()
        }
        for screen in displays {
            if desktops[screen.identity] == nil {
                desktops[screen.identity] = Desktop(on: screen, manager: self)
            }
            desktops[screen.identity]?.update(on: screen)
        }
        if !wallpaper { pictureProblem = nil }
    }
    func refresh() { desktops.values.forEach { $0.update() } }
    func mix() {
        soundProblem = nil
        // Exercise the normal controls at a quiet level during diagnostics.
        let gain = diagnostics ? 0.16 : 1.0
        audio.set(enabled: sound, station: station * gain, ocean: ocean * gain)
    }

    func readLogin() {
        guard !diagnostics else { return }
        let status = SMAppService.mainApp.status
        login = status == .enabled || status == .requiresApproval
        loginMessage = status == .requiresApproval ? "Allow Terrarium in Login Items in System Settings." : nil
    }
    func configureLogin(_ value: Bool) {
        guard !diagnostics else { return }
        do {
            if value { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            readLogin()
        } catch {
            readLogin()
            loginMessage = error.localizedDescription
        }
    }
    func teardown() {
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        refreshJob?.cancel()
        audio.stop()
        desktops.values.forEach { $0.close() }
        desktops.removeAll()
        if diagnostics { prefs.removePersistentDomain(forName: "local.terrarium.test.\(ProcessInfo.processInfo.processIdentifier)") }
    }
}
