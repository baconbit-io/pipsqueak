import Foundation
import Testing
import WebKit
@testable import Pipsqueak

/// The Service Pipsqueak opens on, which is the one it last showed, kept in defaults of each test's own.
@MainActor
struct LastServiceTests {
    // MARK: Every Service in the list

    @Test func withNothingStoredPipsqueakOpensOnYouTube() async throws {
        try await withDefaultsOfItsOwn { defaults in
            await expectPlayerToOpen(on: "YouTube", with: defaults)
        }
    }

    @Test(arguments: [("youtube", "YouTube"), ("netflix", "Netflix")])
    func pipsqueakOpensOnTheServiceThatIsStored(stored: String, name: String) async throws {
        try await withDefaultsOfItsOwn { defaults in
            defaults.set(stored, forKey: "LastService")
            await expectPlayerToOpen(on: name, with: defaults)
        }
    }

    /// Such as a Service that has since left the list, or the name of one as the user reads it.
    @Test(arguments: ["vimeo", "Netflix", ""])
    func anythingElseThatIsStoredMeansYouTube(stored: String) async throws {
        try await withDefaultsOfItsOwn { defaults in
            defaults.set(stored, forKey: "LastService")
            await expectPlayerToOpen(on: "YouTube", with: defaults)
        }
    }

    @Test(arguments: Service.all)
    func pipsqueakComesBackToTheServiceThatWasOnShow(_ service: Service) async throws {
        try await withDefaultsOfItsOwn { defaults in
            // The other Service is the last one, so that this one has to take its place.
            let other = try #require(Service.all.first { $0.name != service.name })
            defaults.set(other.storedName, forKey: "LastService")
            try await withPlayer(keepingIn: defaults) { controller in
                // The page is a string, under the address of the Service's home page.
                controller.webView.loadHTMLString("<!doctype html><p>Home</p>", baseURL: service.home)
                try await eventually("\(service.name) is on show") { controller.serviceOnShow.name == service.name }
            }
            await expectPlayerToOpen(on: service.name, with: defaults)
        }
    }

    private func expectPlayerToOpen(
        on name: String, with defaults: UserDefaults, sourceLocation: SourceLocation = #_sourceLocation
    ) async {
        await withPlayer(keepingIn: defaults) { controller in
            #expect(controller.serviceOnShow.name == name, sourceLocation: sourceLocation)
            #expect(controller.webView.url?.absoluteString == "about:blank#\(name)", sourceLocation: sourceLocation)
        }
    }

    // MARK: Two Services of the tests' own, whose pages load as a site's do

    @Test func whatIsStoredFollowsTheServiceOnShowWithBackAndAVideoThatArrivesToo() async throws {
        try await withSites { sites, services, defaults in
            try await withPlayer(of: services, keepingIn: defaults) { controller in
                let page = controller.webView
                try await eventually("the home page of Videos shows") { try await page.shows(services[0].home) }
                #expect(defaults.string(forKey: "LastService") == "videos")

                MenuBarItem.menu(for: controller).choose("Shows")
                try await eventually("the home page of Shows shows") { try await page.shows(services[1].home) }
                #expect(defaults.string(forKey: "LastService") == "shows")

                page.goBack()
                try await eventually("the home page of Videos shows again") { try await page.shows(services[0].home) }
                #expect(defaults.string(forKey: "LastService") == "videos")

                let video = try sites.address("shows.localhost", "/watch/1")
                controller.show(arrivingVideo: video)
                try await eventually("the video that arrived shows") { try await page.shows(video) }
                #expect(defaults.string(forKey: "LastService") == "shows")
            }
        }
    }

    @Test func whatIsStoredStaysAsItWasWhereTheServiceChosenFailsToLoad() async throws {
        try await withSites { sites, services, defaults in
            try await withPlayer(of: services, keepingIn: defaults) { controller in
                let page = controller.webView
                try await eventually("the home page of Videos shows") { try await page.shows(services[0].home) }
                sites.answer = false
                MenuBarItem.menu(for: controller).choose("Shows")
                try await eventually("the load has failed") { page.title == "Can’t load page" }
                #expect(defaults.string(forKey: "LastService") == "videos")

                page.goBack()
                try await eventually("the home page of Videos shows again") { try await page.shows(services[0].home) }
                page.goForward()
                try await eventually("the load has failed again") { page.title == "Can’t load page" }
                #expect(defaults.string(forKey: "LastService") == "videos")
            }
        }
    }

    /// A Pipsqueak link that starts Pipsqueak shows its video, whichever Service would have come back.
    @Test(arguments: ["videos", "shows", nil], ["videos", "shows"])
    func aPlayerStartedOnAnArrivingVideoShowsItWithNoHomePageBeforeIt(stored: String?, arriving: String) async throws {
        try await withSites { sites, services, defaults in
            defaults.set(stored, forKey: "LastService")
            let video = try sites.address("\(arriving).localhost", "/watch/1")
            try await withPlayer(of: services, startingOn: video, keepingIn: defaults) { controller in
                let page = controller.webView
                try await eventually("the video shows") { try await page.shows(video) }
                #expect(sites.requestedPaths == ["/watch/1"])
                #expect(!page.canGoBack)
                #expect(defaults.string(forKey: "LastService") == arriving)
            }
        }
    }

    /// Runs `body` with the sites of two Services, those Services, and defaults of the test's own.
    private func withSites(
        _ body: @MainActor (LocalSites, [Service], UserDefaults) async throws -> Void
    ) async throws {
        let sites = try await LocalSites()
        defer { sites.close() }
        let services = try sites.withHomePages([.videos, .shows])
        try await withDefaultsOfItsOwn { try await body(sites, services, $0) }
    }

    /// Opens a Player, with every Service in the list unless it is given others, runs `body`, and closes
    /// it.
    private func withPlayer(
        of services: [Service] = .withBlankHomePages, startingOn video: URL? = nil,
        keepingIn defaults: UserDefaults, _ body: @MainActor (PlayerWindowController) async throws -> Void
    ) async rethrows {
        forgetSavedFrames()
        defer { forgetSavedFrames() }
        let controller = PlayerWindowController(services: services, defaults: defaults, arrivingVideo: video)
        // The window would take the keyboard from whoever is at the Mac.
        controller.bringForward = { _ in }
        defer { controller.close() }
        try await body(controller)
    }
}

private extension [Service] {
    /// Every Service in the list, each with a blank page of its own for a home page, so that opening on
    /// one asks nothing of the network.
    static var withBlankHomePages: [Service] {
        Service.all.map { service in
            var service = service
            service.home = URL(string: "about:blank#\(service.name)")!
            return service
        }
    }
}
