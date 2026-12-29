import AppKit
import Combine
import Testing
import WebKit
@testable import Pipsqueak

/// A Player with two Services, on pages that `LocalSites` answers for, with no network: which of the
/// two is on show, and what follows it.
@MainActor
@Suite(.serialized)
struct ServiceOnShowTests {
    @Test func itIsTheOneWhosePageLoadedLastWithBackAndForwardToo() async throws {
        try await withPlayer { controller, sites in
            let page = controller.webView
            #expect(controller.serviceOnShow.name == "Videos")

            try await sites.show("shows.localhost", "/watch/1", in: page)
            #expect(controller.serviceOnShow.name == "Shows")
            try await sites.show("www.videos.localhost", "/watch/2", in: page)
            #expect(controller.serviceOnShow.name == "Videos")

            page.goBack()
            try await eventually("Shows is on show again") { controller.serviceOnShow.name == "Shows" }
            page.goForward()
            try await eventually("Videos is on show again") { controller.serviceOnShow.name == "Videos" }
        }
    }

    @Test func aPageThatBelongsToNeitherLeavesItAsItWas() async throws {
        try await withPlayer { controller, sites in
            let page = controller.webView
            try await sites.show("shows.localhost", "/watch/1", in: page)

            try await sites.show("other.localhost", "/", in: page)
            #expect(controller.serviceOnShow.name == "Shows")

            page.load(URLRequest(url: .blankPage))
            try await eventually("the page is blank") { try await page.shows(.blankPage) }
            #expect(controller.serviceOnShow.name == "Shows")

            // The page that says a load failed takes the place of the other Service's.
            sites.answer = false
            page.load(URLRequest(url: try sites.address("videos.localhost", "/watch/1")))
            try await eventually("the load has failed") { page.title == "Can’t load page" }
            #expect(controller.serviceOnShow.name == "Shows")
        }
    }

    @Test func whoeverListensHearsOfItToBeginWithAndEachTimeItChanges() async throws {
        try await withPlayer { controller, sites in
            var heard: [String] = []
            let listening = controller.$serviceOnShow.sink { heard.append($0.name) }
            defer { listening.cancel() }
            #expect(heard == ["Videos"])

            for (host, path) in [
                ("videos.localhost", "/"), ("shows.localhost", "/"), ("shows.localhost", "/watch/1"),
                ("other.localhost", "/"), ("shows.localhost", "/watch/2"), ("videos.localhost", "/watch/1"),
            ] {
                try await sites.show(host, path, in: controller.webView)
            }
            #expect(heard == ["Videos", "Shows", "Videos"])
        }
    }

    /// A link may ask for a window of its own, and is judged the same. The page a Service signs in
    /// through belongs to neither, so there the Service on show is still the one that signs in.
    @Test(arguments: ["_self", "_blank"])
    func aLinkStaysInThePlayerOnlyIfItIsOfTheServiceOnShow(target: String) async throws {
        try await withPlayer { controller, sites in
            let page = controller.webView
            var opened: [URL] = []
            controller.openInDefaultBrowser = { opened.append($0) }

            for (service, other) in [("shows", "videos"), ("videos", "shows")] {
                try await sites.show("\(service).localhost", "/", in: page)
                let others = try sites.address("\(other).localhost", "/watch/1")
                let leaving = [
                    others,
                    try sites.address("accounts.localhost", "/\(other)/signin"),
                    try sites.address("elsewhere.localhost", "/"),
                ]
                opened = []
                for link in leaving {
                    try await page.follow(link, target: target)
                    try await eventually("\(link) opens in the Default browser") { opened.last == link }
                }

                let signIn = try sites.address("accounts.localhost", "/\(service)/signin")
                try await page.follow(signIn, target: target)
                try await eventually("\(signIn) shows in the Player") { try await page.shows(signIn) }
                try await page.follow(others, target: target)
                try await eventually("\(others) opens in the Default browser") { opened.last == others }

                let own = try sites.address("www.\(service).localhost", "/watch/1")
                try await page.follow(own, target: target)
                try await eventually("\(own) shows in the Player") { try await page.shows(own) }
                #expect(opened == leaving + [others])
            }
        }
    }

