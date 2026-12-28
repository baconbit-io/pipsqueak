import Foundation

/// Netflix. Its player fills its page by itself, so there is no CSS for the Mini player here, and there
/// is to be none: Netflix's terms of use forbid altering or obscuring its interface, so the Mini player
/// hides and restyles nothing on its pages. In full screen, which Netflix's own button asks for,
/// `FullScreenPage` shows the element it is given and nothing else, as a browser does.
extension Service {
    static let netflix = Service(
        name: "Netflix",
        storedName: "netflix",
        home: URL(string: "https://www.netflix.com/")!,
        domains: ["netflix.com"],
        video: netflixVideo
    )

    /// The page that plays a title, `/watch/`, or the title's own page, `/title/`, on netflix.com or its
    /// `www.` host, with or without a country before it. The country goes, and a title's own page comes
    /// out as the page that plays the title, since a page to read has no place in the Mini player. With
    /// neither to change, the address comes out as it went in.
    ///
    /// The Extension's `netflix-player.js` holds the page a Move is made from to the same country and ID,
    /// so change both together. Where only this takes more, a Move from such a page shows `none`. Where
    /// only the Extension takes another ID, a Move pauses the tab, and its link is ignored here.
    private static func netflixVideo(at address: URL) -> URL? {
        guard let scheme = address.scheme?.lowercased(), ["http", "https"].contains(scheme),
              // Netflix's addresses name no user, no password and no port.
              address.user == nil, address.password == nil, address.port == nil,
              // The host as it is written, in any case. `normalizedHost` would undo a percent-encoding
              // first, and let in a host that Netflix never writes.
              let host = address.host(percentEncoded: true)?.lowercased(),
              ["netflix.com", "www.netflix.com"].contains(host),
              var components = URLComponents(url: address, resolvingAgainstBaseURL: false)
        else { return nil }
        var segments = address.path(percentEncoded: true).split(separator: "/", omittingEmptySubsequences: false)
        let hasCountry = segments.count == 4 && isCountry(segments[1])
        if hasCountry { segments.remove(at: 1) }
        guard segments.count == 3, segments[0].isEmpty, isDigits(segments[2]) else { return nil }

        switch segments[1] {
        case "watch":
            guard hasCountry else { return address }
        case "title":
            // Only the start time says how to play the title: the rest describes the page, or whoever
            // shared it. A shared link has been seen with `t=lin`, which is no time.
            let start = components.percentEncodedQueryItems?.first { $0.name == "t" && $0.value.map(isDigits) == true }
            components.percentEncodedQueryItems = start.map { [$0] }
            components.fragment = nil
        default:
            return nil
        }
        components.percentEncodedPath = "/watch/\(segments[2])"
        return components.url
    }

    /// Whether `segment` is a country as Netflix writes it in an address: `us`, or `fr-en` where the
    /// language is named too.
    private static func isCountry(_ segment: some StringProtocol) -> Bool {
        let parts = segment.split(separator: "-", omittingEmptySubsequences: false)
        return parts.count <= 2 && parts.allSatisfy { part in
            part.count == 2 && part.allSatisfy { $0.isASCII && $0.isLetter }
        }
    }

    /// Whether `text` is made of ASCII digits, as Netflix's title IDs and start times are. An ID such as
    /// `..` would take the address to another page once the web view resolves its path.
    private static func isDigits(_ text: some StringProtocol) -> Bool {
        !text.isEmpty && text.allSatisfy { $0.isASCII && $0.isNumber }
    }
}
