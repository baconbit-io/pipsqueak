import AppKit
import OSLog

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Pipsqueak", category: "links")
    nonisolated private static let extensionLog = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "Pipsqueak", category: "extension")

    private var player: PlayerWindowController?
    /// A video from a Pipsqueak link that came before the Player was there, for it to start on.
    private var heldVideo: URL?
    private var menuBarItem: MenuBarItem?
    private var updater: Updater?
    private let browserExtension = BrowserExtension.real()
    /// The window of Install Browser Extension…, which shows what came of the install it was opened
    /// for.
    private lazy var browserExtensionWindow = AuxiliaryWindow(
        title: "Pipsqueak Browser Extension", content: NSView()
    )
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

    func applicationWillFinishLaunching(_ notification: Notification) {
        // In place of AppKit's own handler, and before launching finishes, so that no Pipsqueak link
        // is missed: macOS does not say whether a link that starts Pipsqueak comes before
        // applicationDidFinishLaunching or after it, and both have been reported. One that comes
        // before is held for the Player to start on.
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(receivePipsqueakLink(_:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
        menuBarItem = MenuBarItem()
        // The one place the updater is handed the real world: GitHub, the app's defaults, the
        // clock, the browser, the screen, and the app's own bundle, with the quit that an install
        // ends in.
        let updater = Updater(surroundings: .real(build: .current))
        self.updater = updater
        let player = PlayerWindowController(arrivingVideo: heldVideo)
        heldVideo = nil
        player.window?.delegate = self
        player.showWindow(nil)
        self.player = player
        NSApp.activate()
        // After the player is shown, and in a task of its own, which starts once this method has
        // returned: the player waits for nothing of the check, however slow GitHub is.
        Task { await updater.checkOnStart() }
        // A newer Pipsqueak, put in place by an update or by hand, brings a newer Extension: where it
        // is installed, it takes the place of the one the browser loads, and reloads itself there
        // once a browser window comes to the front. Off the main thread, for the player's sake.
        let browserExtension = self.browserExtension
        Task.detached(priority: .utility) {
            do {
                if try browserExtension.updateIfInstalled() {
                    Self.extensionLog.notice("Updated the Extension the browser loads")
                }
            } catch {
                Self.extensionLog.error(
                    "Could not update the Extension the browser loads: \(String(describing: error))")
            }
        }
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

    /// Puts the Extension where the browser loads it from, afresh each time it is chosen, and shows
    /// the steps that load it there, or what kept it from being put there.
    @objc func installBrowserExtension(_ sender: Any?) {
        var failure: (any Error)?
        do {
            try browserExtension.install()
        } catch {
            failure = error
            Self.extensionLog.error("Could not install the Extension: \(String(describing: error))")
        }
        browserExtensionWindow.contentView = BrowserExtensionView(
            folder: browserExtension.installed, failure: failure)
        browserExtensionWindow.sizeToContent()
        browserExtensionWindow.present()
    }

    // MARK: Pipsqueak links

    /// A Pipsqueak link, from the Extension or anything else. A video `PipsqueakLink` accepts goes
    /// to the Player, or waits for it while Pipsqueak is starting; any other link changes nothing
    /// but a line in the log.
    @objc private func receivePipsqueakLink(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        let text = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue
        guard let video = text.flatMap(URL.init(string:)).flatMap(PipsqueakLink.video(for:)) else {
            Self.log.notice("Ignored a link that names no YouTube video: \(text ?? "nothing", privacy: .private)")
            return
        }
        if let player {
            player.show(arrivingVideo: video)
        } else {
            heldVideo = video
        }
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
