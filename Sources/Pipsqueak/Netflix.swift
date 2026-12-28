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
        domains: ["netflix.com"]
    )
}
