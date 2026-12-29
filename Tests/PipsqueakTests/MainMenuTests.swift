import AppKit
import Testing
@testable import Pipsqueak

@MainActor
struct MainMenuTests {
    @Test(arguments: [
        (KeyPress(key: "m", shift: true), "toggleMiniPlayer(_:)"),
        (KeyPress(key: "["), "goBack(_:)"),
        (KeyPress(key: "]"), "goForward(_:)"),
        (KeyPress(key: "h", shift: true), "goHome(_:)"),
        (KeyPress(key: "r"), "reload(_:)"),
        (KeyPress(key: "w"), "performClose(_:)"),
        (KeyPress(key: ","), "showSettings(_:)"),
        (KeyPress(key: "q"), "terminate(_:)"),
        (KeyPress(key: "z"), "undo(_:)"),
        (KeyPress(key: "z", shift: true), "redo(_:)"),
        (KeyPress(key: "x"), "cut(_:)"),
        (KeyPress(key: "c"), "copy(_:)"),
        (KeyPress(key: "v"), "paste(_:)"),
        (KeyPress(key: "a"), "selectAll(_:)"),
    ])
    func shortcutSendsItsAction(_ press: KeyPress, _ action: String) throws {
        for keyDown in try press.keyDowns() {
            #expect(actions(sentBy: keyDown) == [action])
        }
    }

    @Test func miniPlayerShortcutNeedsShift() throws {
        for keyDown in try KeyPress(key: "m").keyDowns() {
            #expect(actions(sentBy: keyDown).isEmpty)
        }
    }

    @Test func menuUnderTheMenuBarIconOffersTheServicesAboveSettingsAndEveryCommandInItIsAnswered() throws {
        // Started on a video, so that no Service's home page is asked for.
        let player = PlayerWindowController(services: Service.all, arrivingVideo: .blankPage)
        let menu = MenuBarItem.menu(for: player)
        #expect(menu.items.map { $0.isSeparatorItem ? "-" : $0.title } == [
            "About Pipsqueak", "Check for Updates…", "Install Browser Extension…", "-",
            "YouTube", "Netflix", "-",
            "Settings…", "-",
            "Quit Pipsqueak",
        ])
        // All but the last two are chosen from the menu alone.
        let commands = menu.items.filter { !$0.isSeparatorItem }
        #expect(commands.map(\.keyEquivalent) == ["", "", "", "", "", ",", "q"])

        // The menu is used from other apps, where the app and its delegate are all there is to
        // answer a command that is sent to nobody in particular, and a command that nobody answers is
        // greyed out.
        let app = NSApplication.shared
        let delegate = AppDelegate()
        for command in commands {
            let action = try #require(command.action)
            let answers: [AnyObject] = command.target.map { [$0] } ?? [app, delegate]
            #expect(answers.contains { $0.responds(to: action) }, "\(command.title)")
        }
    }

    /// Makes the key press against the menu, whose items are pointed at a recorder in place of the
    /// responder chain, and reports the actions that arrive.
    private func actions(sentBy keyDown: NSEvent) -> [String] {
        _ = NSApplication.shared
        let recorder = ActionRecorder()
        let menu = MainMenu.make()
        menu.aimCommands(at: recorder)
        _ = menu.performKeyEquivalent(with: keyDown)
        return recorder.actions
    }
}

/// Command plus a key, with or without Shift.
struct KeyPress: Sendable, CustomTestStringConvertible {
    let key: String
    var shift = false

    var testDescription: String { "⌘\(shift ? "⇧" : "")\(key.uppercased())" }

    /// The key-down events that are this press on the selected keyboard layout: those answered by a
    /// menu item made here with this press for its shortcut.
    ///
    /// AppKit is asked because the key is AppKit's to say, and it is not always the key that types
    /// the character. Canadian – CSA types a bracket only with Option held, and there ⌘[ is the key
    /// that types ^.
    @MainActor func keyDowns() throws -> [NSEvent] {
        _ = NSApplication.shared
        let candidates = everyKeyDown()
        try #require(!candidates.isEmpty, "The system made no key-down event")

        let listener = Listener()
        let item = NSMenuItem(title: testDescription, action: #selector(Listener.hear(_:)), keyEquivalent: key)
        item.keyEquivalentModifierMask = shift ? [.command, .shift] : .command
        item.target = listener
        let menu = NSMenu()
        menu.addItem(item)
        // The item does not keep its target.
        let keyDowns = withExtendedLifetime(listener) { candidates.filter(menu.performKeyEquivalent(with:)) }
        try #require(!keyDowns.isEmpty, "AppKit has \(testDescription) on no key of this keyboard layout")
        return keyDowns
    }

    /// The key-down event of every key on the selected keyboard layout, with this press's modifiers.
    /// The system shapes each from a key code, as it does a real key press: menus do not match an
    /// event assembled by hand from characters the same way. One made as ⌘[ is answered even on
    /// Canadian – CSA, where no key press is ⌘[.
    private func everyKeyDown() -> [NSEvent] {
        let flags: CGEventFlags = shift ? [.maskCommand, .maskShift] : .maskCommand
        return (0..<128).compactMap { keyCode in
            let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: true)
            keyDown?.flags = flags
            // The modifier keys make an event of another type, which has no characters to ask for.
            return keyDown.flatMap(NSEvent.init(cgEvent:)).flatMap { $0.type == .keyDown ? $0 : nil }
        }
    }
}

/// Somewhere for a menu item to send its action, which it must have to answer a key press.
private final class Listener: NSObject {
    @objc func hear(_ sender: Any?) {}
}

extension NSMenu {
    /// Has `target` answer every command of this main menu, in place of the responder chain, which
    /// starts at the window that has the keyboard: in a test none has.
    func aimCommands(at target: AnyObject) {
        for item in items.flatMap({ $0.submenu?.items ?? [] }) {
            item.target = target
        }
    }
}

/// Answers every action the menu can send, and remembers which ones it was sent.
final class ActionRecorder: NSObject {
    private(set) var actions: [String] = []

    @objc func toggleMiniPlayer(_ sender: Any?) { actions.append(#function) }
    @objc func performClose(_ sender: Any?) { actions.append(#function) }
    @objc func showAbout(_ sender: Any?) { actions.append(#function) }
    @objc func checkForUpdates(_ sender: Any?) { actions.append(#function) }
    @objc func installBrowserExtension(_ sender: Any?) { actions.append(#function) }
    @objc func showSettings(_ sender: Any?) { actions.append(#function) }
    @objc func goBack(_ sender: Any?) { actions.append(#function) }
    @objc func goForward(_ sender: Any?) { actions.append(#function) }
    @objc func goHome(_ sender: Any?) { actions.append(#function) }
    @objc func reload(_ sender: Any?) { actions.append(#function) }
    @objc func terminate(_ sender: Any?) { actions.append(#function) }
    @objc func undo(_ sender: Any?) { actions.append(#function) }
    @objc func redo(_ sender: Any?) { actions.append(#function) }
    @objc func cut(_ sender: Any?) { actions.append(#function) }
    @objc func copy(_ sender: Any?) { actions.append(#function) }
    @objc func paste(_ sender: Any?) { actions.append(#function) }
    @objc func selectAll(_ sender: Any?) { actions.append(#function) }
}
