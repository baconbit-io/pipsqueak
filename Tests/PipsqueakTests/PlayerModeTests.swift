import AppKit
import Testing
@testable import Pipsqueak

struct PlayerModeTests {
    private let laptopScreen = NSRect(x: 0, y: 0, width: 1440, height: 875)

    @Test func togglingSwitchesBetweenTheTwoModes() {
        #expect(PlayerMode.browser.toggled == .mini)
        #expect(PlayerMode.mini.toggled == .browser)
    }

    @Test func eachModeRemembersItsFrameUnderItsOwnName() {
        #expect(PlayerMode.browser.frameAutosaveName != PlayerMode.mini.frameAutosaveName)
    }

    @Test func browserStartsCentred() {
        let frame = PlayerMode.browser.defaultFrame(in: laptopScreen)
        #expect(frame.size == NSSize(width: 960, height: 640))
        #expect(frame.midX == laptopScreen.midX)
        #expect(frame.midY == laptopScreen.midY)
    }

    @Test func miniPlayerStartsInTheBottomRightCorner() {
        let frame = PlayerMode.mini.defaultFrame(in: laptopScreen)
        #expect(frame.size == NSSize(width: 480, height: 270))
        #expect(laptopScreen.maxX - frame.maxX == 24)
        #expect(frame.minY - laptopScreen.minY == 24)
    }

    @Test(arguments: PlayerMode.allCases)
    func defaultFrameFitsAScreenSmallerThanThePreferredSize(_ mode: PlayerMode) {
        let smallScreen = NSRect(x: 100, y: 50, width: 400, height: 240)
        #expect(smallScreen.contains(mode.defaultFrame(in: smallScreen)))
    }
}
