import Foundation
import Testing
@testable import Pipsqueak

struct PipsqueakLinkTests {
    @Test(arguments: [
        "https://www.youtube.com/watch?v=jNQXAC9IVRw",
        "https://youtube.com/watch?v=jNQXAC9IVRw",
        "https://m.youtube.com/watch?v=jNQXAC9IVRw",
        "http://www.youtube.com/watch?v=jNQXAC9IVRw",
        "https://www.youtube.com/watch?v=jNQXAC9IVRw&t=90s&list=PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI",
        "https://www.youtube.com/watch?list=PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI&index=2&v=jNQXAC9IVRw",
        "https://youtu.be/jNQXAC9IVRw",
        "https://youtu.be/jNQXAC9IVRw?t=90&si=Hk2kxkZgQ3xU0yEb",
        "https://www.youtube.com/live/jfKfPfyJRdk",
        "https://youtube.com/live/jfKfPfyJRdk?si=Hk2kxkZgQ3xU0yEb",
        "https://m.youtube.com/live/jfKfPfyJRdk",
        "https://WWW.YouTube.com/watch?v=jNQXAC9IVRw#comments",
    ])
    func aVideoComesOutAsTheAddressItWentInAs(_ address: String) throws {
        let link = try #require(URL(string: pipsqueakLink(to: address)))
        #expect(PipsqueakLink.video(for: link)?.absoluteString == address)
    }

    /// The Mini player fills the window only on the watch page.
    @Test(arguments: [
        ("https://www.youtube.com/shorts/Oa5mS9zDfFk", "https://www.youtube.com/watch?v=Oa5mS9zDfFk"),
        ("https://youtube.com/shorts/Oa5mS9zDfFk", "https://youtube.com/watch?v=Oa5mS9zDfFk"),
        ("https://m.youtube.com/shorts/Oa5mS9zDfFk", "https://m.youtube.com/watch?v=Oa5mS9zDfFk"),
        (
            "https://www.youtube.com/shorts/Oa5mS9zDfFk?t=12s&list=PL1&feature=share#top",
            "https://www.youtube.com/watch?v=Oa5mS9zDfFk&t=12s&list=PL1&feature=share#top"
        ),
    ])
    func aShortComesOutAsTheWatchPageForTheSameVideo(_ short: String, _ watchPage: String) throws {
        let link = try #require(URL(string: pipsqueakLink(to: short)))
        #expect(PipsqueakLink.video(for: link)?.absoluteString == watchPage)
    }

    @Test(arguments: [
        // YouTube's pages that are not videos.
        "https://www.youtube.com/",
        "https://www.youtube.com/@jawed",
        "https://www.youtube.com/channel/UC4QobU6STFB0P71PMvOGN5A",
        "https://www.youtube.com/results?search_query=swift",
        "https://www.youtube.com/playlist?list=PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI",
        "https://www.youtube.com/feed/subscriptions",
        "https://www.youtube.com/embed/jNQXAC9IVRw",
        "https://www.youtube.com/watch",
        "https://www.youtube.com/watch?v=",
        "https://www.youtube.com/watch?list=PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI",
        "https://www.youtube.com/shorts/",
        "https://www.youtube.com/shorts/Oa5mS9zDfFk/comments",
        "https://www.youtube.com/live/",
        "https://www.youtube.com/live/..",
        "https://youtu.be/",
        "https://youtu.be/..",
        "https://youtu.be/jNQXAC9IVRw/more",
        "https://www.youtube.com/redirect?q=https%3A%2F%2Fexample.com",
        // YouTube Music and YouTube's other hosts.
        "https://music.youtube.com/watch?v=jNQXAC9IVRw",
        "https://studio.youtube.com/video/jNQXAC9IVRw/edit",
        "https://accounts.youtube.com/accounts/SetSID",
        "https://www.youtu.be/jNQXAC9IVRw",
        // Google's sign-in, other sites and other schemes.
        "https://accounts.google.com/ServiceLogin?service=youtube",
        "https://example.com/watch?v=jNQXAC9IVRw",
        "https://notyoutube.com/watch?v=jNQXAC9IVRw",
        "https://youtube.com.example.net/watch?v=jNQXAC9IVRw",
        "https://www.youtube-nocookie.com/embed/jNQXAC9IVRw",
        "ftp://www.youtube.com/watch?v=jNQXAC9IVRw",
        "file:///watch?v=jNQXAC9IVRw",
        "javascript:alert(1)//www.youtube.com/watch?v=jNQXAC9IVRw",
        // Netflix, whose videos no link asks for yet.
        "https://www.netflix.com/watch/80057281",
        "https://www.netflix.com/title/80057281",
        // Somewhere else, under a YouTube address.
        "https://someone@www.youtube.com/watch?v=jNQXAC9IVRw",
        "https://www.youtube.com:8443/watch?v=jNQXAC9IVRw",
    ])
    func anAddressThatIsNotAYouTubeVideoIsIgnored(_ address: String) throws {
        let link = try #require(URL(string: pipsqueakLink(to: address)))
        #expect(PipsqueakLink.video(for: link) == nil)
    }

