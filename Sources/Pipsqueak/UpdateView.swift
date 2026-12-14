import AppKit

/// What the update window shows: what the updater has to say, and under it what it offers to do
/// about it, a button each.
final class UpdateView: NSView {
    /// What the window can be given to show. `show(_:)` has a row for each: what the window says
    /// then, and what it offers.
    enum State {
        /// GitHub is being asked.
        case checking
        /// No release is newer than the copy that is running: it is the latest, or ahead of it,
        /// as a debug build pointed at a feed of its own can be.
        case upToDate
        /// There is a release newer than the copy that is running, which Pipsqueak can install
        /// where it is, unless something keeps it from it.
        case available(Release, cannotInstall: UpdateInstall.Obstacle?)
        /// The check could not tell.
        case checkFailed(UpdateCheck.Failure)
        /// The release is being downloaded, to be installed.
        case downloading(Release)
        /// The release is down, and is being checked and put in place.
        case installing(Release)
        /// The install of the release stopped, at the first step that failed.
        case installFailed(UpdateInstall.Failure, Release)
    }

    /// What a button of the window offers.
    enum Offer {
        /// The release, installed in place of the copy that is running, which then opens again.
        case installAndRelaunch(Release)
        /// The release's page in the browser, for what changed, before the release is installed.
        case releaseNotes(URL)
        /// The release's page in the browser, for its notes and its download.
        case openReleasePage(URL)
        /// Nothing now: the update is put off.
        case later
        /// Nothing: what the window said has been read.
        case ok

        var title: String {
            switch self {
            case .installAndRelaunch: "Install and Relaunch"
            case .releaseNotes: "Release Notes"
            case .openReleasePage: "Open Release Page"
            case .later: "Later"
            case .ok: "OK"
            }
        }
    }

    let headline = NSTextField(labelWithString: "")
    let detail = NSTextField(wrappingLabelWithString: "")
    /// What there is to add to that: why Pipsqueak cannot install an update where it is.
    let note = NSTextField(wrappingLabelWithString: "")
    /// Shown while something is under way.
    let progress = NSProgressIndicator()
    /// One for each thing offered, the one that Return presses first.
    private(set) var buttons: [NSButton] = []

    private let build: BuildInfo
    private let take: (Offer) -> Void
    private var offers: [Offer] = []
    private let buttonRow = NSStackView()

    /// How wide what the window says can be. The window is as wide in every state, 420 points
    /// with its icon and its margins, and only its height follows what it shows.
    private static let textWidth: CGFloat = 316

    /// `build` is the copy that is running, and `take` is told which offer was taken when a
    /// button is clicked.
    init(build: BuildInfo, take: @escaping (Offer) -> Void) {
        self.build = build
        self.take = take
        super.init(frame: .zero)

        let icon = NSImageView(image: NSApplication.shared.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        headline.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        for label in [detail, note] {
            label.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            // A label that wraps is only as tall as its lines once it knows how wide they can be,
            // and the window takes its size from the view before any of it is laid out.
            label.preferredMaxLayoutWidth = Self.textWidth
        }
        progress.style = .bar
        progress.isIndeterminate = true
        progress.controlSize = .small

        // From the top: the icon beside what is said, then the buttons, at the right.
        let text = NSStackView(views: [headline, detail, note, progress])
        text.orientation = .vertical
        text.alignment = .leading
        text.distribution = .fill
        text.spacing = 6
        let message = NSStackView(views: [icon, text])
        message.orientation = .horizontal
        message.alignment = .top
        message.distribution = .fill
        message.spacing = 16
        buttonRow.orientation = .horizontal
        buttonRow.spacing = 12
        let rows = NSStackView(views: [message, buttonRow])
        rows.orientation = .vertical
        rows.alignment = .trailing
        rows.distribution = .fill
        rows.spacing = 16
        rows.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rows)
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            rows.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -20),
            rows.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            rows.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            message.widthAnchor.constraint(equalTo: rows.widthAnchor),
            buttonRow.widthAnchor.constraint(equalTo: rows.widthAnchor),
            icon.widthAnchor.constraint(equalToConstant: 48),
            icon.heightAnchor.constraint(equalToConstant: 48),
            text.widthAnchor.constraint(equalToConstant: Self.textWidth),
            progress.widthAnchor.constraint(equalTo: text.widthAnchor),
        ])
        // Never without something to show, whenever the window is made.
        show(.checking)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UpdateView is created in code")
    }

    func show(_ state: State) {
        switch state {
        case .checking:
            say("Checking for updates…", underWay: true)
            offer([])
        case .upToDate:
            // Not "the latest version": the version that is running is not always a release.
            say("Pipsqueak is up to date", "You have version \(build.version), and no newer version is available.")
            offer([.ok])
        case .available(let release, cannotInstall: nil):
            say("Pipsqueak \(release.version) is available", "You have version \(build.version).")
            offer([.installAndRelaunch(release), .later, .releaseNotes(release.page)])
        case .available(let release, cannotInstall: let obstacle?):
            say(
                "Pipsqueak \(release.version) is available", "You have version \(build.version).",
                note: obstacle.sentence)
            offer([.openReleasePage(release.page), .later])
        case .checkFailed(let failure):
            say("Pipsqueak could not check for updates", failure.sentence)
            offer([.ok])
        case .downloading(let release):
            say("Downloading Pipsqueak \(release.version)…", underWay: true)
            offer([])
        case .installing(let release):
            say("Installing Pipsqueak \(release.version)…", underWay: true)
            offer([])
        case .installFailed(let failure, let release):
            let sentence = failure.sentence(installing: release, inPlaceOf: build)
            if failure.leavesTheReleaseInstalled {
                // The release's page has nothing left to give.
                say("Pipsqueak \(release.version) is installed", sentence)
                offer([.ok])
            } else {
                say("Pipsqueak \(release.version) was not installed", sentence)
                offer([.openReleasePage(release.page), .ok])
            }
        }
    }

    private func say(_ headline: String, _ detail: String? = nil, note: String? = nil, underWay: Bool = false) {
        self.headline.stringValue = headline
        self.detail.stringValue = detail ?? ""
        self.note.stringValue = note ?? ""
        // A stack view leaves no room for what is hidden.
        self.detail.isHidden = detail == nil
        self.note.isHidden = note == nil
        progress.isHidden = !underWay
        if underWay {
            progress.startAnimation(nil)
        } else {
            progress.stopAnimation(nil)
        }
    }

    /// Puts a button in the window for each offer, the first of them the one that Return presses.
    private func offer(_ offers: [Offer]) {
        self.offers = offers
        buttons = offers.indices.map { index in
            let button = NSButton(title: offers[index].title, target: self, action: #selector(takeOffer(_:)))
            button.tag = index
            // A button is as wide as its title, which for OK is too narrow to look like one.
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 72).isActive = true
            switch offers[index] {
            // Esc, which is how a dialog is put off, and put away.
            case .later, .ok: button.keyEquivalent = "\u{1b}"
            default: break
            }
            return button
        }
        buttons.first?.keyEquivalent = "\r"
        // The button that Return presses is the last of its row, as in every dialog of macOS. What
        // is no answer to the window is at the other end of the row, apart from those that are.
        let apart = offers.indices.filter { if case .releaseNotes = offers[$0] { true } else { false } }
        buttonRow.setViews(apart.map { buttons[$0] }, in: .leading)
        buttonRow.setViews(offers.indices.filter { !apart.contains($0) }.reversed().map { buttons[$0] }, in: .trailing)
        buttonRow.isHidden = buttons.isEmpty
    }

    @objc private func takeOffer(_ sender: NSButton) {
        take(offers[sender.tag])
    }
}

