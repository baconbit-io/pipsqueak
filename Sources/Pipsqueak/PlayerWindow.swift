import AppKit

/// A borderless, resizable window that floats above every other window, full-screen apps included.
/// (Joining another app's full-screen space also needs the agent activation policy, set in Info.plist.)
final class PlayerWindow: NSWindow {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .resizable], backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isReleasedWhenClosed = false
        contentMinSize = NSSize(width: 240, height: 135)
        // Transparent, so the content view's rounded corners show.
        isOpaque = false
        backgroundColor = .clear
    }

    // A borderless window declines key status by default, which would leave the page without a keyboard.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    // ⌘W and the bar's ✕ are `performClose`, which presses a window's close button. A borderless
    // window has none, so AppKit would switch ⌘W off for it, and beep at the ✕.
    override func performClose(_ sender: Any?) {
        close()
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem.action == #selector(performClose(_:)) || super.validateMenuItem(menuItem)
    }
}
