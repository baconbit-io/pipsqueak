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
        "https://www.netflix.com/watch/80057281",
        "https://netflix.com/watch/80057281",
        "http://www.netflix.com/watch/80057281",
        "http://netflix.com/watch/80057281",
        "https://WWW.Netflix.com/watch/80057281",
        "https://www.netflix.com/watch/80057281?t=600",
        // A Moment, as Netflix shares it, and what Netflix's own pages add to a link.
        "https://www.netflix.com/watch/80057281?trackId=255824129&t=133&tctx=0%2C0%2Cabc%3A1&clip=81986431",
        // On the page that plays a title, a `t=` that is no time is Netflix's to read, and stays.
        "https://www.netflix.com/watch/80057281?t=lin&t=#top",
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

    /// A page about a title has no place in the Mini player.
    @Test(arguments: [
        ("https://www.netflix.com/title/80057281", "https://www.netflix.com/watch/80057281"),
        ("https://netflix.com/title/80057281", "https://netflix.com/watch/80057281"),
        ("http://www.netflix.com/title/80057281", "http://www.netflix.com/watch/80057281"),
        ("http://netflix.com/title/80057281", "http://netflix.com/watch/80057281"),
        ("https://WWW.Netflix.com/title/80057281", "https://WWW.Netflix.com/watch/80057281"),
        ("https://www.netflix.com/title/80057281?s=i&trkid=258593161&vlang=en", "https://www.netflix.com/watch/80057281"),
        ("https://www.netflix.com/title/80057281#top", "https://www.netflix.com/watch/80057281"),
    ])
    func aTitlesOwnPageComesOutAsThePageThatPlaysTheTitle(_ page: String, _ watchPage: String) throws {
        let link = try #require(URL(string: pipsqueakLink(to: page)))
        #expect(PipsqueakLink.video(for: link)?.absoluteString == watchPage)
    }

    /// The start time is the one thing in the address of a title's page that says how to play it.
    @Test(arguments: [
        ("t=600", "?t=600"),
        ("t=0", "?t=0"),
        ("s=i&trkid=258593161&t=600&vlang=en&clip=81986431", "?t=600"),
        ("t=600#top", "?t=600"),
        // Of several, the first that is a time.
        ("t=600&t=700", "?t=600"),
        ("t=lin&t=600", "?t=600"),
        // Not a time in whole seconds. Netflix's own share links have been seen with `t=lin`.
        ("t=lin", ""),
        ("t=", ""),
        ("t", ""),
        ("t=90s", ""),
        ("t=1.5", ""),
        ("t=-600", ""),
        ("t=%D9%A6%D9%A0%D9%A0", ""),
        ("t=%36%30%30", ""),
        ("T=600", ""),
        ("start=600", ""),
    ])
    func ofATitlesOwnPageOnlyTheStartTimeIsKept(_ query: String, _ kept: String) throws {
        let link = try #require(URL(string: pipsqueakLink(to: "https://www.netflix.com/title/80057281?" + query)))
        #expect(PipsqueakLink.video(for: link)?.absoluteString == "https://www.netflix.com/watch/80057281" + kept)
    }

    /// Netflix puts the country of whoever shares a link in it, with the language where there are several.
    @Test(arguments: [
        ("https://www.netflix.com/us/title/80057281", "https://www.netflix.com/watch/80057281"),
        ("https://www.netflix.com/fr-en/title/80057281?s=i&t=600", "https://www.netflix.com/watch/80057281?t=600"),
        ("https://www.netflix.com/gb/watch/80057281", "https://www.netflix.com/watch/80057281"),
        ("https://www.netflix.com/fr-en/watch/80057281", "https://www.netflix.com/watch/80057281"),
        ("https://www.netflix.com/GB/watch/80057281", "https://www.netflix.com/watch/80057281"),
        ("https://www.netflix.com/Fr-EN/title/80057281", "https://www.netflix.com/watch/80057281"),
        ("http://NETFLIX.com/us/watch/80057281", "http://NETFLIX.com/watch/80057281"),
        (
            "https://www.netflix.com/us/watch/80057281?trackId=255824129&t=lin&tctx=0%2C0%2Cabc%3A1&t=#top",
            "https://www.netflix.com/watch/80057281?trackId=255824129&t=lin&tctx=0%2C0%2Cabc%3A1&t=#top"
        ),
    ])
    func anAddressWithACountryComesOutAsTheSameOneWithout(_ address: String, _ withoutCountry: String) throws {
        let link = try #require(URL(string: pipsqueakLink(to: address)))
        #expect(PipsqueakLink.video(for: link)?.absoluteString == withoutCountry)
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
        // Somewhere else, under a YouTube address.
        "https://someone@www.youtube.com/watch?v=jNQXAC9IVRw",
        "https://www.youtube.com:8443/watch?v=jNQXAC9IVRw",
        // Netflix's pages that are not titles.
        "https://www.netflix.com",
        "https://www.netflix.com/",
        "https://www.netflix.com/browse",
        "https://www.netflix.com/browse?jbv=80057281",
        "https://www.netflix.com/us/browse?jbv=80057281",
        "https://www.netflix.com/search?q=80057281",
        "https://www.netflix.com/browse/genre/83",
        "https://www.netflix.com/80057281",
        // No ID, or one that is not digits as they are.
        "https://www.netflix.com/watch",
        "https://www.netflix.com/watch/",
        "https://www.netflix.com/title/",
        "https://www.netflix.com/us/watch",
        "https://www.netflix.com/us/title/",
        "https://www.netflix.com/watch?v=80057281",
        "https://www.netflix.com/watch/80057281a",
        "https://www.netflix.com/title/stranger-things",
        "https://www.netflix.com/watch/-80057281",
        "https://www.netflix.com/watch/..",
        "https://www.netflix.com/title/..",
        "https://www.netflix.com/us/watch/..",
        "https://www.netflix.com/watch/%2E%2E",
        "https://www.netflix.com/watch/%38%30057281",
        "https://www.netflix.com/title/80057281%2F..%2Fbrowse",
        "https://www.netflix.com/watch%2F80057281",
        "https://www.netflix.com/watch/%D9%A8%D9%A0%D9%A0",
        "https://www.netflix.com/title/%EF%BC%98%EF%BC%90",
        // More in the path than Netflix puts there, or in another case.
        "https://www.netflix.com/watch/80057281/",
        "https://www.netflix.com/title/80057281/",
        "https://www.netflix.com/us/title/80057281/",
        "https://www.netflix.com//watch/80057281",
        "https://www.netflix.com/watch//80057281",
        "https://www.netflix.com/watch/80057281/episodes",
        "https://www.netflix.com/title/80057281/trailers",
        "https://www.netflix.com/browse/watch/80057281",
        "https://www.netflix.com/Watch/80057281",
        "https://www.netflix.com/TITLE/80057281",
        // Not a country, or more than one.
        "https://www.netflix.com/us/en/watch/80057281",
        "https://www.netflix.com/u/watch/80057281",
        "https://www.netflix.com/usa/watch/80057281",
        "https://www.netflix.com/12/watch/80057281",
        "https://www.netflix.com/fr-/title/80057281",
        "https://www.netflix.com/-en/title/80057281",
        "https://www.netflix.com/fr_en/title/80057281",
        "https://www.netflix.com/fr-eng/title/80057281",
        "https://www.netflix.com/fr-en-us/title/80057281",
        "https://www.netflix.com/%75s/title/80057281",
        "https://www.netflix.com/%C3%A9%C3%A9/title/80057281",
        // Netflix's other hosts, other sites and other schemes.
        "https://m.netflix.com/watch/80057281",
        "https://help.netflix.com/watch/80057281",
        "https://www.www.netflix.com/watch/80057281",
        // Netflix's hosts, but not as Netflix writes them.
        "https://www%2Enetflix.com/watch/80057281",
        "https://%77ww.netflix.com/title/80057281",
        "https://netflix%2Ecom/watch/80057281",
        "https://%4Eetflix.com/us/title/80057281",
        "https://notnetflix.com/watch/80057281",
        "https://www.netflix.com.example.net/watch/80057281",
        "https://netflix.com.example.net/title/80057281",
        "https://example.com/watch/80057281",
        "https://www.youtube.com/watch/80057281",
        "ftp://www.netflix.com/watch/80057281",
        "file:///watch/80057281",
        "javascript:alert(1)//www.netflix.com/watch/80057281",
        "//www.netflix.com/watch/80057281",
        // Somewhere else, under a Netflix address.
        "https://someone@www.netflix.com/watch/80057281",
        "https://someone:secret@www.netflix.com/title/80057281",
        "https://:secret@www.netflix.com/watch/80057281",
        "https://www.netflix.com@example.net/watch/80057281",
        "https://www.netflix.com:8443/watch/80057281",
        "https://www.netflix.com:443/title/80057281",
    ])
    func anAddressThatIsNotAVideoOfAServiceIsIgnored(_ address: String) throws {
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
