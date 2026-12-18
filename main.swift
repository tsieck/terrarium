import Cocoa

final class Application: NSObject, NSApplicationDelegate {
    #if VERIFY
    let model = Controller(testing: CommandLine.arguments.contains("--verify-wallpaper"))
    #else
    let model = Controller(testing: false)
    #endif
    var menu: MenuHost?
    var booted = false
    func applicationDidFinishLaunching(_ notification: Notification) {
        menu = MenuHost(model: model)
        model.begin()
        booted = true
        #if VERIFY
        if model.diagnostics { runChecks(model, menu!) }
        #endif
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if booted { menu?.show() }
        return false
    }
    func applicationWillTerminate(_ notification: Notification) { model.teardown() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = Application()
app.delegate = delegate
app.run()
