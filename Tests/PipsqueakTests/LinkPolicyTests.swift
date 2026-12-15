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
        #expect(LinkPolicy.destination(for: url) == .player)
    }

    @Test(arguments: [
        "https://example.com/",
        "https://www.youtube.com/redirect?q=https%3A%2F%2Fexample.com",
        "https://notyoutube.com/watch?v=jNQXAC9IVRw",
        "https://youtube.com.example.net/",
        "https://support.google.com/youtube",
        "mailto:someone@example.com",
    ])
    func everythingElseOpensInTheDefaultBrowser(_ link: String) throws {
        let url = try #require(URL(string: link))
        #expect(LinkPolicy.destination(for: url) == .defaultBrowser)
    }
}
