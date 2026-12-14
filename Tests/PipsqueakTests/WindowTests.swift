import AppKit
import Testing
@testable import Pipsqueak

/// What the player's window and the windows beside it, About, Settings and the update window,
/// have to share.
@MainActor
struct WindowTests {
    /// The player floats above every window at the usual level, so a window that opened there
    /// would open behind it.
    @Test func windowBesideThePlayerOpensAtThePlayersLevel() {
        #expect(AuxiliaryWindow(title: "About", content: NSView()).level == PlayerWindow().level)
    }

    @Test func windowBesideThePlayerIsAsLargeAsWhatItShows() async throws {
        try await withDefaultsOfItsOwn { defaults in
            let content = SettingsView(defaults: defaults)
            let window = AuxiliaryWindow(title: "Settings", content: content)
            #expect(window.contentRect(forFrameRect: window.frame).size == content.fittingSize)
            #expect(content.fittingSize.width > 0 && content.fittingSize.height > 0)
        }
    }

    /// What a window shows can change while it is open, as the update window's does from one
    /// state to the next. The window follows downwards, and its title bar stays where it is.
    @Test(arguments: [160, 60])
    func windowTakesTheSizeOfWhatItShowsAgainWithItsTitleBarWhereItWas(newHeight: CGFloat) {
        let content = NSView()
        let height = content.heightAnchor.constraint(equalToConstant: 100)
        NSLayoutConstraint.activate([content.widthAnchor.constraint(equalToConstant: 300), height])
        let window = AuxiliaryWindow(title: "Update", content: content)
        window.setFrameOrigin(NSPoint(x: 100, y: 300))
        let topLeft = NSPoint(x: window.frame.minX, y: window.frame.maxY)

        height.constant = newHeight
        window.sizeToContent()

        #expect(window.contentRect(forFrameRect: window.frame).size == NSSize(width: 300, height: newHeight))
        #expect(NSPoint(x: window.frame.minX, y: window.frame.maxY) == topLeft)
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

/// A window's delegate that counts the times the window closes.
final class CloseRecorder: NSObject, NSWindowDelegate {
    private(set) var count = 0

    func windowWillClose(_ notification: Notification) {
        count += 1
    }
}
