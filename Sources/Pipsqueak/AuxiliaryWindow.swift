import AppKit

/// A window Pipsqueak opens beside the player, such as About: titled, as large as what it shows,
/// and closed by its button or ⌘W.
final class AuxiliaryWindow: NSWindow {
    init(title: String, content: NSView) {
        super.init(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: true)
        self.title = title
        // The player's level. At the usual one the window would open behind the player, which floats
        // above every window there and, in the middle of the screen, covers where this one opens.
        level = .floating
        // Opens on the Space in view, an app's full-screen Space included, as the player is there too.
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        isReleasedWhenClosed = false
        contentView = content
        sizeToContent()
    }

    /// Takes the size of what the window shows. The window does this when it is made, and is
    /// asked to again whenever what it shows has changed, as the update window's does: it grows
    /// or shrinks downwards, its title bar staying where it is.
    func sizeToContent() {
        guard let contentView else { return }
        setContentSize(contentView.fittingSize)
    }

    /// Opens the window in the middle of the screen, or brings it forward from where it is.
    func present() {
        if !isVisible {
            center()
        }
        bringForward()
    }
}

extension NSWindow {
    /// Shows the window in front of every app's, with the keyboard, for a command of the menu under the
    /// icon in the menu bar or of the control bar.
    func bringForward() {
        // Both are used from other apps, and a window of an app that is not the active one gets no
        // keyboard: what is typed would go to the app in front. `activate()` only asks to be the active
        // app, and macOS 27 was seen to refuse an app that the user is not in already.
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
    }
}
