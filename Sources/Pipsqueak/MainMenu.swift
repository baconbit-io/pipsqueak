import AppKit
import WebKit

/// The app's keyboard shortcuts. As an agent app Pipsqueak shows no menu bar, but AppKit still
/// matches key presses against the main menu, so this is where the shortcuts are declared. The
/// commands of the first of its menus do show, under the icon in the menu bar, with the Services.
@MainActor
enum MainMenu {
    private static let editTitle = "Edit"

    static func make() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(submenu("Pipsqueak", appItems()))
        menu.addItem(submenu(editTitle, [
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
            item("Home", #selector(PlayerWindowController.goHome(_:)), "H"),
            item("Reload", #selector(WKWebView.reload(_:)), "r"),
            .separator(),
            // Whichever window has the keyboard: the player, or one of those that open beside it.
            item("Close", #selector(NSWindow.performClose(_:)), "w"),
        ]))
        return menu
    }

    /// The commands of the app itself, which the menu under the icon in the menu bar offers too. Each use
    /// needs items of its own, as an item goes in one menu only.
    ///
    /// That menu also has `services`, the items that choose a Service, in a group above Settings…. They
    /// have no shortcuts, so the main menu, which nobody sees, does without them.
    static func appItems(services: [NSMenuItem] = []) -> [NSMenuItem] {
        [
            item("About Pipsqueak", #selector(AppDelegate.showAbout(_:)), ""),
            item("Check for Updates…", #selector(AppDelegate.checkForUpdates(_:)), ""),
            item("Install Browser Extension…", #selector(AppDelegate.installBrowserExtension(_:)), ""),
            .separator(),
        ] + (services.isEmpty ? [] : services + [.separator()]) + [
            item("Settings…", #selector(AppDelegate.showSettings(_:)), ","),
            .separator(),
            item("Quit Pipsqueak", #selector(NSApplication.terminate(_:)), "q"),
        ]
    }

    /// Performs the command of Pipsqueak's own that `keyDown` is the shortcut of, and answers whether
    /// it did: not where there is none, nor where it is switched off, as Back is with nothing to go
    /// back to. The Edit commands are left out. A page may have an undo or a copy of its own, so they
    /// get only what the page leaves.
    static func performOwnCommand(for keyDown: NSEvent) -> Bool {
        let menus = NSApp.mainMenu?.items.compactMap(\.submenu) ?? []
        return menus.contains { $0.title != editTitle && $0.performKeyEquivalent(with: keyDown) }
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
