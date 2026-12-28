import AppKit

/// The two shapes the player window takes.
enum PlayerMode: String, CaseIterable {
    /// A small browser for the Service on show: the control bar sits above the page.
    case browser
    /// A bare video surface: the video fills the window and the control bar shows only under the pointer.
    case mini

    var toggled: PlayerMode {
        switch self {
        case .browser: .mini
        case .mini: .browser
        }
    }

    /// The name under which AppKit remembers this mode's window frame.
    var frameAutosaveName: NSWindow.FrameAutosaveName {
        "PlayerWindow.\(rawValue)"
    }

    /// Where the window goes the first time this mode is used: the browser centred, the mini player
    /// in the bottom-right corner like a Picture-in-Picture window.
    func defaultFrame(in visibleFrame: NSRect) -> NSRect {
        let margin: CGFloat = 24
        let room = visibleFrame.insetBy(dx: margin, dy: margin)
        let size = NSSize(width: min(preferredSize.width, room.width), height: min(preferredSize.height, room.height))
        let origin = switch self {
        case .browser: NSPoint(x: room.midX - size.width / 2, y: room.midY - size.height / 2)
        case .mini: NSPoint(x: room.maxX - size.width, y: room.minY)
        }
        return NSRect(origin: origin, size: size)
    }

    private var preferredSize: NSSize {
        switch self {
        case .browser: NSSize(width: 960, height: 640)
        case .mini: NSSize(width: 480, height: 270)
        }
    }
}
