import AppKit

/// Pipsqueak's icon in the menu bar and the menu under it: About, Check for Updates…, Install
/// Browser Extension…, the Services to choose from, Settings and Quit, in an app that shows no other
/// menus.
@MainActor
final class MenuBarItem {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    init(player: PlayerWindowController) {
        item.menu = Self.menu(for: player)
        if let icon = Self.icon() {
            item.button?.image = icon
        } else {
            // Run outside its bundle, as by `swift run`, Pipsqueak has no icon, and an item with
            // nothing to show could not be clicked.
            item.button?.title = "Pipsqueak"
        }
    }

    /// The menu under the icon, with the Services of `player` to choose from.
    static func menu(for player: PlayerWindowController) -> NSMenu {
        let menu = NSMenu()
        menu.items = MainMenu.appItems(services: player.serviceItems())
        return menu
    }

    /// The mouse of the app icon, from Support/MenuBarIcon.svg. It is a template image: the menu bar
    /// draws its shape in the colour of the icons around it, light or dark.
    static func icon(in bundle: Bundle = .main) -> NSImage? {
        guard let icon = bundle.image(forResource: "MenuBarIcon") else { return nil }
        icon.isTemplate = true
        icon.accessibilityDescription = "Pipsqueak"
        return icon
    }
}
