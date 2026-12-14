import Foundation

/// A release of Pipsqueak, as GitHub's API describes one.
struct Release: Equatable, Sendable {
    let version: Version
    /// The release's page on GitHub, where its notes are, and its download for an update by hand.
    /// A web address, whatever the answer it was read from: it is for the browser to open.
    let page: URL
    /// What Pipsqueak can install by itself. None where the release lacks the zip, or the zip a
    /// digest: such a release is still announced, for its page.
    let asset: Asset?

    /// The zip of the app.
    struct Asset: Equatable, Sendable {
        /// Where it is downloaded from.
        let address: URL
        /// The SHA-256 GitHub lists for it: 64 hexadecimal digits, in lower case. It comes in the
        /// same answer as the address, so it shows a download to be the file GitHub lists for the
        /// release, and not who made the release.
        let sha256: String
    }
}

extension Release {
    /// Reads GitHub's answer for a release. None where it cannot be read as one: it has to give a
    /// tag that is a version, and a page at a web address.
    ///
    /// Every installed copy reads releases this way, so the form of the tag and the name of the
    /// zip, which is the one scripts/package.sh gives it, are no longer free to change.
    init?(gitHubAnswer body: Data) {
        guard let answer = try? JSONDecoder().decode(Answer.self, from: body),
              let version = Version(tag: answer.tag),
              // The page is handed to the browser as it comes. An address of another kind would
              // have macOS open a file, or an app, in its place.
              let scheme = answer.page.scheme?.lowercased(), ["http", "https"].contains(scheme)
        else { return nil }
        let zip = answer.assets?.first { $0.name == "Pipsqueak-\(version).zip" }
        var asset: Asset?
        if let address = zip?.address.flatMap(URL.init(string:)), let sha256 = Self.sha256(in: zip?.digest) {
            asset = Asset(address: address, sha256: sha256)
        }
        self.init(version: version, page: answer.page, asset: asset)
    }

    /// The SHA-256 in a digest as GitHub writes one: `sha256:`, then its 64 hexadecimal digits.
    private static func sha256(in digest: String?) -> String? {
        guard let digest, digest.hasPrefix("sha256:") else { return nil }
        let digits = digest.dropFirst("sha256:".count)
        guard digits.count == 64, digits.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
        return digits.lowercased()
    }

    /// The fields of GitHub's answer that Pipsqueak reads, by GitHub's names for them.
    private struct Answer: Decodable {
        let tag: String
        let page: URL
        let assets: [Asset]?

        enum CodingKeys: String, CodingKey {
            case tag = "tag_name"
            case page = "html_url"
            case assets
        }

        /// Nothing of an asset has to be there for the release to be read: what is missing only
        /// leaves it without something to install.
        struct Asset: Decodable {
            let name: String?
            let address: String?
            /// None for an asset uploaded before GitHub computed digests.
            let digest: String?

            enum CodingKeys: String, CodingKey {
                case name
                case address = "browser_download_url"
                case digest
            }
        }
    }
}
