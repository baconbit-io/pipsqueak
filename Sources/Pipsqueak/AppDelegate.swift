import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var player: PlayerWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
        let player = PlayerWindowController()
        player.showWindow(nil)
        self.player = player
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        player?.rememberFrame()
    }
}