    /// The page that says a load failed has one link, Try again, and what failed may be the other
    /// Service's, or a page of neither that a script or a form was on its way to. It is still for the
    /// Player, wherever its address leads to, and in a window of its own as well.
    @Test(arguments: ["shows.localhost", "elsewhere.localhost"], ["_self", "_blank"])
    func tryingAgainStaysInThePlayerWhateverFailedToLoad(host: String, target: String) async throws {
        try await withPlayer { controller, sites in
            let page = controller.webView
            var opened: [URL] = []
            controller.openInDefaultBrowser = { opened.append($0) }
            try await sites.show("videos.localhost", "/", in: page)

            sites.answer = false
            page.load(URLRequest(url: try sites.address(host, "/moved/watch/1")))
            try await eventually("the load has failed") { page.title == "Can’t load page" }
            sites.answer = true
            _ = try await page.evaluateJavaScript("""
                Object.assign(document.links[0], { target: '\(target)' }).click(); true
                """)

            let video = try sites.address(host, "/watch/1")
            try await eventually("the page shows in the Player") { try await page.shows(video) || !opened.isEmpty }
            #expect(opened == [])
            #expect(controller.serviceOnShow.name == (host == "shows.localhost" ? "Shows" : "Videos"))
        }
    }

    /// The app hears of both in the order the page asks, so once the second has opened, the first has
    /// been dealt with.
    @Test(arguments: ["a link", "window.open"])
    func aPageCanOpenAMailAddressAndNoOtherApp(asking: String) async throws {
        try await withPlayer { controller, sites in
            let page = controller.webView
            var opened: [URL] = []
            controller.openInDefaultBrowser = { opened.append($0) }
            try await sites.show("videos.localhost", "/watch/1", in: page)

            let mail = try #require(URL(string: "mailto:someone@example.com"))
            let app = try #require(URL(string: "other-app://watch/1"))
            for address in [app, mail] {
                if asking == "window.open" {
                    _ = try await page.evaluateJavaScript("window.open('\(address)'); true")
                } else {
                    try await page.follow(address)
                }
            }
            try await eventually("the link to a mail address opens") { opened.last == mail }
            #expect(opened == [mail])
            #expect(try await page.shows(try sites.address("videos.localhost", "/watch/1")))
        }
    }

    /// A script that WebKit adds to a page runs with nobody having clicked, unlike one a test evaluates.
    @Test func aPageOpensNoWindowUntilItIsClicked() async throws {
        try await withPlayer { controller, sites in
            let page = controller.webView
            var opened: [URL] = []
            controller.openInDefaultBrowser = { opened.append($0) }
            let elsewhere = try sites.address("elsewhere.localhost", "/")
            page.configuration.userContentController.addUserScript(WKUserScript(
                source: "window.open('\(elsewhere)#unasked')", injectionTime: .atDocumentEnd, forMainFrameOnly: true
            ))
            try await sites.show("videos.localhost", "/watch/1", in: page)

            _ = try await page.evaluateJavaScript("window.open('\(elsewhere)#clicked'); true")
            try await eventually("the window that was asked for opens") { opened.last?.fragment() == "clicked" }
            #expect(opened.map { $0.fragment() } == ["clicked"])
        }
    }

    // MARK: Choosing a Service

    /// The two places that offer the Services: the menu under the menu bar icon, and the control bar.
    enum Place: CaseIterable {
        case menu, bar

        @MainActor func list(of controller: PlayerWindowController) throws -> NSMenu {
            switch self {
            case .menu: MenuBarItem.menu(for: controller)
            case .bar: try #require(try controller.controlBar.serviceButton.menu)
            }
        }
    }

    @Test(arguments: Place.allCases)
    func choosingAServiceGoesToItsHomePageAndBackReturnsToThePageThatWasShowing(chosenFrom place: Place) async throws {
        try await withPlayer { controller, sites in
            let page = controller.webView
            let list = try place.list(of: controller)
            try await sites.show("videos.localhost", "/watch/1", in: page)

            // The other Service, and the one already on show.
            for service in ["Shows", "Videos"] {
                list.choose(service)
                let home = try sites.address("\(service.lowercased()).localhost", "/home")
                try await eventually("the home page of \(service) shows") { try await page.shows(home) }
                #expect(controller.serviceOnShow.name == service)

                page.goBack()
                let video = try sites.address("videos.localhost", "/watch/1")
                try await eventually("the video shows again") { try await page.shows(video) }
                #expect(controller.serviceOnShow.name == "Videos")
            }
        }
    }

