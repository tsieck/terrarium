import SwiftUI
import AppKit

// Only read the wallpaper while its controls are open, with at most one
// thumbnail in flight. No screen recording or desktop interaction required.
final class WindowMonitor: ObservableObject {
    @Published private(set) var image: NSImage?
    private var timer: Timer?
    private var fetching = false
    private weak var model: Controller?

    func start(_ model: Controller) {
        stop()
        self.model = model
        model.previewing = true
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
        tick()
    }
    func stop() {
        timer?.invalidate()
        timer = nil
        model?.previewing = false
        model = nil
        image = nil
    }
    private func tick() {
        guard !fetching, let model else { return }
        guard let screen = NSScreen.screens.first, let surface = model.desktops[screen.identity] else {
            if image != nil { image = nil }
            return
        }
        fetching = true
        surface.thumbnail { [weak self, weak surface] shot in
            guard let self else { return }
            self.fetching = false
            if let surface, self.model?.desktops[screen.identity] === surface, let shot {
                self.image = shot
            }
        }
    }
}

private let accent = Color(red: 0.71, green: 0.92, blue: 0.46)
private let navy = Color(red: 0.043, green: 0.066, blue: 0.11)

private struct Viewfinder: View {
    @ObservedObject var preview: WindowMonitor
    @ObservedObject var model: Controller

    private var caption: String {
        if model.wallpaper { return model.motion ? "UNDER GLASS" : "PAUSED" }
        return model.sound ? "AUDIO ONLY" : "STANDBY"
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Image(nsImage: preview.image ?? NSImage(named: "Preview") ?? NSImage())
                .resizable().scaledToFill().frame(width: 352, height: 152)
                .clipped().accessibilityHidden(true).opacity(model.wallpaper ? 1 : 0.46)
            LinearGradient(stops: [.init(color: .clear, location: 0.28), .init(color: navy.opacity(0.28), location: 0.53),
                                   .init(color: navy, location: 1)], startPoint: .top, endPoint: .bottom)
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Circle().fill(model.motion && model.wallpaper ? accent : .secondary).frame(width: 5, height: 5)
                        Text(model.wallpaper && model.motion ? "DAY \(max(1, 1 + Int(Date().timeIntervalSince1970 - model.birth) / 86400))  •  UNDER GLASS" : caption).font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(1.5)
                    }.foregroundColor(accent)
                    Text("Terrarium").font(.system(size: 25, weight: .semibold, design: .serif))
                }.shadow(color: .black.opacity(0.6), radius: 3)
                Spacer()
                Button { model.motion.toggle() } label: {
                    Image(systemName: model.motion ? "pause.fill" : "play.fill")
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(navy)
                        .frame(width: 34, height: 34).background(accent, in: Circle()).contentShape(Circle())
                }.buttonStyle(.plain).disabled(!model.wallpaper)
                    .help(model.motion ? "Pause animation" : "Resume animation")
                    .accessibilityLabel(model.motion ? "Pause animation" : "Resume animation")
            }.padding(.horizontal, 18).padding(.bottom, 10)
        }.frame(width: 352, height: 152).clipped()
    }
}

struct Panel: View {
    @ObservedObject var model: Controller
    let preview: WindowMonitor
    @State private var settings = false

    var body: some View {
        VStack(spacing: 0) {
            Viewfinder(preview: preview, model: model)
            VStack(spacing: 13) {
                if settings { preferences } else { controls }
                if let message = model.pictureProblem ?? model.soundProblem {
                    Text(message).font(.caption).foregroundColor(accent).fixedSize(horizontal: false, vertical: true)
                }
                Divider()
                HStack {
                    Button { settings.toggle() } label: {
                        Label(settings ? "Back" : "Settings", systemImage: settings ? "chevron.left" : "gearshape")
                            .frame(minHeight: 18).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Spacer()
                    Button("Quit Terrarium") { NSApp.terminate(nil) }
                        .keyboardShortcut("q").buttonStyle(.plain)
                }.font(.system(size: 12)).foregroundColor(.white.opacity(0.78))
            }.padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 14)
        }
        .frame(width: 352).fixedSize(horizontal: true, vertical: true)
        .background(LinearGradient(colors: [navy, Color(red: 0.079, green: 0.099, blue: 0.14)],
                                   startPoint: .top, endPoint: .bottom))
        .controlSize(.small).tint(accent).accentColor(accent)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder private var controls: some View {
        section("Live wallpaper", symbol: "desktopcomputer", enabled: $model.wallpaper)
        VStack(spacing: 10) {
            level("Breeze", value: $model.speed, range: 0.6...1.4, multiplier: true)
                .help("Adjust movement without changing the sound mix")
            level("Fireflies", value: $model.amount)
            level("Brightness", value: $model.brightness, range: 0.5...1.3)
        }
        Divider()
        section("Sound", symbol: model.sound ? "speaker.wave.2" : "speaker.slash", enabled: $model.sound)
        VStack(spacing: 10) {
            level("Wildlife", value: $model.station)
            level("Brook", value: $model.ocean)
        }.disabled(!model.sound).opacity(model.sound ? 1 : 0.58)
    }

    @ViewBuilder private var preferences: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("ASCII detail").font(.system(size: 13, weight: .semibold))
            Picker("ASCII detail", selection: $model.detail) {
                Text("Coarse").tag(0.77)
                Text("Balanced").tag(1.0)
                Text("Fine").tag(1.33)
            }.pickerStyle(.segmented).labelsHidden().accessibilityLabel("ASCII detail")
            Divider()
            section("All displays", symbol: "display.2", enabled: $model.everyDisplay)
            section("Save energy at 15 fps", symbol: "leaf", enabled: $model.economy)
            if model.lowPower { Text("Low Power Mode is limiting playback to 15 fps.").foregroundColor(.secondary) }
            section("Open at login", symbol: "power",
                    enabled: Binding(get: { model.login }, set: { model.configureLogin($0) }))
            if let note = model.loginMessage {
                Text(note).font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func section(_ name: String, symbol: String, enabled: Binding<Bool>) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).frame(width: 17).foregroundColor(accent).accessibilityHidden(true)
            Text(name).font(.system(size: 13, weight: .semibold)).accessibilityHidden(true)
            Spacer()
            Toggle(name, isOn: enabled).labelsHidden().toggleStyle(.switch).accessibilityLabel(name)
        }
    }

    private func level(_ name: String, value: Binding<Double>, range: ClosedRange<Double> = 0...1,
                       multiplier: Bool = false) -> some View {
        let number = multiplier ? String(format: "%.2f×", value.wrappedValue) : "\(Int((value.wrappedValue * 100).rounded()))%"
        return HStack(spacing: 9) {
            Text(name).frame(width: 86, alignment: .leading).foregroundColor(.white.opacity(0.85)).accessibilityHidden(true)
            Slider(value: Binding(get: { value.wrappedValue }, set: { next in
                let rounded = (next * 100).rounded() / 100
                if value.wrappedValue != rounded { value.wrappedValue = rounded }
            }), in: range)
                .accessibilityLabel(name).accessibilityValue(number)
            Text(number).font(.system(size: 11, design: .monospaced))
                .foregroundColor(.white.opacity(0.75)).frame(width: 40, alignment: .trailing).accessibilityHidden(true)
        }.font(.system(size: 12))
    }
}