    @Test(arguments: [
        // Not a Pipsqueak link.
        "https://www.youtube.com/watch?v=jNQXAC9IVRw",
        "squeak://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw",
        // A Pipsqueak link that asks for something other than `open`.
        "pipsqueak://play?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw",
        "pipsqueak:open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw",
        "pipsqueak:///open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw",
        "pipsqueak://open/later?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw",
        // Missing, empty, or beside something else.
        "pipsqueak://open",
        "pipsqueak://open?url",
        "pipsqueak://open?url=",
        "pipsqueak://open?address=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw",
        "pipsqueak://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw&autoplay=0",
        "pipsqueak://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw&url=https%3A%2F%2Fexample.com",
        // A fragment, a user, a password or a port beside the address.
        "pipsqueak://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw#x",
        "pipsqueak://u@open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw",
        "pipsqueak://u:p@open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw",
        "pipsqueak://open:9?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw",
        // Percent-encoding mistakes.
        "pipsqueak://open?url=https://www.youtube.com/watch?v=jNQXAC9IVRw&t=90s",
        "pipsqueak://open?url=https%253A%252F%252Fwww.youtube.com%252Fwatch%253Fv%253DjNQXAC9IVRw",
        "pipsqueak://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw%ZZ",
        "pipsqueak://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw%E2%8",
        "pipsqueak://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3D%FF%FE",
        "pipsqueak://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw%20and%20more",
    ])
    func aLinkThatIsNotAPipsqueakLinkToOneAddressIsIgnored(_ link: String) {
        #expect(URL(string: link).flatMap(PipsqueakLink.video(for:)) == nil)
    }

    @Test(arguments: [
        "PipSqueak://OPEN?url=https%3A%2F%2Fyoutu.be%2FjNQXAC9IVRw%3Ft%3D90",
        "pipsqueak://open/?url=https%3A%2F%2Fyoutu.be%2FjNQXAC9IVRw%3Ft%3D90",
        // A query may hold these characters as they are; only `&`, `#` and `%` must be encoded.
        "pipsqueak://open?url=https://youtu.be/jNQXAC9IVRw?t=90",
    ])
    func aPipsqueakLinkWrittenAnotherWayShowsTheSameVideo(_ link: String) throws {
        let link = try #require(URL(string: link))
        #expect(PipsqueakLink.video(for: link)?.absoluteString == "https://youtu.be/jNQXAC9IVRw?t=90")
    }

    /// The Extension encodes the address as `encodeURIComponent` does.
    @Test func aLinkAsTheExtensionWritesItShowsItsVideo() throws {
        let link = try #require(URL(string:
            "pipsqueak://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw%26t%3D90s%26list%3DPL1"
        ))
        #expect(PipsqueakLink.video(for: link)?.absoluteString == "https://www.youtube.com/watch?v=jNQXAC9IVRw&t=90s&list=PL1")
    }
}

/// The Pipsqueak link to `address`, encoded as JavaScript's `encodeURIComponent` encodes it.
private func pipsqueakLink(to address: String) -> String {
    let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
    return "pipsqueak://open?url=" + address.addingPercentEncoding(withAllowedCharacters: unreserved)!
}