    /// A Move can start Pipsqueak on a video of either Service, whichever it would have opened on. Back has
    /// nowhere to go then, and the bar over the video does not name the Service.
    @Test(arguments: ["Videos", "Shows"])
    func homeLeadsFromAVideoThatStartedThePlayerToTheHomePageOfItsService(service: String) async throws {
        let host = "\(service.lowercased()).localhost"
        try await withPlayer(startingOn: (host, "/watch/1")) { controller, sites in
            let page = controller.webView
            let video = try sites.address(host, "/watch/1")
            try await eventually("the video shows") { try await page.shows(video) }
            #expect(controller.mode == .mini && !page.canGoBack)

            try controller.controlBar.homeButton.performClick(nil)
            let home = try sites.address(host, "/home")
            try await eventually("the home page of \(service) shows") { try await page.shows(home) }
            #expect(controller.mode == .browser)
            #expect(controller.serviceOnShow.name == service)

            page.goBack()
            try await eventually("the video shows again") { try await page.shows(video) }
        }
    }

    @Test func theNameOnTheBarAndTheTickInBothListsFollowTheServiceOnShow() async throws {
        try await withPlayer { controller, sites in
            let page = controller.webView
            let bar = try controller.controlBar
            let lists = try Place.allCases.map { try $0.list(of: controller) }
            #expect(bar.serviceButton.title == "Videos")
            #expect(lists.map { $0.titlesWithATick() } == [["Videos"], ["Videos"]])

            try await sites.show("videos.localhost", "/watch/1", in: page)
            #expect(bar.serviceButton.title == "Videos")
            #expect(lists.map { $0.titlesWithATick() } == [["Videos"], ["Videos"]])

            lists[0].choose("Shows")
            let home = try sites.address("shows.localhost", "/home")
            try await eventually("the home page of Shows shows") { try await page.shows(home) }
            #expect(bar.serviceButton.title == "Shows")
            #expect(lists.map { $0.titlesWithATick() } == [["Shows"], ["Shows"]])

            page.goBack()
            let video = try sites.address("videos.localhost", "/watch/1")
            try await eventually("the video shows again") { try await page.shows(video) }
            #expect(bar.serviceButton.title == "Videos")
            #expect(lists.map { $0.titlesWithATick() } == [["Videos"], ["Videos"]])

            let arriving = try sites.address("shows.localhost", "/watch/2")
            controller.show(arrivingVideo: arriving)
            try await eventually("the video that arrived shows") { try await page.shows(arriving) }
            #expect(bar.serviceButton.title == "Shows")
            #expect(lists.map { $0.titlesWithATick() } == [["Shows"], ["Shows"]])
        }
    }

    /// A button with a list may well show what was clicked in it, whatever comes of the click.
    @Test func aServiceChosenOnTheBarWhosePageFailsToLoadIsNotTheOneItNames() async throws {
        try await withPlayer { controller, sites in
            let page = controller.webView
            let list = try Place.bar.list(of: controller)
            try await sites.show("videos.localhost", "/watch/1", in: page)

            sites.answer = false
            list.choose("Shows")
            try await eventually("the load has failed") { page.title == "Can’t load page" }
            #expect(try controller.controlBar.serviceButton.title == "Videos")
            #expect(list.titlesWithATick() == ["Videos"])
        }
    }

    // MARK: A page that fails to load

