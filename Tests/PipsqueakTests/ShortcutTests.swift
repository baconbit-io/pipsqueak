import AppKit
import Testing
import WebKit
@testable import Pipsqueak

/// Who gets a key press first, Pipsqueak or the page, on a page that takes every key it hears, as
/// Netflix's player takes M. `MainMenuTests` checks which command each shortcut is.
@MainActor
struct ShortcutTests {
    @Test func miniPlayerShortcutSwitchesModesWithoutThePageHearingIt() async throws {
        try await withPageThatTakesEveryKey { controller in
            let menu = MainMenu.make()
            menu.aimCommands(at: controller)
            let keyDown = try #require(try KeyPress(key: "m", shift: true).keyDowns().first)

            try controller.press(keyDown, with: menu)
            #expect(controller.mode == .mini)
            try controller.press(keyDown, with: menu)
            #expect(controller.mode == .browser)

            let heard = try await controller.keysHeardByThePage()
            #expect(heard == [])
        }
    }

    @Test func mOnItsOwnReachesThePage() async throws {
        try await withPageThatTakesEveryKey { controller in
            try controller.type("m", keyCode: 46)

            let heard = try await controller.keysHeardByThePage()
            #expect(heard == ["M"])
            #expect(controller.mode == .browser)
        }
    }

    @Test(arguments: [
        (KeyPress(key: "["), "goBack(_:)"),
        (KeyPress(key: "]"), "goForward(_:)"),
        (KeyPress(key: "r"), "reload(_:)"),
        (KeyPress(key: "w"), "performClose(_:)"),
        (KeyPress(key: ","), "showSettings(_:)"),
        (KeyPress(key: "q"), "terminate(_:)"),
    ])
    func shortcutOfPipsqueaksOwnComesBeforeThePage(_ press: KeyPress, _ action: String) async throws {
        try await withPageThatTakesEveryKey { controller in
            let menu = MainMenu.make()
            let commands = ActionRecorder()
            menu.aimCommands(at: commands)

            try controller.press(try #require(try press.keyDowns().first), with: menu)
            #expect(commands.actions == [action])

            let heard = try await controller.keysHeardByThePage()
            #expect(heard == [])
        }
    }

    /// A page may have an undo or a copy of its own.
    @Test(arguments: [
        KeyPress(key: "z"), KeyPress(key: "z", shift: true),
        KeyPress(key: "x"), KeyPress(key: "c"), KeyPress(key: "v"), KeyPress(key: "a"),
    ])
    func editCommandGoesToThePageFirst(_ press: KeyPress) async throws {
        try await withPageThatTakesEveryKey { controller in
            let menu = MainMenu.make()
            let commands = ActionRecorder()
            menu.aimCommands(at: commands)

            try controller.press(try #require(try press.keyDowns().first), with: menu)

            let heard = try await controller.keysHeardByThePage()
            #expect(heard.count == 1)
            #expect(commands.actions == [])
        }
    }

    /// Opens the player on a page that notes each key it hears and leaves none to the app, runs
    /// `body`, and cleans up.
    private func withPageThatTakesEveryKey(
        _ body: @MainActor (PlayerWindowController) async throws -> Void
    ) async throws {
        forgetSavedFrames()
        defer { forgetSavedFrames() }
        let controller = PlayerWindowController(service: .madeUp)
        defer { controller.close() }
        controller.webView.loadHTMLString("""
            <!doctype html>
            <script>
              var heard = [];
              addEventListener('keydown', event => {
                heard.push((event.shiftKey ? '⇧' : '') + (event.metaKey ? '⌘' : '') + event.key.toUpperCase());
                event.preventDefault();
              });
            </script>
            """, baseURL: nil)
        try await eventually("the page has loaded") {
            try await controller.webView.evaluateJavaScript("typeof heard === 'object'") as? Bool == true
        }
        try await body(controller)
    }
}

private extension PlayerWindowController {
    /// Presses a key held with Command, as `NSApplication` does for the window that has the keyboard:
    /// it offers the key to the window, then to the menu if the window did not take it.
    func press(_ keyDown: NSEvent, with menu: NSMenu) throws {
        let window = try #require(window)
        try #require(window.makeFirstResponder(webView))
        // Every test shares the one app, so its menu is this one for the length of the press alone.
        let app = NSApplication.shared
        let menuBefore = app.mainMenu
        app.mainMenu = menu
        defer { app.mainMenu = menuBefore }
        if !window.performKeyEquivalent(with: keyDown) {
            _ = menu.performKeyEquivalent(with: keyDown)
        }
    }

    /// The keys the page has heard. They reach it in the order they were pressed, so once it hears
    /// one more, pressed here, none is still on its way.
    func keysHeardByThePage() async throws -> [String] {
        try type("0", keyCode: 29)
        var heard: [String] = []
        try await eventually("the page hears the last key", within: .seconds(5)) {
            heard = try #require(try await webView.evaluateJavaScript("heard") as? [String])
            return heard.last == "0"
        }
        return heard.dropLast()
    }
}
