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

    // MARK: The Services

    @Test func itsListHasTheServicesOfTheMenuUnderTheMenuBarIconInTheSameOrderAndEachIsAnswered() throws {
        // Started on a video, so that no Service's home page is asked for.
        let player = PlayerWindowController(services: Service.all, arrivingVideo: .blankPage)
        let menu = MenuBarItem.menu(for: player).items.filter { $0.representedObject is Service }
        try #require(!menu.isEmpty)

        let list = try player.controlBar.serviceList()
        #expect(list.map(\.title) == menu.map(\.title))
        for item in list {
            let action = try #require(item.action)
            #expect(item.isEnabled && item.target?.responds(to: action) == true, "\(item.title)")
        }
    }

    /// All of the button is its own, its name and its arrow, and the first press acts while another app is
    /// active. Right beside it, on the title, the bar drags the window.
    @Test func pressOnTheServicesNameIsTheButtonsOwnAndOneOnTheTitleBesideItDragsTheWindow() throws {
        let player = try playerContent(barFloats: false)
        let button = player.bar.serviceButton
        let frame = button.convert(button.bounds, to: nil)
        for x in [frame.minX + 1, frame.midX, frame.maxX - 1] {
            #expect(player.content.hitTest(NSPoint(x: x, y: frame.midY)) === button)
        }
        #expect(button.acceptsFirstMouse(for: nil))

        let title = try player.bar.titleLabel()
        let onTitle = title.convert(NSPoint(x: title.bounds.minX + 1, y: title.bounds.midY), to: nil)
        let pressed = try #require(player.content.hitTest(onTitle))
        pressed.mouseDown(with: try mouseDown(at: onTitle, in: player.window))
        #expect(player.window.dragsStarted == 1)
    }

    /// The widest has room for both, and the narrowest is as narrow as the window goes.
    @Test func inANarrowWindowTheTitleGivesUpItsWidthAndTheServicesNameKeepsIts() throws {
        let narrowest = PlayerWindow().contentMinSize.width
        var titleWidths: [CGFloat] = []
        var buttonWidths: [CGFloat] = []
        for width in [960, 480, 320, narrowest] {
            let bar = try playerContent(barFloats: false, width: width).bar
            let title = try bar.titleLabel()
            if titleWidths.isEmpty { #expect(title.frame.width > title.intrinsicContentSize.width) }
            titleWidths.append(title.frame.width)
            buttonWidths.append(bar.serviceButton.frame.width)

            // From left to right, each clear of the one before it, and all of them on the bar.
            let shown = [
                bar.closeButton, bar.backButton, bar.forwardButton, bar.homeButton, bar.serviceButton, title, bar.modeButton,
            ]
            let frames = shown.map { $0.convert($0.bounds, to: bar) }
            #expect(frames.allSatisfy { bar.bounds.contains($0) }, "\(width) wide: \(frames)")
            #expect(zip(frames, frames.dropFirst()).allSatisfy { $0.maxX <= $1.minX }, "\(width) wide: \(frames)")
        }
        #expect(titleWidths == titleWidths.sorted(by: >) && Set(titleWidths).count == titleWidths.count)
        #expect(Set(buttonWidths).count == 1)
        #expect(try #require(buttonWidths.first) > 0)
    }

    /// The bar and a web view, laid out as in the player, in a window that only notes its drags. The bar
    /// names a Service, and has a title that only a wide window has room for.
    private func playerContent(
        barFloats: Bool, width: CGFloat = 480
    ) throws -> (window: DragRecordingWindow, content: PlayerContentView, bar: ControlBar) {
        let bar = ControlBar()
        bar.serviceName = "YouTube"
        bar.title = "Big Buck Bunny 60fps 4K - Official Blender Foundation Short Film - YouTube"
        let content = PlayerContentView(bar: bar, page: PlayerWebView())
        content.barFloats = barFloats
        let window = DragRecordingWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: 270), styleMask: .borderless, backing: .buffered, defer: true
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

extension PlayerWindowController {
    /// The control bar, as it is in the window.
    var controlBar: ControlBar {
        get throws {
            try #require(window?.contentView?.subviews.compactMap { $0 as? ControlBar }.first)
        }
    }
}

extension ControlBar {
    /// The list under the button that names the Service on show, as it is once it opens: what AppKit
    /// shows of it, which leaves out the item that is the button's own title.
    func serviceList() throws -> [NSMenuItem] {
        let menu = try #require(serviceButton.menu)
        menu.update()
        return menu.items.filter { !$0.isHidden }
    }

    /// The page's title, as it is on the bar.
    func titleLabel() throws -> NSTextField {
        try #require(subviews.flatMap(\.subviews).compactMap { $0 as? NSTextField }.first { $0.stringValue == title })
    }
}
