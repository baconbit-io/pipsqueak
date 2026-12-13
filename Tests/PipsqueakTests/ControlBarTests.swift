import AppKit
import Testing
@testable import Pipsqueak

@MainActor
struct ControlBarTests {
    /// Docked, the bar has the top of the window to itself. Floating, it lies over the page, and
    /// AppKit starts no window drag of its own over a web view.
    @Test(arguments: [false, true])
    func pressOnTheBarDragsTheWindow(barFloats: Bool) throws {
        let player = try playerContent(barFloats: barFloats)
        let onTitle = NSPoint(x: player.content.bounds.midX, y: player.content.bounds.maxY - ControlBar.height / 2)

        let pressed = try #require(player.content.hitTest(onTitle))
        pressed.mouseDown(with: try mouseDown(at: onTitle, in: player.window))

        #expect(player.window.dragsStarted == 1)
    }

    @Test func pressOnAButtonIsTheButtonsOwn() throws {
        let player = try playerContent(barFloats: true)
        let button = player.bar.closeButton
        let onButton = button.convert(NSPoint(x: button.bounds.midX, y: button.bounds.midY), to: nil)

        #expect(player.content.hitTest(onButton) === button)
    }

    /// The bar and a web view, laid out as in the player, in a window that only notes its drags.
    private func playerContent(
        barFloats: Bool
    ) throws -> (window: DragRecordingWindow, content: PlayerContentView, bar: ControlBar) {
        let bar = ControlBar()
        let content = PlayerContentView(bar: bar, page: PlayerWebView())
        content.barFloats = barFloats
        let window = DragRecordingWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 270), styleMask: .borderless, backing: .buffered, defer: true
        )
        window.isReleasedWhenClosed = false
        window.contentView = content
        content.layoutSubtreeIfNeeded()
        return (window, content, bar)
    }

    private func mouseDown(at point: NSPoint, in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: .leftMouseDown, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }
}

/// A window that notes the drags it is asked to start, in place of starting them.
private final class DragRecordingWindow: NSWindow {
    private(set) var dragsStarted = 0

    override func performDrag(with event: NSEvent) {
        dragsStarted += 1
    }
}
