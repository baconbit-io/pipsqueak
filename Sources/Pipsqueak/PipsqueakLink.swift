import Foundation

/// A Pipsqueak link, `pipsqueak://open?url=<YouTube address>`, with the address percent-encoded as
/// its one parameter: how the Extension, a bookmarklet, Shortcuts or Terminal asks the Player to
/// show a YouTube video. The start time and the playlist travel inside the address as YouTube's own
/// `t=` and `list=`, so Pipsqueak needs to read neither.
///
/// Other tools depend on the format, so what a link means, once Pipsqueak accepts it, never changes.
/// That is why a link with anything beside the address, another path or another parameter, a
/// fragment, a user, a password or a port, is ignored rather than read in part: it leaves them free
/// to mean something in a later version.
enum PipsqueakLink {
    /// The address the Player shows for `link`, or nil where Pipsqueak ignores the link. Only a
    /// YouTube video gets through: a watch page, a live page or a Short on youtube.com or its `www.`
    /// and `m.` hosts, or a youtu.be link. A Short comes out as the watch page for the same video,
    /// the one page where the Mini player fills the window; any other video comes out as it went in.
    static func video(for link: URL) -> URL? {
        guard link.scheme?.lowercased() == "pipsqueak",
              link.host(percentEncoded: false)?.lowercased() == "open",
              link.user == nil, link.password == nil, link.port == nil, link.fragment == nil,
              ["", "/"].contains(link.path(percentEncoded: true)),
              let parameters = URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems,
              parameters.count == 1, parameters[0].name == "url",
              let value = parameters[0].value,
              // An address with characters no URL may hold is a mistake, not one to guess at.
              let address = URL(string: value, encodingInvalidCharacters: false)
        else { return nil }
        return youTubeVideo(at: address)
    }

    private static func youTubeVideo(at address: URL) -> URL? {
        guard let scheme = address.scheme?.lowercased(), ["http", "https"].contains(scheme),
              // YouTube's addresses name no user and no port.
              address.user == nil, address.port == nil,
              let host = address.host(percentEncoded: false)?.lowercased(),
              var components = URLComponents(url: address, resolvingAgainstBaseURL: false)
        else { return nil }
        let path = address.path(percentEncoded: true)

        if host == "youtu.be" {
            return isVideoID(path.dropFirst()) ? address : nil
        }
        guard ["youtube.com", "www.youtube.com", "m.youtube.com"].contains(host) else { return nil }
        if path == "/watch" {
            let id = components.queryItems?.first { $0.name == "v" }?.value
            return id.map(isVideoID) == true ? address : nil
        }
        let segments = path.split(separator: "/", omittingEmptySubsequences: false)
        guard segments.count == 3, segments[0].isEmpty, isVideoID(segments[2]) else { return nil }
        switch segments[1] {
        case "live":
            return address
        case "shorts":
            components.path = "/watch"
            components.percentEncodedQueryItems = [URLQueryItem(name: "v", value: String(segments[2]))]
                + (components.percentEncodedQueryItems ?? [])
            return components.url
        default:
            return nil
        }
    }

    /// Held to the characters YouTube's video IDs are made of, so that an ID such as `..` cannot
    /// take the address to another page once the web view resolves its path.
    private static func isVideoID(_ id: some StringProtocol) -> Bool {
        !id.isEmpty && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
    }
}
