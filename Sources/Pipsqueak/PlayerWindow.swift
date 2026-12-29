import AppKit

/// A window with no title bar to be seen, that floats above every other window, full-screen apps included.
/// (Joining another app's full-screen space also needs the agent activation policy, set in Info.plist.)
///
/// It has a title bar all the same, hidden under the content. AppKit gives a borderless window edges
/// 3 points wide, all of them inside it, and corners that its rounding cuts away. One with a title bar
/// has 4 points more outside each edge, where a press would otherwise go to the app behind.
final class PlayerWindow: NSWindow {
    init() {
        super.init(contentRect: .zero, styleMask: [.titled, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        for button in [ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            standardWindowButton(button)?.isHidden = true
        }
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isReleasedWhenClosed = false
        contentMinSize = NSSize(width: 240, height: 135)
        // Black behind the page, as around a video, where a resize gets ahead of it.
        backgroundColor = .black
    }

    // AppKit keeps a window with a title bar whole on the screen as it is shown: it would shorten a player
    // as large as the display to leave the menu bar clear, and bring back one put partly off a side. This
    // one stays as it was left, and is only ever moved down, for its control bar to be within reach.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        let constrained = super.constrainFrameRect(frameRect, to: screen)
        return NSRect(origin: NSPoint(x: frameRect.minX, y: min(frameRect.minY, constrained.minY)), size: frameRect.size)
    }

    // ⌘W and the bar's ✕ are `performClose`, which presses a window's close button. This window's is
    // hidden and switched off, so AppKit would switch ⌘W off for it, and beep at the ✕.
    override func performClose(_ sender: Any?) {
        close()
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem.action == #selector(performClose(_:)) || super.validateMenuItem(menuItem)
    }
}
