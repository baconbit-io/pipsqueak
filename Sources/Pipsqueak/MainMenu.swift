import AppKit
import WebKit

/// The app's keyboard shortcuts. As an agent app Pipsqueak shows no menu bar, but AppKit still
/// matches key presses against the main menu, so this is where the shortcuts are declared.
@MainActor
enum MainMenu {
    static func make() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(submenu("Pipsqueak", [
            item("Quit Pipsqueak", #selector(NSApplication.terminate(_:)), "q"),
        ]))
        menu.addItem(submenu("Edit", [
            item("Undo", Selector(("undo:")), "z"),
            item("Redo", Selector(("redo:")), "Z"),
            .separator(),
            item("Cut", #selector(NSText.cut(_:)), "x"),
            item("Copy", #selector(NSText.copy(_:)), "c"),
            item("Paste", #selector(NSText.paste(_:)), "v"),
            item("Select All", #selector(NSText.selectAll(_:)), "a"),
        ]))
        menu.addItem(submenu("Player", [
            item("Toggle Mini Player", #selector(PlayerWindowController.toggleMiniPlayer(_:)), "M"),
            .separator(),
            // Where the keyboard layout types a bracket only with Option held, AppKit moves these two
            // to other keys, as `allowsAutomaticKeyEquivalentLocalization` says: on Canadian – CSA,
            // ⌘^ and ⌘ç.
            item("Back", #selector(WKWebView.goBack(_:)), "["),
            item("Forward", #selector(WKWebView.goForward(_:)), "]"),
            item("Reload", #selector(WKWebView.reload(_:)), "r"),
            .separator(),
            item("Close", #selector(PlayerWindowController.closePlayer(_:)), "w"),
        ]))
        return menu
    }

    private static func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let submenu = NSMenu(title: title)
        submenu.items = items
        let holder = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        holder.submenu = submenu
        return holder
    }

    /// A shortcut is Command plus `key`; an uppercase `key` adds Shift, which is AppKit's convention.
    private static func item(_ title: String, _ action: Selector, _ key: String) -> NSMenuItem {
        NSMenuItem(title: title, action: action, keyEquivalent: key)
    }
}
