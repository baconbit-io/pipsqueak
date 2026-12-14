import Testing
@testable import Pipsqueak

struct VersionTests {
    @Test func versionIsReadFromThreeNumbersBetweenDots() {
        #expect(Version("0.2.0") == Version(0, 2, 0))
        #expect(Version("12.0.345") == Version(12, 0, 345))
    }

    @Test(arguments: [
        // What a copy run outside its bundle has for a version.
        "unknown",
        "",
        "0.2",
        "0.2.0.1",
        "0.2.x",
        "0..2",
        "0.2.0.",
        ".0.2.0",
        "0.2.0-beta.1",
        "v0.2.0",
        " 0.2.0",
        "0.2.0\n",
        // Numbers as `Int` reads them, which a version's are not.
        "+0.2.0",
        "0.2.-1",
        "0.02.0",
        "0.2.99999999999999999999",
    ])
    func whatIsNotThreeNumbersBetweenDotsIsNotAVersion(_ text: String) {
        #expect(Version(text) == nil)
    }

    @Test func tagOfAReleaseIsItsVersionAfterAV() {
        #expect(Version(tag: "v0.2.0") == Version(0, 2, 0))
    }

    @Test(arguments: ["0.2.0", "V0.2.0", "vv0.2.0", "v0.2", "v0.2.0-rc.1", "release-0.2.0", "v", ""])
    func tagOfAnotherFormIsNotAVersion(_ tag: String) {
        #expect(Version(tag: tag) == nil)
    }

    @Test(arguments: [
        ("0.2.1", "0.2.0"),
        ("0.3.0", "0.2.9"),
        ("1.0.0", "0.99.99"),
        // As numbers and not as text, in which 10 comes before 9.
        ("0.2.10", "0.2.9"),
        ("0.10.0", "0.9.0"),
        ("10.0.0", "9.0.0"),
    ])
    func versionsAreComparedNumberByNumber(_ newer: String, _ older: String) throws {
        let newer = try #require(Version(newer))
        let older = try #require(Version(older))
        #expect(newer > older)
        #expect(!(older > newer))
    }

    @Test func versionIsNotGreaterThanItself() {
        #expect(!(Version(0, 2, 0) > Version(0, 2, 0)))
    }

    /// As a sentence names it, and as the name of a release's zip has it.
    @Test func versionIsWrittenAsItIsRead() {
        #expect("\(Version(0, 2, 0))" == "0.2.0")
        #expect(Version("12.0.345").map { "\($0)" } == "12.0.345")
    }
}
