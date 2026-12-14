import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var player: PlayerWindowController?
    private var menuBarItem: MenuBarItem?
    private var updater: Updater?
    private lazy var about: AuxiliaryWindow = {
        let window = AuxiliaryWindow(title: "About Pipsqueak", content: AboutView(build: .current))
        // The name is in the window already, under the icon, and with no title to hold, the title
        // bar is only a band across the top.
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        return window
    }()
    private lazy var settings = AuxiliaryWindow(
        title: "Pipsqueak Settings", content: SettingsView(defaults: .standard)
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
        menuBarItem = MenuBarItem()
        // The one place the updater is handed the real world: GitHub, the app's defaults, the
        // clock, the browser, the screen, and the app's own bundle, with the quit that an install
        // ends in.
        let updater = Updater(surroundings: .real(build: .current))
        self.updater = updater
        let player = PlayerWindowController()
        player.window?.delegate = self
        player.showWindow(nil)
        self.player = player
        NSApp.activate()
        // After the player is shown, and in a task of its own, which starts once this method has
        // returned: the player waits for nothing of the check, however slow GitHub is.
        Task { await updater.checkOnStart() }
    }

    // MARK: Commands

    @objc func showAbout(_ sender: Any?) {
        about.present()
    }

    @objc func showSettings(_ sender: Any?) {
        settings.present()
    }

    @objc func checkForUpdates(_ sender: Any?) {
        Task { await updater?.checkForUpdates() }
    }

    // MARK: Quitting

    /// The player is closing, and Pipsqueak quits with it, whichever of About, Settings and the
    /// update window is open: without the player they would be all there is of the app, with no
    /// way back to it.
    ///
    /// It quits at once while an update is being installed too, and waits for nothing of it. An
    /// install keeps to a temporary folder until it puts the new bundle in the place of this one,
    /// which it does on the main thread, where this quit is made as well: the quit comes before the
    /// swap or after it, and never between the moves a swap takes on a disk that cannot swap two
    /// names at once. What is left in the temporary folder is macOS's to clear away.
    func windowWillClose(_ notification: Notification) {
        NSApp.terminate(nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        player?.rememberFrame()
    }
}