    /// The arrow, ⌘[ and the swipe all go by the page history, so it has to have the failed load in it,
    /// after the page that was showing, even where that is the only one.
    @Test(arguments: Replacement.allCases, [["/watch/1"], ["/watch/1", "/watch/2"]])
    func backFromAPageThatFailedToLoadReturnsToThePageThatWasShowing(
        replacedBy replacement: Replacement, history: [String]
    ) async throws {
        try await withPlayer(startingOn: ("videos.localhost", history[0])) { controller, sites in
            let page = controller.webView
            let showing = try sites.address("videos.localhost", try #require(history.last))
            for path in history {
                let address = try sites.address("videos.localhost", path)
                if path != history[0] { page.load(URLRequest(url: address)) }
                try await eventually("\(address) shows") { try await page.shows(address) }
            }

            sites.answer = false
            try replacement.replaceThePage(of: controller, with: sites)
            try await eventually("the load has failed") { page.title == "Can’t load page" }
            #expect(controller.serviceOnShow.name == "Videos")
            #expect(page.backForwardList.backItem?.url == showing)

            try controller.controlBar.backButton.performClick(nil)
            try await eventually("the page that was showing is back") { try await page.shows(showing) }
            #expect(controller.serviceOnShow.name == "Videos")
        }
    }

    /// WebKit may have kept the page that says so, or ask for the address again.
    @Test func backAndForwardCanGoOnTurningBetweenAPageAndOneThatFailedToLoad() async throws {
        try await withPlayer(startingOn: ("videos.localhost", "/watch/1")) { controller, sites in
            let page = controller.webView
            let showing = try sites.address("videos.localhost", "/watch/1")
            try await eventually("the video shows") { try await page.shows(showing) }
            sites.answer = false
            MenuBarItem.menu(for: controller).choose("Shows")
            try await eventually("the load has failed") { page.title == "Can’t load page" }

            for _ in 1...3 {
                page.goBack()
                try await eventually("the video shows again") { try await page.shows(showing) }
                #expect(controller.serviceOnShow.name == "Videos")

                page.goForward()
                try await eventually("the load has failed again") { page.title == "Can’t load page" }
                #expect(controller.serviceOnShow.name == "Videos")
            }
        }
    }

    /// WebKit keeps the last few pages as they were left, and asks a site for any other again.
    @Test func goingBackToAPageThatNoLongerLoadsLosesNothingOfTheHistory() async throws {
        try await withPlayer(startingOn: ("shows.localhost", "/watch/0")) { controller, sites in
            let page = controller.webView
            let first = try sites.address("shows.localhost", "/watch/0")
            try await eventually("the first video shows") { try await page.shows(first) }
            let later = (1...8).map { "/watch/\($0)" }
            for path in later { try await sites.show("videos.localhost", path, in: page) }

            sites.answer = false
            page.go(to: try #require(page.backForwardList.backList.first))
            try await eventually("the load has failed") { page.title == "Can’t load page" }
            #expect(page.backForwardList.currentItem?.url == first)
            #expect(page.backForwardList.forwardList.map { $0.url.path() } == later)
            #expect(controller.serviceOnShow.name == "Videos")
        }
    }

    /// What fails is then the address the page has moved to, and not the one in the history.
    @Test(arguments: ["Back", "Reload"])
    func aPageThatHasMovedToOneThatDoesNotLoadLosesNothingOfTheHistoryEither(by way: String) async throws {
        try await withPlayer(startingOn: ("shows.localhost", "/watch/0")) { controller, sites in
            let page = controller.webView
            let first = try sites.address("shows.localhost", "/watch/0")
            try await eventually("the first video shows") { try await page.shows(first) }
            let later = (1...8).map { "/watch/\($0)" }
            for path in later { try await sites.show("videos.localhost", path, in: page) }
            let start = try #require(page.backForwardList.backList.first)

            let gone = try await LocalSites()
            defer { gone.close() }
            gone.answer = false
            if way == "Reload" {
                page.go(to: start)
                try await eventually("the first video shows again") { try await page.shows(first) }
            }
            sites.movedTo = try gone.address("accounts.localhost", "/shows/signin")
            if way == "Reload" { page.reload() } else { page.go(to: start) }
            try await eventually("the load has failed") { page.title == "Can’t load page" }
            #expect(page.backForwardList.backList.isEmpty)
            #expect(page.backForwardList.forwardList.map { $0.url.path() } == later)

            let requests = gone.requestedPaths.count
            _ = try await page.evaluateJavaScript("document.links[0].click(); true")
            try await eventually("the load has failed again") {
                gone.requestedPaths.count > requests && !page.isLoading && page.title == "Can’t load page"
            }
            #expect(page.backForwardList.backList.isEmpty)
            #expect(page.backForwardList.forwardList.map { $0.url.path() } == later)

            gone.answer = true
            _ = try await page.evaluateJavaScript("document.links[0].click(); true")
            let signIn = try gone.address("accounts.localhost", "/shows/signin")
            try await eventually("trying again shows the page it moved to") {
                try await page.shows(signIn) && page.title != "Can’t load page"
            }
            #expect(page.backForwardList.backList.isEmpty)
            #expect(page.backForwardList.forwardList.map { $0.url.path() } == later)
        }
    }

    @Test func tryingAgainAfterForwardFailedPutsThePageInItsPlace() async throws {
        try await withPlayer(startingOn: ("videos.localhost", "/watch/0")) { controller, sites in
            let page = controller.webView
            let first = try sites.address("videos.localhost", "/watch/0")
            try await eventually("the first video shows") { try await page.shows(first) }
            let later = (1...8).map { "/watch/\($0)" }
            for path in later { try await sites.show("shows.localhost", path, in: page) }
            // One page at a time, WebKit lets go of the last as it keeps the ones left after it.
            let last = try #require(page.backForwardList.currentItem)
            for earlier in page.backForwardList.backList.reversed() {
                page.goBack()
                try await eventually("\(earlier.url) shows again") { try await page.shows(earlier.url) }
            }

            sites.answer = false
            page.go(to: last)
            try await eventually("the load has failed") { page.title == "Can’t load page" }
            sites.answer = true
            _ = try await page.evaluateJavaScript("document.links[0].click(); true")
            try await eventually("the last video shows") {
                try await page.shows(last.url) && page.title != "Can’t load page"
            }
            #expect(page.backForwardList.backList.map { $0.url.path() } == ["/watch/0"] + later.dropLast())
            #expect(controller.serviceOnShow.name == "Shows")
        }
    }

    /// WebKit lets go of the pages after the one on show as another takes their place.
    @Test func aPageThatFailedToLoadIsForgottenOnceTheHistoryHasNoPlaceForIt() async throws {
        try await withPlayer(startingOn: ("videos.localhost", "/watch/1")) { controller, sites in
            let page = controller.webView
            let showing = try sites.address("videos.localhost", "/watch/1")
            try await eventually("the video shows") { try await page.shows(showing) }
            sites.answer = false
            for _ in 1...3 {
                MenuBarItem.menu(for: controller).choose("Shows")
                try await eventually("the load has failed") { page.title == "Can’t load page" }
                #expect(controller.failedPlaces.count == 1)
                page.goBack()
                try await eventually("the video shows again") { try await page.shows(showing) }
            }

            sites.answer = true
            try await sites.show("videos.localhost", "/watch/2", in: page)
            #expect(controller.failedPlaces.isEmpty)
        }
    }

    @Test(arguments: ["location.reload()", "document.links[0].click()"])
    func reloadAndTryAgainAskForTheAddressThatFailedInItsPlaceInTheHistory(asking: String) async throws {
        try await withPlayer(startingOn: ("videos.localhost", "/watch/1")) { controller, sites in
            let page = controller.webView
            var opened: [URL] = []
            controller.openInDefaultBrowser = { opened.append($0) }
            let showing = try sites.address("videos.localhost", "/watch/1")
            try await eventually("the video shows") { try await page.shows(showing) }
            sites.answer = false
            MenuBarItem.menu(for: controller).choose("Shows")
            try await eventually("the load has failed") { page.title == "Can’t load page" }

            let requests = sites.requestedPaths.count
            _ = try await page.evaluateJavaScript("\(asking); true")
            try await eventually("the load has failed again") {
                sites.requestedPaths.count > requests && !page.isLoading && page.title == "Can’t load page"
            }
            #expect(controller.serviceOnShow.name == "Videos")

            sites.answer = true
            _ = try await page.evaluateJavaScript("\(asking); true")
            let home = try sites.address("shows.localhost", "/home")
            try await eventually("the home page shows") { try await page.shows(home) && page.title != "Can’t load page" }
            #expect(controller.serviceOnShow.name == "Shows")
            #expect(page.backForwardList.backList.map(\.url) == [showing])
            #expect(opened == [])
        }
    }

    /// What takes the place of the page on show, with a page of Shows.
    enum Replacement: CaseIterable {
        case chosenService, arrivingVideo

        @MainActor func replaceThePage(of controller: PlayerWindowController, with sites: LocalSites) throws {
            switch self {
            case .chosenService: MenuBarItem.menu(for: controller).choose("Shows")
            case .arrivingVideo: controller.show(arrivingVideo: try sites.address("shows.localhost", "/watch/1"))
            }
        }
    }

    // MARK: The Mini player

    @Test func inTheMiniPlayerEachServicesPageIsFilledByItsOwnCSSAndNotTheOthers() async throws {
        try await withPlayer { controller, sites in
            let page = controller.webView
            controller.toggleMiniPlayer(nil)
            for service in ["videos", "shows", "videos"] {
                try await sites.show("\(service).localhost", "/watch/1", in: page)
                try await eventually("the player of \(service) alone fills the window") {
                    try await page.playersFillingTheWindow() == [service]
                }
            }

            // A page that Back brings back may be as it was left, with what was done to it.
            page.goBack()
            try await eventually("the player of shows alone fills the window") {
                try await page.playersFillingTheWindow() == ["shows"]
            }
        }
    }

    @Test func aServiceWithNoCSSShowsItsPageAsItIsAfterOneThatHasSome() async throws {
        var shows = Service.shows
        shows.miniPlayerStylesheet = nil
        try await withPlayer(of: [.videos, shows]) { controller, sites in
            let page = controller.webView
            controller.toggleMiniPlayer(nil)
            try await sites.show("videos.localhost", "/watch/1", in: page)
            try await eventually("the player of videos fills the window") {
                try await page.playersFillingTheWindow() == ["videos"]
            }

            try await sites.show("shows.localhost", "/watch/1", in: page)
            #expect(try await page.playersFillingTheWindow() == [])
            #expect(try await page.evaluateJavaScript("getComputedStyle(document.body).visibility") as? String == "visible")

            page.goBack()
            try await eventually("the player of videos fills the window again") {
                try await page.playersFillingTheWindow() == ["videos"]
            }
        }
    }

    @Test func aVideoThatArrivesForTheOtherServiceFillsTheWindow() async throws {
        try await withPlayer { controller, sites in
            for service in ["shows", "videos"] {
                controller.show(arrivingVideo: try sites.address("\(service).localhost", "/watch/1"))
                try await eventually("the player of \(service) alone fills the window") {
                    try await controller.webView.playersFillingTheWindow() == [service]
                }
                controller.toggleMiniPlayer(nil)
            }
        }
    }

    /// A Pipsqueak link that starts Pipsqueak may be to a video of any Service, and not only of the
    /// one the Player would have opened on.
    @Test func aVideoOfTheOtherServiceThatThePlayerStartsOnFillsTheWindow() async throws {
        try await withPlayer(startingOn: ("shows.localhost", "/watch/1")) { controller, sites in
            try await eventually("the player of shows alone fills the window") {
                try await controller.webView.playersFillingTheWindow() == ["shows"]
            }
            #expect(controller.serviceOnShow.name == "Shows")
        }
    }

    /// Opens the Player on `services`, with the home page of each on the first of its domains, runs
    /// `body`, and cleans up.
    private func withPlayer(
        of services: [Service] = [.videos, .shows], startingOn video: (host: String, path: String)? = nil,
        _ body: @MainActor (PlayerWindowController, LocalSites) async throws -> Void
    ) async throws {
        forgetSavedFrames()
        defer { forgetSavedFrames() }
        let sites = try await LocalSites()
        defer { sites.close() }
        let services = try sites.withHomePages(services)
        let arrivingVideo = try video.map { try sites.address($0.host, $0.path) }
        let controller = PlayerWindowController(services: services, arrivingVideo: arrivingVideo)
        defer { controller.close() }
        try await body(controller, sites)
    }
}

private extension NSMenu {
    /// The items that show a tick once the menu opens.
    func titlesWithATick() -> [String] {
        update()
        return items.filter { $0.state == .on }.map(\.title)
    }
}