private extension UpdateCheck.Failure {
    /// What kept the check from telling, for whoever asked.
    var sentence: String {
        switch self {
        case .unknownRunningVersion: "This copy of Pipsqueak has no version to compare a release with."
        case .noConnection: "This Mac is not connected to the internet."
        case .noAnswer: "GitHub did not answer."
        case .errorStatus(let status): "GitHub answered with an error (\(status))."
        case .unreadableAnswer: "GitHub's answer could not be read as a release."
        }
    }
}

private extension UpdateInstall.Failure {
    /// What stopped the install of a release in place of the copy that is running, for whoever
    /// asked for it.
    func sentence(installing release: Release, inPlaceOf build: BuildInfo) -> String {
        switch self {
        case .cannotInstallHere(let obstacle): obstacle.sentence
        case .noTemporaryFolder: "Pipsqueak could not make a temporary folder for the download."
        case .noConnection: "This Mac is not connected to the internet."
        case .noAnswer: "The download got no answer."
        case .cannotSaveDownload: "The download could not be saved to the disk Pipsqueak is on."
        case .errorStatus(let status): "The download was answered with an error (\(status))."
        case .digestMismatch: "The download is not the file GitHub lists for this release."
        case .cannotUnpack: "The download could not be unpacked."
        case .notPipsqueak: "The download holds something other than Pipsqueak."
        case .anotherIdentifier: "The app in the download is not Pipsqueak."
        case .anotherVersion: "The app in the download is not version \(release.version)."
        case .notNewer: "Version \(release.version) is not newer than the version you have."
        case .brokenSignature: "The app in the download is not what was signed."
        case .noMinimumMacOS: "The app in the download does not say which macOS it needs."
        case .needsLaterMacOS(let needed):
            "Version \(release.version) needs macOS \(needed) or later, and this Mac has an earlier one."
        case .cannotReplace: "The new version could not be put in place of the one you have."
        case .movedAside(to: let place?):
            "The new version could not be put in place, and the version you have was moved on the way: "
                + "it is now at \(place.path)."
        case .movedAside(to: nil):
            "The new version could not be put in place, and the version you have is no longer where it was."
        case .cannotRelaunch:
            "Pipsqueak could not open again by itself: this is still version \(build.version), "
                + "until you quit it and open it again."
        }
    }
}

private extension UpdateInstall.Obstacle {
    /// What keeps Pipsqueak from installing a release where it is, for whoever is offered the
    /// release's page in place of an install.
    var sentence: String {
        switch self {
        case .buildOfYourOwn: "This copy is a build of your own, which Pipsqueak never replaces with a release."
        case .translocated:
            "Pipsqueak cannot update itself from where it was unzipped: move it to Applications and open it from there."
        case .notWritable:
            "Pipsqueak cannot update itself here: your account may not change the app, or the folder it is in."
        case .noAsset: "Pipsqueak cannot install this release by itself: it has no download that can be checked."
        }
    }
}
