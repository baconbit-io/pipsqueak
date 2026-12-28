import Foundation
import Testing
@testable import Pipsqueak

/// What holds for every Service in the list, whichever it is.
struct ServiceTests {
    @Test(arguments: Service.all)
    func itsHomePageItsDomainsAndItsSignInStayInThePlayer(_ service: Service) throws {
        #expect(LinkPolicy.destination(for: service.home, on: service) == .player)
        for domain in service.domains {
            for link in ["https://\(domain)/", "https://www.\(domain)/some/page"] {
                #expect(LinkPolicy.destination(for: try #require(URL(string: link)), on: service) == .player, "\(link)")
            }
        }
        for page in service.signInPages {
            let link = "https://\(page.host)\(page.path)"
            #expect(LinkPolicy.destination(for: try #require(URL(string: link)), on: service) == .player, "\(link)")
        }
    }

    @Test(arguments: Service.all)
    func addressesThatOnlyLookLikeItsOwnOpenInTheDefaultBrowser(_ service: Service) throws {
        let pages = service.signInPages.map { ($0.host, $0.path) } + service.domains.map { ($0, "/") }
        for (host, path) in pages {
            for link in ["https://not\(host)\(path)", "https://\(host).example.net\(path)", "https://example.net/\(host)\(path)"] {
                #expect(LinkPolicy.destination(for: try #require(URL(string: link)), on: service) == .defaultBrowser, "\(link)")
            }
        }
    }

    /// The Player goes by a page's address to tell which Service is on show.
    @Test(arguments: Service.all)
    func noOtherServiceTakesItsPagesForItsOwn(_ service: Service) throws {
        for address in try [service.home] + service.domains.map({ try #require(URL(string: "https://\($0)/")) }) {
            #expect(Service.all.filter { $0.owns(address) }.map(\.name) == [service.name], "\(address)")
        }
    }

    /// The Player tells Services apart by their names.
    @Test func noTwoServicesGoByTheSameName() {
        #expect(Set(Service.all.map(\.name)).count == Service.all.count)
    }

    /// Under a name they share, Pipsqueak would come back to the first of them, whichever was on show.
    @Test func noTwoServicesAreStoredUnderTheSameName() {
        #expect(Set(Service.all.map(\.storedName)).count == Service.all.count)
    }
}

extension Service: CustomTestStringConvertible {
    public var testDescription: String { name }
}

extension Service {
    /// A Service of the tests' own, with the parts YouTube does not use. No address that ends in
    /// `.invalid` ever leads anywhere, so nothing a test does with it can reach the network.
    static let madeUp = Service(
        name: "Made up",
        storedName: "made-up",
        home: .blankPage,
        domains: ["video.invalid"],
        pathsLeadingAway: ["/away"],
        signInPages: [SignInPage(host: "shop.invalid", path: "/ap")],
        // For the page in `MiniPlayerTests`, whose player has a colon in its class: the CSS a Service
        // needs can hold a backslash.
        miniPlayerStylesheet: #"""
            body { visibility: hidden !important; }
            .player\:main {
              visibility: visible !important;
              position: fixed !important;
              inset: 0 !important;
              width: 100vw !important;
              height: 100vh !important;
            }
            """#
    )

    /// This Service, opening on a blank page, for a test that goes to the page it needs by itself.
    var openingOnABlankPage: Service {
        var service = self
        service.home = .blankPage
        return service
    }
}
