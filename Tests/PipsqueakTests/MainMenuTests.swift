import AppKit
import Testing
@testable import Pipsqueak

@MainActor
struct MainMenuTests {
    @Test(arguments: [
        (KeyPress(key: "m", shift: true), "toggleMiniPlayer(_:)"),
        (KeyPress(key: "["), "goBack(_:)"),
        (KeyPress(key: "]"), "goForward(_:)"),
        (KeyPress(key: "r"), "reload(_:)"),
        (KeyPress(key: "w"), "closePlayer(_:)"),
        (KeyPress(key: "q"), "terminate(_:)"),
        (KeyPress(key: "z"), "undo(_:)"),
        (KeyPress(key: "z", shift: true), "redo(_:)"),
        (KeyPress(key: "x"), "cut(_:)"),
        (KeyPress(key: "c"), "copy(_:)"),
        (KeyPress(key: "v"), "paste(_:)"),
        (KeyPress(key: "a"), "selectAll(_:)"),
    ])
    func shortcutSendsItsAction(_ press: KeyPress, _ action: String) throws {
        let sent = try actions(sentBy: press)
        #expect(sent == [action])
    }

    @Test func miniPlayerShortcutNeedsShift() throws {
        let sent = try actions(sentBy: KeyPress(key: "m"))
        #expect(sent.isEmpty)
    }

    /// Makes the key press against the menu, whose items are pointed at a recorder in place of the
    /// responder chain, and reports the actions that arrive.
    private func actions(sentBy press: KeyPress) throws -> [String] {
        _ = NSApplication.shared
        let recorder = ActionRecorder()
        let menu = MainMenu.make()
        for item in menu.items.flatMap({ $0.submenu?.items ?? [] }) {
            item.target = recorder
        }
        _ = menu.performKeyEquivalent(with: try press.event())
        return recorder.actions
    }
}

/// Command plus a key, with or without Shift.
struct KeyPress: Sendable, CustomTestStringConvertible {
    let key: String
    var shift = false

    var testDescription: String { "⌘\(shift ? "⇧" : "")\(key.uppercased())" }

    /// The key-down event this press makes on the current keyboard layout. The system shapes it from
    /// a key code, as it does a real key press: menus do not match an event assembled by hand from
    /// characters the same way.
    func event() throws -> NSEvent {
        let flags: CGEventFlags = shift ? [.maskCommand, .maskShift] : .maskCommand
        let keyDowns = (0..<128).lazy.compactMap { keyCode -> NSEvent? in
            let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: true)
            keyDown?.flags = flags
            return keyDown.flatMap(NSEvent.init(cgEvent:))
        }
        return try #require(
            keyDowns.first { $0.type == .keyDown && $0.charactersIgnoringModifiers?.lowercased() == key },
            "No key on this keyboard layout types \(testDescription)"
        )
    }
}

/// Answers every action the menu can send, and remembers which ones it was sent.
private final class ActionRecorder: NSObject {
    private(set) var actions: [String] = []

    @objc func toggleMiniPlayer(_ sender: Any?) { actions.append(#function) }
    @objc func closePlayer(_ sender: Any?) { actions.append(#function) }
    @objc func goBack(_ sender: Any?) { actions.append(#function) }
    @objc func goForward(_ sender: Any?) { actions.append(#function) }
    @objc func reload(_ sender: Any?) { actions.append(#function) }
    @objc func terminate(_ sender: Any?) { actions.append(#function) }
    @objc func undo(_ sender: Any?) { actions.append(#function) }
    @objc func redo(_ sender: Any?) { actions.append(#function) }
    @objc func cut(_ sender: Any?) { actions.append(#function) }
    @objc func copy(_ sender: Any?) { actions.append(#function) }
    @objc func paste(_ sender: Any?) { actions.append(#function) }
    @objc func selectAll(_ sender: Any?) { actions.append(#function) }
}
