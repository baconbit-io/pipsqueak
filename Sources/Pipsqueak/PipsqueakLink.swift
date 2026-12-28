import Foundation

/// A Pipsqueak link, `pipsqueak://open?url=<address>`, with the address of a Service's video
/// percent-encoded as its one parameter: how the Extension, a bookmarklet, Shortcuts or Terminal asks
/// the Player to show the video. What says how to play it, such as the start time or the playlist,
/// travels inside the address as the Service's own parameters, so it needs none in the link.
///
/// Other tools depend on the format, so what a link means, once Pipsqueak accepts it, never changes.
/// That is why a link with anything beside the address, another path or another parameter, a
/// fragment, a user, a password or a port, is ignored rather than read in part: it leaves them free
/// to mean something in a later version.
enum PipsqueakLink {
    /// The address the Player shows for `link`, or nil where Pipsqueak ignores the link. Only a video
    /// of one of the Services gets through, and the Service says which addresses are its videos.
    static func video(for link: URL) -> URL? {
        guard link.scheme?.lowercased() == "pipsqueak",
              link.normalizedHost == "open",
              link.user == nil, link.password == nil, link.port == nil, link.fragment == nil,
              ["", "/"].contains(link.path(percentEncoded: true)),
              let parameters = URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems,
              parameters.count == 1, parameters[0].name == "url",
              let value = parameters[0].value,
              // An address with characters no URL may hold is a mistake, not one to guess at.
              let address = URL(string: value, encodingInvalidCharacters: false)
        else { return nil }
        return Service.all.lazy.compactMap { $0.video(address) }.first
    }
}
