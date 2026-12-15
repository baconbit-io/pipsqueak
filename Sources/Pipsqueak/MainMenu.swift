import AppKit
import WebKit

/// The app's keyboard shortcuts. As an agent app Pipsqueak shows no menu bar, but AppKit still
/// matches key presses against the main menu, so this is where the shortcuts are declared. The
/// first of its menus does show: it is the one under the icon in the menu bar.
@MainActor
enum MainMenu {
    static func make() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(submenu("Pipsqueak", appItems()))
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
            // Whichever window has the keyboard: the player, or one of those that open beside it.
            item("Close", #selector(NSWindow.performClose(_:)), "w"),
        ]))
        return menu
    }

    /// The commands of the app itself, which the menu under the icon in the menu bar offers too.
    /// Each use needs items of its own, as an item goes in one menu only.
    static func appItems() -> [NSMenuItem] {
        [
            item("About Pipsqueak", #selector(AppDelegate.showAbout(_:)), ""),
            item("Check for Updates…", #selector(AppDelegate.checkForUpdates(_:)), ""),
            item("Install Browser Extension…", #selector(AppDelegate.installBrowserExtension(_:)), ""),
            .separator(),
            item("Settings…", #selector(AppDelegate.showSettings(_:)), ","),
            .separator(),
            item("Quit Pipsqueak", #selector(NSApplication.terminate(_:)), "q"),
        ]
    }

    private static func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let submenu = NSMenu(title: title)
        submenu.items = items
        let holder = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        holder.submenu = submenu
        return holder
    }

    /// A shortcut is Command plus `key`, or none where `key` is empty; an uppercase `key` adds Shift,
    /// which is AppKit's convention.
    private static func item(_ title: String, _ action: Selector, _ key: String) -> NSMenuItem {
        NSMenuItem(title: title, action: action, keyEquivalent: key)
    }
}
