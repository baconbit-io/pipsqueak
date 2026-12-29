import AppKit
import Testing
@testable import Pipsqueak

/// The room there is to grab the player's window by, to resize it. AppKit does the resizing, from the
/// presses that go to the window's frame, the view around the content.
@MainActor
struct WindowResizeTests {
    private static let size = NSSize(width: 480, height: 270)

    /// A near miss on the outside resizes the window too, in place of going to the app behind it.
    @Test(arguments: [-3, 2])
    func pressOnEitherSideOfAnEdgeIsTheFrames(inset: CGFloat) throws {
        let player = try self.player()
        let grabbed = NSRect(origin: .zero, size: Self.size).insetBy(dx: inset, dy: inset)
        for point in [
            NSPoint(x: grabbed.minX, y: grabbed.midY), NSPoint(x: grabbed.maxX, y: grabbed.midY),
            NSPoint(x: grabbed.midX, y: grabbed.minY), NSPoint(x: grabbed.midX, y: grabbed.maxY),
        ] {
            #expect(player.frame.hitTest(point) === player.frame, "\(point)")
        }
    }

    /// The corners are round, so what can be seen of one starts some way in from both edges.
    @Test func pressOnWhatShowsOfACornerIsTheFrames() throws {
        let player = try self.player()
        let grabbed = NSRect(origin: .zero, size: Self.size).insetBy(dx: 8, dy: 8)
        for x in [grabbed.minX, grabbed.maxX] {
            for y in [grabbed.minY, grabbed.maxY] {
                #expect(player.frame.hitTest(NSPoint(x: x, y: y)) === player.frame, "\(x), \(y)")
            }
        }
    }

    /// The title bar is over the top of the content, though it is hidden: it leaves the presses there
    /// to the bar and its buttons and, once a bar that floats has faded, to the page.
    @Test func pressUnderTheHiddenTitleBarIsTheContents() throws {
        let docked = try player(barFloats: false)
        let bar = docked.bar
        for button in [
            bar.closeButton, bar.backButton, bar.forwardButton, bar.homeButton, bar.serviceButton, bar.modeButton,
        ] {
            let frame = button.convert(button.bounds, to: nil)
            for x in [frame.minX + 1, frame.midX, frame.maxX - 1] {
                #expect(docked.frame.hitTest(NSPoint(x: x, y: frame.midY)) === button, "\(frame)")
            }
        }
        let title = try bar.titleLabel()
        #expect(docked.frame.hitTest(title.convert(NSPoint(x: title.bounds.midX, y: title.bounds.midY), to: nil)) === bar)
        // The bar drags the window by itself, so AppKit is not to do it as well, as by a title bar.
        #expect(!bar.mouseDownCanMoveWindow)

        let floating = try player(barFloats: true)
        floating.bar.alphaValue = 0
        #expect(floating.page.frame.size == Self.size)
        let underTitleBar = NSPoint(x: Self.size.width / 2, y: Self.size.height - ControlBar.height / 2)
        #expect(floating.frame.hitTest(underTitleBar) === floating.page)
    }

    /// The player's window with the bar and a web view in it, and the window's frame around them.
    private func player(
        barFloats: Bool = true
    ) throws -> (window: PlayerWindow, frame: NSView, bar: ControlBar, page: PlayerWebView) {
        let bar = ControlBar()
        bar.serviceName = "YouTube"
        let page = PlayerWebView()
        let content = PlayerContentView(bar: bar, page: page)
        content.barFloats = barFloats
        let window = PlayerWindow()
        window.contentView = content
        window.setFrame(NSRect(origin: .zero, size: Self.size), display: false)
        window.layoutIfNeeded()
        return (window, try #require(content.superview), bar, page)
    }
}
