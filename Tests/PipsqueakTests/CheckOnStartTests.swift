import AppKit
import Testing
@testable import Pipsqueak

/// A day, in seconds: how long a check on start that got an answer keeps the next one away.
private let day: TimeInterval = 24 * 60 * 60

/// The check Pipsqueak makes by itself as it opens, with GitHub's answer canned, defaults of the
/// test's own and a clock that stands still: nothing here reaches the network, shows a window or
/// touches the app's defaults.
@MainActor
struct CheckOnStartTests {
    /// When Pipsqueak opens.
    private let opening = Date(timeIntervalSinceReferenceDate: 800_000_000)

    // MARK: When it runs

    /// A copy that has just been installed has stored neither the setting nor a date.
    @Test func releaseBuildThatHasNeverCheckedAsksGitHubWhenItOpens() async throws {
        try await withDefaultsOfItsOwn { defaults in
            let asked = Asked()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: opening
            ) { address in
                await asked.note(address)
                return try CannedAnswer.release("0.2.0").give()
            })

            await updater.checkOnStart()

            #expect(await asked.addresses.map(\.absoluteString) == [
                "https://api.github.com/repos/baconbit-io/pipsqueak/releases/latest",
            ])
        }
    }

    /// The setting is on until it is switched off, and a day is 24 hours, to the second.
    @Test(arguments: [nil, true] as [Bool?], [day, day + 1, 30 * day])
    func checkOnStartRunsWithTheSettingAbsentOrOnForAReleaseBuildWhoseLastCheckIsADayOldOrMore(
        setting: Bool?, secondsSince: TimeInterval
    ) async throws {
        try await withDefaultsOfItsOwn { defaults in
            defaults.set(setting, forKey: "CheckForUpdatesOnLaunch")
            defaults.set(opening.addingTimeInterval(-secondsSince), forKey: "LastUpdateCheck")
            let asked = Asked()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: opening
            ) { address in
                await asked.note(address)
                return try CannedAnswer.release("0.2.0").give()
            })

            await updater.checkOnStart()

            #expect(await asked.addresses.count == 1)
        }
    }

    /// The checkbox in Settings: switched off, Pipsqueak makes no request that nobody asked for.
    @Test func checkOnStartDoesNotRunWithTheSettingOff() async throws {
        try await withDefaultsOfItsOwn { defaults in
            defaults.set(false, forKey: "CheckForUpdatesOnLaunch")
            let asked = Asked()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: opening
            ) { address in
                await asked.note(address)
                return try CannedAnswer.release("0.3.0").give()
            })

            await updater.checkOnStart()

            #expect(await asked.addresses.isEmpty)
        }
    }

    /// A build of your own is the work its builder is testing, which a release is not to
    /// interrupt. It checks when it is asked to, by hand.
    @Test func checkOnStartDoesNotRunForABuildOfYourOwn() async throws {
        try await withDefaultsOfItsOwn { defaults in
            let asked = Asked()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: false, defaults: defaults, now: opening
            ) { address in
                await asked.note(address)
                return try CannedAnswer.release("0.3.0").give()
            })

            await updater.checkOnStart()

            #expect(await asked.addresses.isEmpty)
        }
    }

    /// Once a day at most, however often Pipsqueak is opened.
    @Test(arguments: [0, 60, day - 1])
    func checkOnStartDoesNotRunWithinADayOfTheLastAnsweredCheck(secondsSince: TimeInterval) async throws {
        try await withDefaultsOfItsOwn { defaults in
            defaults.set(opening.addingTimeInterval(-secondsSince), forKey: "LastUpdateCheck")
            let asked = Asked()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: opening
            ) { address in
                await asked.note(address)
                return try CannedAnswer.release("0.3.0").give()
            })

            await updater.checkOnStart()

            #expect(await asked.addresses.isEmpty)
        }
    }

    /// A check dated after now was made while the Mac's clock was ahead, by a minute or by years.
    /// It is not a day old, and taken at its word it would keep Pipsqueak from checking until the
    /// clock caught up with it: it counts as no check at all.
    @Test(arguments: [60, day, 3 * 365 * day])
    func lastCheckDatedAfterNowDoesNotKeepPipsqueakFromChecking(secondsAhead: TimeInterval) async throws {
        try await withDefaultsOfItsOwn { defaults in
            defaults.set(opening.addingTimeInterval(secondsAhead), forKey: "LastUpdateCheck")
            let asked = Asked()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: opening
            ) { address in
                await asked.note(address)
                return try CannedAnswer.release("0.2.0").give()
            })

            await updater.checkOnStart()

            #expect(await asked.addresses.count == 1)
            #expect(defaults.object(forKey: "LastUpdateCheck") as? Date == opening)
        }
    }

    // MARK: The date it keeps

    /// An answer is that there is a release newer than this copy, or that there is none.
    @Test(arguments: [CannedAnswer.release("0.3.0"), .release("0.2.0")])
    func checkOnStartThatGetsAnAnswerStoresWhenItAsked(_ gitHub: CannedAnswer) async throws {
        try await withDefaultsOfItsOwn { defaults in
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: opening
            ) { _ in
                try gitHub.give()
            })

            await updater.checkOnStart()

            #expect(defaults.object(forKey: "LastUpdateCheck") as? Date == opening)
        }
    }

    /// A check that could not tell is not an answer: the date stays where it was, or nowhere.
    @Test(
        arguments: [CannedAnswer.noConnection, .noAnswer, .notFound, .notARelease],
        [nil, -3 * day] as [TimeInterval?])
    func checkOnStartThatFailsDoesNotMoveTheDate(_ gitHub: CannedAnswer, lastCheck: TimeInterval?) async throws {
        try await withDefaultsOfItsOwn { defaults in
            let stored = lastCheck.map { opening.addingTimeInterval($0) }
            defaults.set(stored, forKey: "LastUpdateCheck")
            let asked = Asked()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: opening
            ) { address in
                await asked.note(address)
                return try gitHub.give()
            })

            await updater.checkOnStart()

            // It did ask: a check that never ran would move nothing either.
            try #require(await asked.addresses.count == 1)
            #expect(defaults.object(forKey: "LastUpdateCheck") as? Date == stored)
        }
    }

    /// So the next opening tries again, a minute later as well as a day later. Each opening here
    /// is an updater of its own, as it is in the app, with the defaults the one before it left.
    @Test func openingAgainAfterACheckThatFailedTriesAgain() async throws {
        try await withDefaultsOfItsOwn { defaults in
            let asked = Asked()
            for minute in 0..<3 {
                let updater = Updater(surroundings: .test(
                    running: "0.2.0", isRelease: true, defaults: defaults,
                    now: opening.addingTimeInterval(TimeInterval(minute * 60))
                ) { address in
                    await asked.note(address)
                    return try CannedAnswer.noConnection.give()
                })
                await updater.checkOnStart()
            }

            #expect(await asked.addresses.count == 3)
        }
    }

    // MARK: What it shows

    /// Opening Pipsqueak is as quiet as it was before it checked: with nothing new there is
    /// nothing to say, and being offline never costs a dialog.
    @Test(arguments: [
        CannedAnswer.release("0.2.0"), .release("0.1.0"), .noConnection, .noAnswer, .notFound, .notARelease,
    ])
    func checkOnStartShowsNothingWhenThereIsNothingNewAndNothingWhenItFails(_ gitHub: CannedAnswer) async throws {
        try await withDefaultsOfItsOwn { defaults in
            let shown = Shown()
            let asked = Asked()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: opening, shown: shown
            ) { address in
                await asked.note(address)
                return try gitHub.give()
            })

            await updater.checkOnStart()

            // It did ask: a check that never ran would show nothing either.
            try #require(await asked.addresses.count == 1)
            #expect(shown.windows.isEmpty)
            #expect(!updater.window.isVisible)
        }
    }

    /// Nobody asked, so there is no window to say that it is checking. The update window comes
    /// forward once there is an update to tell of, and it is the one Check for Updates… opens.
    @Test func checkOnStartThatFindsAnUpdateShowsItInTheUpdateWindowAndNothingBeforeThat() async throws {
        try await withDefaultsOfItsOwn { defaults in
            let shown = Shown()
            let gitHub = Held()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: opening, shown: shown
            ) { _ in
                await gitHub.hold()
                return try CannedAnswer.release("0.3.0").give()
            })

            let check = Task { await updater.checkOnStart() }
            try await gitHub.isHeld()
            #expect(shown.windows.isEmpty)

            await gitHub.release()
            await check.value

            let view = try updater.window.updateView()
            #expect(shown.windows == [updater.window])
            #expect(shown.said.map { $0.prefix(2) } == [["Pipsqueak 0.3.0 is available", "You have version 0.2.0."]])
            #expect(view.offered == ["Open Release Page", "Later"])
        }
    }

    /// Later means later: whoever chose it is left alone until the next day's check, however
    /// often Pipsqueak is opened in between. Nothing is stored for it but the date of the check.
    @Test func openingAgainWithinADayOfAnUpdatePutOffAsksNothingAndTheNextDayAsksAgain() async throws {
        try await withDefaultsOfItsOwn { defaults in
            let asked = Asked()
            let shown = Shown()
            /// Pipsqueak opening, this long after it first did: an updater of its own each time.
            @MainActor func open(after seconds: TimeInterval) async -> Updater {
                let updater = Updater(surroundings: .test(
                    running: "0.2.0", isRelease: true, defaults: defaults,
                    now: opening.addingTimeInterval(seconds), shown: shown
                ) { address in
                    await asked.note(address)
                    return try CannedAnswer.release("0.3.0").give()
                })
                await updater.checkOnStart()
                return updater
            }

            let first = await open(after: 0)
            let view = try first.window.updateView()
            try #require(view.buttons.first { $0.title == "Later" }).performClick(nil)
            try #require(shown.windows == [first.window])

            _ = await open(after: 60)
            _ = await open(after: day - 1)
            #expect(await asked.addresses.count == 1)
            #expect(shown.windows == [first.window])

            let nextDay = await open(after: day)
            #expect(await asked.addresses.count == 2)
            #expect(shown.windows == [first.window, nextDay.window])
        }
    }

    // MARK: With Check for Updates…

    /// Check for Updates… always answers, and one check runs at a time. Chosen while the check
    /// on start is still waiting for GitHub, it is answered by that check, in the window,
    /// whatever the check finds: GitHub is asked once.
    @Test(arguments: zip(
        [CannedAnswer.release("0.2.0"), .noAnswer, .release("0.3.0")],
        [
            ["Pipsqueak is up to date", "You have version 0.2.0, and no newer version is available."],
            ["Pipsqueak could not check for updates", "GitHub did not answer."],
            ["Pipsqueak 0.3.0 is available", "You have version 0.2.0."],
        ]))
    func checkForUpdatesChosenDuringTheCheckOnStartIsAnsweredByItInTheWindow(
        _ answer: CannedAnswer, says: [String]
    ) async throws {
        try await withDefaultsOfItsOwn { defaults in
            let shown = Shown()
            let asked = Asked()
            let gitHub = Held()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: opening, shown: shown
            ) { address in
                await asked.note(address)
                await gitHub.hold()
                return try answer.give()
            })
            let onStart = Task { await updater.checkOnStart() }
            try await gitHub.isHeld()

            await updater.checkForUpdates()

            let view = try updater.window.updateView()
            #expect(shown.said == [["Checking for updates…"]])
            #expect(!view.progress.isHidden)

            await gitHub.release()
            await onStart.value

            #expect(Array(view.said.prefix(2)) == says)
            #expect(await asked.addresses.count == 1)
            // Forward when it was asked for, and not again for the answer.
            #expect(shown.windows == [updater.window])
        }
    }

    /// It is the check on start all the same, and where it gets an answer it is the day's.
    @Test func checkOnStartThatCheckForUpdatesWasAnsweredByStoresItsDate() async throws {
        try await withDefaultsOfItsOwn { defaults in
            let gitHub = Held()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: opening
            ) { _ in
                await gitHub.hold()
                return try CannedAnswer.release("0.2.0").give()
            })
            let onStart = Task { await updater.checkOnStart() }
            try await gitHub.isHeld()

            await updater.checkForUpdates()
            await gitHub.release()
            await onStart.value

            #expect(defaults.object(forKey: "LastUpdateCheck") as? Date == opening)
        }
    }

    /// The other way round, should the command ever be chosen first: the check by hand is the
    /// one check, and it stays a check by hand, which stores no date.
    @Test func checkOnStartWhileACheckByHandIsUnderWayAsksNothingMoreAndStoresNoDate() async throws {
        try await withDefaultsOfItsOwn { defaults in
            let asked = Asked()
            let gitHub = Held()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: opening
            ) { address in
                await asked.note(address)
                await gitHub.hold()
                return try CannedAnswer.release("0.3.0").give()
            })
            let byHand = Task { await updater.checkForUpdates() }
            try await gitHub.isHeld()

            await updater.checkOnStart()
            await gitHub.release()
            await byHand.value

            let view = try updater.window.updateView()
            #expect(await asked.addresses.count == 1)
            #expect(view.said.prefix(2) == ["Pipsqueak 0.3.0 is available", "You have version 0.2.0."])
            #expect(defaults.object(forKey: "LastUpdateCheck") == nil)
        }
    }
}

/// What GitHub has for whoever asks, or what keeps an answer from coming, under the name a test's
/// report gives it.
struct CannedAnswer: Sendable, CustomTestStringConvertible {
    let testDescription: String
    let give: @Sendable () throws -> (status: Int, body: Data)

    /// The latest release is this one, as the pipeline publishes it.
    static func release(_ version: String) -> CannedAnswer {
        CannedAnswer(testDescription: "Release \(version)") { (200, Data(gitHubAnswer(release: version).utf8)) }
    }

    static let noConnection = CannedAnswer(testDescription: "No connection") {
        throw URLError(.notConnectedToInternet)
    }
    static let noAnswer = CannedAnswer(testDescription: "No answer in time") {
        throw URLError(.timedOut)
    }
    /// What GitHub answers while the repository is private.
    static let notFound = CannedAnswer(testDescription: "404") {
        (404, Data(#"{"message": "Not Found", "status": "404"}"#.utf8))
    }
    static let notARelease = CannedAnswer(testDescription: "An answer that is not a release") {
        (200, Data("{}".utf8))
    }
}
