import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var player: PlayerWindowController?
    private var menuBarItem: MenuBarItem?
    private lazy var about: AuxiliaryWindow = {
        let window = AuxiliaryWindow(title: "About Pipsqueak", content: AboutView(build: .current))
        // The name is in the window already, under the icon, and with no title to hold, the title
        // bar is only a band across the top.
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        return window
    }()
    private lazy var settings = AuxiliaryWindow(title: "Pipsqueak Settings", content: SettingsView())

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
        menuBarItem = MenuBarItem()
        let player = PlayerWindowController()
        player.window?.delegate = self
        player.showWindow(nil)
        self.player = player
        NSApp.activate()
    }

    // MARK: Commands

    @objc func showAbout(_ sender: Any?) {
        about.present()
    }

    @objc func showSettings(_ sender: Any?) {
        settings.present()
    }

    // MARK: Quitting

    /// The player is closing, and Pipsqueak quits with it, About or Settings open or not: without
    /// the player they would be all there is of the app, with no way back to it.
    func windowWillClose(_ notification: Notification) {
        NSApp.terminate(nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        player?.rememberFrame()
    }
}