final class MenuHost: NSObject, NSPopoverDelegate, NSWindowDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let popup = NSPopover()
    let model: Controller
    let preview = WindowMonitor()
    private var controls: NSWindow?
    init(model: Controller) {
        self.model = model
        super.init()
        if let button=item.button {
            let image = NSImage(named:"Menu") ?? NSImage(systemSymbolName:"leaf.fill",accessibilityDescription:"Terrarium")
            image?.isTemplate = true
            image?.size = NSSize(width:18,height:18)
            button.image = image
            button.toolTip = "Terrarium • Live wallpaper and sound"
            button.setAccessibilityLabel("Terrarium")
            button.target = self
            button.action = #selector(pressed)
            button.sendAction(on:[.leftMouseUp, .rightMouseUp])
        }
        popup.appearance = NSAppearance(named: .darkAqua)
        popup.behavior = .transient
        popup.contentViewController = NSHostingController(rootView:Panel(model:model, preview:preview))
        popup.delegate = self
        popup.animates = true
    }
    @objc private func pressed() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu = NSMenu()
            func action(_ title:String,_ selector:Selector){
                let entry = menu.addItem(withTitle:title, action:selector, keyEquivalent:"")
                entry.target = self
            }
            action(model.sound ? "Mute Sound" : "Enable Sound",#selector(mute))
            if model.wallpaper { action(model.motion ? "Pause Animation" : "Resume Animation", #selector(pause)) }
            action(model.wallpaper ? "Hide Wallpaper" : "Show Wallpaper",#selector(showDesktop))
            menu.addItem(.separator())
            action("Quit Terrarium",#selector(quit))
            item.menu = menu
            item.button?.performClick(nil)
            item.menu = nil
        } else if popup.isShown { popup.performClose(nil) } else { show() }
    }
    @objc private func pause() { model.motion.toggle() }
    @objc private func mute() { model.sound.toggle() }
    @objc private func showDesktop() { model.wallpaper.toggle() }
    @objc private func quit() { NSApp.terminate(nil) }
    func popoverDidClose(_ notification: Notification) { preview.stop() }
    func windowWillClose(_ notification: Notification) { preview.stop() }
    #if VERIFY
    var currentView: NSView? {
        popup.isShown ? popup.contentViewController?.view : controls?.contentView
    }
    func dismiss() {
        if popup.isShown { popup.performClose(nil) }
        else { controls?.close() }
    }
    #endif
    func show() {
        model.readLogin()
        if let button=item.button, item.isVisible, button.window?.isVisible == true,
           button.window?.screen != nil {
            popup.show(relativeTo:button.bounds, of:button, preferredEdge:.minY)
            if popup.isShown { preview.start(model); return }
        }
        // Reopening the .app still works if the menu bar is too crowded for our icon.
        if controls == nil {
            let panel = NSPanel(contentViewController:NSHostingController(rootView:Panel(model:model,preview:preview)))
            panel.appearance = NSAppearance(named: .darkAqua)
            panel.delegate = self
            panel.title="Terrarium"
            panel.styleMask = [.titled,.closable,.utilityWindow]
            panel.isReleasedWhenClosed=false
            panel.hidesOnDeactivate = false
            panel.center()
            controls=panel
        }
        NSApp.activate(ignoringOtherApps:true)
        controls?.makeKeyAndOrderFront(nil)
        preview.start(model)
    }
}
