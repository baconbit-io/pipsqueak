import AppKit
import Testing
@testable import Pipsqueak

/// What the player's window and the windows beside it, About and Settings, have to share.
@MainActor
struct WindowTests {
    /// The player floats above every window at the usual level, so a window that opened there
    /// would open behind it.
    @Test func windowBesideThePlayerOpensAtThePlayersLevel() {
        #expect(AuxiliaryWindow(title: "About", content: NSView()).level == PlayerWindow().level)
    }

    @Test func windowBesideThePlayerIsAsLargeAsWhatItShows() {
        let content = SettingsView()
        let window = AuxiliaryWindow(title: "Settings", content: content)
        #expect(window.contentRect(forFrameRect: window.frame).size == content.fittingSize)
        #expect(content.fittingSize.width > 0 && content.fittingSize.height > 0)
    }

    /// AppKit answers ⌘W by pressing the close button of the window that has the keyboard, and
    /// switches the shortcut off for a window without one, as the player's is, being borderless.
    @Test(arguments: [true, false])
    func commandWClosesTheWindowThatHasTheKeyboard(player: Bool) throws {
        _ = NSApplication.shared
        let window = player ? PlayerWindow() : AuxiliaryWindow(title: "About", content: NSView())
        let closes = CloseRecorder()
        window.delegate = closes
        let menu = MainMenu.make()
        // In place of the responder chain, which leads to the window that has the keyboard.
        for item in menu.items.flatMap({ $0.submenu?.items ?? [] }) {
            item.target = window
        }

        let keyDown = try #require(try KeyPress(key: "w").keyDowns().first)
        _ = menu.performKeyEquivalent(with: keyDown)

        #expect(closes.count == 1)
    }
}

private final class CloseRecorder: NSObject, NSWindowDelegate {
    private(set) var count = 0

    func windowWillClose(_ notification: Notification) {
        count += 1
    }
}
