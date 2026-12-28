import Foundation
import Testing
@testable import Pipsqueak

struct LinkPolicyTests {
    @Test(arguments: [
        "https://www.youtube.com/watch?v=jNQXAC9IVRw",
        "https://youtube.com/",
        "https://m.youtube.com/results?search_query=swift",
        "https://youtu.be/jNQXAC9IVRw",
        "https://accounts.youtube.com/accounts/SetSID",
        "https://accounts.google.com/ServiceLogin?service=youtube",
    ])
    func youTubeAndItsSignInStayInThePlayer(_ link: String) throws {
        let url = try #require(URL(string: link))
        #expect(LinkPolicy.destination(for: url, on: .youTube) == .player)
    }

    @Test(arguments: [
        "https://example.com/",
        "https://www.youtube.com/redirect?q=https%3A%2F%2Fexample.com",
        "https://notyoutube.com/watch?v=jNQXAC9IVRw",
        "https://youtube.com.example.net/",
        "https://support.google.com/youtube",
        "https://www.netflix.com/",
        "https://netflix.com/title/80057281",
        "mailto:someone@example.com",
    ])
    func everythingElseOpensInTheDefaultBrowser(_ link: String) throws {
        let url = try #require(URL(string: link))
        #expect(LinkPolicy.destination(for: url, on: .youTube) == .defaultBrowser)
    }

    @Test(arguments: [
        "https://www.netflix.com/",
        "https://netflix.com/title/80057281",
        "https://www.netflix.com/watch/80057281?trackId=14170286",
        "https://www.netflix.com/login",
        "https://help.netflix.com/en/node/412",
    ])
    func netflixStaysInThePlayerWhileItIsOnShow(_ link: String) throws {
        let url = try #require(URL(string: link))
        #expect(LinkPolicy.destination(for: url, on: .netflix) == .player)
    }

    @Test(arguments: [
        "https://www.youtube.com/watch?v=jNQXAC9IVRw",
        "https://youtu.be/jNQXAC9IVRw",
        "https://accounts.google.com/ServiceLogin?service=youtube",
        "https://notnetflix.com/watch/80057281",
        "https://netflix.com.example.net/",
        "https://example.com/netflix.com",
        "mailto:someone@example.com",
    ])
    func everythingElseOpensInTheDefaultBrowserWhileNetflixIsOnShow(_ link: String) throws {
        let url = try #require(URL(string: link))
        #expect(LinkPolicy.destination(for: url, on: .netflix) == .defaultBrowser)
    }

    /// A Service may sign in on a site that has other uses, so its sign-in pages go by path too.
    @Test(arguments: [
        "https://video.invalid/watch/1",
        "https://www.video.invalid/",
        "http://video.invalid/",
        "https://shop.invalid/ap/signin?step=2",
        "https://shop.invalid/ap",
    ])
    func aServicesOwnPagesAndItsSignInPagesStayInThePlayer(_ link: String) throws {
        let url = try #require(URL(string: link))
        #expect(LinkPolicy.destination(for: url, on: .madeUp) == .player)
    }

    @Test(arguments: [
        "https://shop.invalid/",
        "https://shop.invalid/apparel",
        "https://shop.invalid/basket/ap/signin",
        "https://other.shop.invalid/ap/signin",
        "https://shop.invalid.example.net/ap/signin",
        "https://video.invalid/away",
        "https://notvideo.invalid/",
        "https://www.youtube.com/watch?v=jNQXAC9IVRw",
        "https://accounts.google.com/ServiceLogin?service=youtube",
    ])
    func theRestOfItsSignInSiteAndOtherServicesOpenInTheDefaultBrowser(_ link: String) throws {
        let url = try #require(URL(string: link))
        #expect(LinkPolicy.destination(for: url, on: .madeUp) == .defaultBrowser)
    }

    /// macOS would open whichever app has claimed the scheme, with an address that the page made up.
    @Test(arguments: [
        "other-app://video.invalid/watch/1",
        "pipsqueak://open?url=https%3A%2F%2Fvideo.invalid%2Fwatch%2F1",
        "file:///Applications/Calculator.app",
        "ftp://video.invalid/watch/1",
        "tel:+15555550100",
        "javascript:void(0)",
        "//video.invalid/watch/1",
    ])
    func aLinkThatIsNeitherOfTheWebNorToAMailAddressGoesNowhere(_ link: String) throws {
        let url = try #require(URL(string: link))
        #expect(LinkPolicy.destination(for: url, on: .madeUp) == .nowhere)
    }
}
