# Contributing to Pipsqueak

Thank you for taking an interest. Pipsqueak is a small app and means to stay one, which makes it
quick to get into: fewer than thirty short Swift files, no dependencies, and tests that run in
seconds.

## What helps most

- **Fixing the mini player when YouTube changes its page.** Pipsqueak depends on a handful of names
  in YouTube's markup, and YouTube changes them without notice. See
  [When the mini player breaks](#when-the-mini-player-breaks).
- **Bug reports.** Say which macOS version you are on, which Pipsqueak, what you did, what you
  expected and what happened. About Pipsqueak, under the icon in the menu bar, gives the version and
  the commit. If the trouble is on one page or one video, include its address.
- **Small fixes and polish.** Send a pull request.

Before building anything larger than a fix, such as a new feature, a setting or a change to how the
window behaves, open an issue to talk it through. A feature that does not fit is easier to hear
about before the work than after.

## Set-up

You need macOS 26 or later and the Swift 6 toolchain that comes with Xcode.

    git clone https://github.com/baconbit-io/pipsqueak.git
    cd pipsqueak
    ./scripts/bundle.sh debug
    open build/Pipsqueak.app

Run the bundle, not `swift run`: the bundle's `Info.plist` is what makes Pipsqueak an agent app and
gives it its identifier. A debug bundle is open to Safari's Web Inspector, so you can look at the
page: in Safari, find Pipsqueak under your Mac's name in the Develop menu. `./scripts/bundle.sh` on
its own builds the app to use.

With [just](https://just.systems) installed, `just run debug` does the last two steps, and quits any
copy of Pipsqueak that is running before it opens the new one. That copy can be the one you use:
every copy goes by the same identifier, and shares the YouTube sign-in and the window positions kept
under it.

The app has no Dock icon and no menus, only an icon in the menu bar. To quit it, choose Quit
Pipsqueak under that icon, press ⌘Q while its window is the one you last clicked, or click the ✕ on
its bar.

## Tests

    swift test

runs the tests that need no network: where links go, the two modes and their window frames, the
keyboard shortcuts, dragging the window by the bar, full screen, the menu bar icon with what About
shows, and the checkbox in Settings. They cover the updater too: how versions compare, what the
check makes of each answer GitHub can give or fail to give, what the update window then says and
offers, when Pipsqueak checks by itself as it opens, what marks a release build, and how the
session that asks GitHub is set up. And they cover the install: where Pipsqueak can replace itself
and where it cannot, each of its six steps and each way a download is refused, a swap that fails
with the disk in each state macOS can leave it in, what the window says while an install is under
way and when one fails, calling one off, what the shell that opens the new copy is handed, and a
debug build's feed.

The updater is tested without GitHub, a browser or a window on screen. It is handed what it needs
of the world as one value, `UpdaterSurroundings`, and a test hands it `UpdaterSurroundings.test`,
in `UpdateCheckTests.swift`: a canned answer in place of GitHub's, a clock that stands still, a Mac
that runs macOS 26.2 whichever Mac the tests are run on, and a note of what it was asked to show in
place of showing it. A test of what is kept in defaults takes defaults of its own from
`withDefaultsOfItsOwn`, in `SettingsTests.swift`, which keeps them in a temporary folder and
removes them.

An install is tested on real bundles, and never on a copy of Pipsqueak that is installed.
`withInstalledCopy`, in `UpdateInstallTests.swift`, makes a small app bundle in a temporary folder,
signed ad hoc as `scripts/bundle.sh` signs Pipsqueak, and hands the test an `InstalledCopy`: that
bundle in place of the app's own, a download that is a zip the test made with `ditto`, as
`scripts/package.sh` makes a release's, and a relaunch that is only noted. A test of a refusal
holds the bundle to being byte for byte what it was. The copy on one of macOS's translocated paths
and the copy in a folder that cannot be written to are stand-ins: a path with `AppTranslocation` in
it, and a folder whose permissions the test takes away.

The swap is Foundation's `replaceItemAt`, and a test makes it for real, on the disk its temporary
folder is on, which is in APFS format. There a swap that fails has either moved nothing or put the
new bundle in place, and both are tested as they happen. On a disk in Mac OS Extended format macOS
moves the old bundle aside first, and a swap that fails can leave it there, with nothing in its
place. A test has no such disk, so it hands the install a swap of its own that fails as that one was
seen to, in place of `UpdaterSurroundings.replace`. That swap runs on the main thread, as the real
one does so that no quit comes in the middle of it: nothing in it may wait on the main thread.

Two things are left to a check by hand, under [Watching an update](#watching-an-update). No test
runs the relaunch, the small shell in `Relaunch.swift` that waits for Pipsqueak to quit and opens
it again: it would have to launch an app. `RelaunchTests.swift` holds the shell to what it is
handed, the process to wait for, the bundle to open and the script, and starts nothing. And no test
shows what macOS makes of an update, above all of one that replaces a copy downloaded with a
browser and opened with Open Anyway.

No test downloads from GitHub either. The real download is run on a feed of files, in
`DebugFeedTests.swift`, and the live suite below stops at GitHub's answer.

    PIPSQUEAK_LIVE=1 swift test --filter LiveYouTube

checks the mini player and YouTube's full-screen button against the real YouTube. It needs a
connection, plays a video with the sound off and takes about ten seconds. Run it whenever you change
`MiniPlayerPage.swift`, `FullScreenPage.swift` or anything else that acts on the page.

    PIPSQUEAK_LIVE=1 swift test --filter LiveGitHub

asks the real GitHub for the latest release, as the app asks, and checks that the answer is still
one the updater can read: a tag that is a version, the release's zip under its name, and a SHA-256
digest for the zip. It cannot pass yet. The repository is private, and to whoever asks without a
token, as the check does, GitHub answers 404: the suite fails with that status, and in the app
every check fails with it too, until the repository is public. From then on, run it whenever you
change what the check reads, in `Release.swift`, or how a release is published.

Every pull request runs `swift test` on GitHub and packages the app the way a release does, and so
does every push to `main`. The live tests are not run there: run them yourself.

## Where things are

Everything is in `Sources/Pipsqueak`.

| File | What is in it |
| --- | --- |
| `PipsqueakApp.swift`, `AppDelegate.swift` | Starting up, opening About and Settings, having the updater check once the player is on screen and when Check for Updates… is chosen, and quitting |
| `PlayerWindow.swift` | The borderless window that floats above the others |
| `PlayerWindowController.swift` | The two modes, the window frame each one keeps, giving a page in full screen the whole window, showing and fading the bar, and keeping navigation on YouTube |
| `PlayerMode.swift` | The modes themselves and where each first appears |
| `PlayerContentView.swift` | How the bar and the page are laid out: the bar docked above the page, or floating over it |
| `ControlBar.swift` | The bar: its buttons, its title, and dragging the window by it |
| `PlayerWebView.swift` | How the web view is set up, the Safari user agent included, and Esc out of full screen |
| `MiniPlayerPage.swift` | Everything Pipsqueak knows about YouTube's markup |
| `FullScreenPage.swift` | The stand-in for the Fullscreen API that keeps full screen inside the window |
| `LinkPolicy.swift` | Which links stay in the player and which open in the browser |
| `MainMenu.swift` | The keyboard shortcuts, and the commands under the icon in the menu bar |
| `LoadFailurePage.swift` | The page shown when one cannot be loaded |
| `MenuBarItem.swift` | The icon in the menu bar |
| `AuxiliaryWindow.swift` | The window that About, Settings and the updater each open in, at the player's level so that the player does not cover it |
| `AboutView.swift`, `BuildInfo.swift` | What About shows: the version and the commit, read from `Info.plist`, as is the marker of a release build |
| `SettingsView.swift` | What Settings shows: one checkbox, for the check on start. A new setting goes here |
| `Updater.swift` | The updater as the app sees it: the check on start and when it is made, Check for Updates…, Install and Relaunch and calling an install off, one check or install at a time, and what the update window is given to show |
| `UpdateCheck.swift` | The check itself: the address it asks, which a debug build can be given another in place of, and what it makes of the answer, or of getting none |
| `Release.swift`, `Version.swift` | What Pipsqueak reads of GitHub's answer for a release, and versions: how one is read and how two compare |
| `UpdateInstall.swift` | Whether Pipsqueak can install a release where it is, and the six steps of an install, with every check a download has to pass before it replaces the app |
| `Relaunch.swift` | The last of the six steps: the shell that opens the new copy once the old one is gone, and the quit |
| `UpdateView.swift` | What the update window says and offers in each state, with its sentence for each thing that can stop a check or an install |
| `UpdaterSurroundings.swift` | What the updater is handed of the world around it, the real one or a test's: GitHub, the defaults, the clock, the browser, the screen, the download, the macOS the Mac runs, the app's own bundle, the swap that replaces it and the relaunch. The session that asks GitHub is set up here, and with it what a check and a download send, and so is which failures of a request mean that the Mac has no connection. It is also where a debug build pointed at a feed of its own counts as a release build |
| `UpdateDefaults.swift` | What the updater keeps in the app's defaults: the setting, and the date of the last check on start that got an answer. Both names are fixed once a version ships with them. In a debug build only, the address of a feed of one's own |

`Support/Info.plist` and `scripts/bundle.sh` make the app bundle, and the `Justfile` builds it and
opens it. `Support/AppIcon.icon` is the icon, a mouse whose head is a play button, in the colours of
the BaconBit logo: it is an Icon Composer document, so open it in Icon Composer, which comes with
Xcode, to change it. `Support/MenuBarIcon.svg` is the same mouse for the menu bar, which shows the
shape of an icon in its own colour: the drawing needs one colour only, and carries the size it is
shown at, in points. Keep it within 18 points each way, the size of the icons beside it.
`scripts/package.sh` makes the zip a release offers, and `release.config.mjs` and
`.github/workflows` hold the rest of the pipeline. The screenshots in the README are in
`docs/screenshots`. The icon the README opens with, `docs/app-icon.png`, is the app's icon as macOS
draws it, and no build makes it: when you change `Support/AppIcon.icon`, run
`scripts/readme-icon.sh`, which draws it again with the tool that comes with Icon Composer, and
commit the file with the change.

`CLAUDE.md` and `docs/agents` are for coding agents, and none of it goes into the app. They say
where the issues are, which labels sort them, and where a glossary and the records of decisions go
once there are any.

## When the mini player breaks

The mini player works by hiding everything on YouTube's watch page except the video player. When
YouTube renames one of the elements involved, the video stops filling the window, or the rest of the
page shows around it.

1. Run the live tests against YouTube. A failure there tells you it is the markup and not your Mac.
2. Build with `./scripts/bundle.sh debug`, open a video, and attach Safari's Web Inspector.
3. Find what has become of the elements named at the top of `MiniPlayerPage.swift`: `ytd-app`, the
   whole page; `ytd-watch-flexy`, the watch page; `#movie_player`, the video player; and
   `ytd-popup-container`, which holds YouTube's dialogs.
4. Change the stylesheet in `MiniPlayerPage.swift`. The live tests name the same elements in
   `Tests/PipsqueakTests/LiveYouTubeTests.swift`, so change them there too.
5. Run the live tests again.

Full screen is another matter. `FullScreenPage.swift` names nothing of YouTube's: it stands in for
the standard Fullscreen API, as far as YouTube's player uses it. If the player's full-screen button
stops working, the live tests say so, and what to find out is which part of the API the player has
started to use.

## Watching an update

The tests stop short of what only a real app shows: Pipsqueak putting a release in its own place,
quitting, and opening again as the new version. To watch that before a release is made, point a
debug build at a feed of your own, a folder that stands in for GitHub.

A debug build reads the address of such a feed from the app's defaults, under
`DebugBuildUpdateFeed`, each time it checks. While the address is there, the build asks it in place
of GitHub and counts as a release build: it checks when it opens, and it can replace itself. A
release build has none of that code.

Make a release to update to, and a feed that offers it:

    scripts/package.sh 9.9.9
    feed=$(mktemp -d)
    cp build/Pipsqueak-9.9.9.zip "$feed"
    digest=$(shasum -a 256 "$feed/Pipsqueak-9.9.9.zip" | cut -d ' ' -f 1)
    printf '{
      "tag_name": "v9.9.9",
      "html_url": "https://github.com/baconbit-io/pipsqueak/releases",
      "assets": [
        {
          "name": "Pipsqueak-9.9.9.zip",
          "digest": "sha256:%s",
          "browser_download_url": "file://%s/Pipsqueak-9.9.9.zip"
        }
      ]
    }
    ' "$digest" "$feed" > "$feed/latest.json"

The feed is two files: the zip, and in `latest.json` what GitHub would answer for the release, cut
down to what the check reads. The version has to be greater than the debug build's, which is the
one in `Support/Info.plist`. The zip has to be of that version, and to go by the name
`Pipsqueak-<version>.zip`. `html_url`, the release's page, has to be a web address.

Then make the debug build, and point it at the feed:

    scripts/bundle.sh debug
    defaults write io.baconbit.pipsqueak DebugBuildUpdateFeed "file://$feed/latest.json"

Keep to that order: `scripts/package.sh` leaves its release build in `build/Pipsqueak.app`, where
`scripts/bundle.sh debug` then puts the debug build.

Quit Pipsqueak if a copy of it is running, and open the debug build:

    open build/Pipsqueak.app

The player opens, and after it the update window: Pipsqueak 9.9.9 is available, and you have
version 0.1.0. Click Install and Relaunch. The window says that it is downloading, then that it is
installing, and Pipsqueak quits. What to watch for is what no test shows. Pipsqueak opens again by
itself, once, and macOS has nothing to say about it. About Pipsqueak gives version 9.9.9. The
YouTube sign-in and the window's positions are as they were.

If the update window does not come, the check on start was not made. A debug build shares the
defaults of the copy you use: it obeys the checkbox in Settings, and it does not check within a day
of the last check on start that got an answer, whichever copy made it. Choose Check for Updates…
under the icon in the menu bar, or have the last check forgotten before you open the debug build:

    defaults delete io.baconbit.pipsqueak LastUpdateCheck

The window's sentences are the ones a release shows, so what goes wrong with a feed reads as
GitHub's doing: a `latest.json` that is not where the address says is "GitHub did not answer."

When you are done, take the address out:

    defaults delete io.baconbit.pipsqueak DebugBuildUpdateFeed

Until then, every debug build asks the feed, and counts as a release build. To watch the update
again, run `scripts/bundle.sh debug` again: `build/Pipsqueak.app` is the release build 9.9.9 now.

### From a copy downloaded with a browser

To macOS, a copy that was downloaded with a browser is not what a copy built on the same Mac is: it
marks the download, and stops the app until Open Anyway. That is the copy everyone else has, and
the one an update has to work from. To watch it, send the debug build the way of a download before
you open it. Zip it as a release is zipped, and serve the feed's folder to this Mac alone, with the
`python3` that comes with Xcode:

    ditto -c -k --keepParent build/Pipsqueak.app "$feed/Pipsqueak-debug.zip"
    python3 -m http.server --directory "$feed" --bind 127.0.0.1 8000

Download `http://127.0.0.1:8000/Pipsqueak-debug.zip` with a browser, and stop the server with ⌃C.
Unzip the download if the browser has not, drag Pipsqueak to Applications in the Finder, and open
it by way of Open Anyway, as the README's Install section tells. On a copy that came that way,
`xattr /Applications/Pipsqueak.app` lists `com.apple.quarantine`. From there it is the same update,
with one thing more to watch for: version 9.9.9 opens with no warning from macOS and no Open
Anyway.

That copy takes the place of the one you use, and ends as 9.9.9, a release build that no release
will ever be newer than. Put your own copy back in Applications when you are done.

## Conventions

- **No dependencies.** Pipsqueak is built on what comes with macOS alone: AppKit and WebKit, and
  for the updater Foundation's networking, CryptoKit, the Security framework, and tools every Mac
  has, `ditto` and `open` among them. If a change seems to need a package, raise it in an issue
  first.
- **YouTube's markup stays in one file.** No selector or element name of YouTube's belongs anywhere
  in `Sources` but `MiniPlayerPage.swift`.
- **Comments say why.** The code says what it does; a comment is for what the code cannot say, such
  as the reason for a workaround.
- **Tests come with the change.** They use Swift Testing, and each is named for the behaviour it
  checks, like `eachModeComesBackToTheFrameItWasLeftIn`. A new shortcut goes in `MainMenu.swift` and
  gets a case in `MainMenuTests.swift`.
- **Style follows the code around it.** There is no formatter or linter to run.
- **The README stays true.** If you change a shortcut, a behaviour or a limit, change the README in
  the same pull request. The same goes for what the update check and the download send, which the
  README spells out: the address is in `UpdateCheck.swift`, and the rest in
  `UpdaterSurroundings.swift`.
- **What an install checks is all that is checked.** An update does not pass through Gatekeeper, so
  nothing stands between a download and the app's place but Pipsqueak's own checks. They are in
  `UpdateInstall.swift`, but for two that are made where what they check comes in: `Release.swift`
  takes a digest only as GitHub writes a SHA-256, and `UpdaterSurroundings.swift` reads the status
  the download was answered with. None of them is to be skipped or softened. One gives way by
  design, and in a debug build only: pointed at a feed of its own, such a build counts as a release
  build, and can install, where any other build of your own cannot. The code for that is in no
  release build. The README tells its readers what the checks prove and what they do not: change
  one, and that passage changes with it.

## Pull requests

- Branch from `main` and keep a pull request to one change.
- Make sure `swift test` passes, and the live tests against YouTube too if you touched anything that
  acts on the page.
- Say what the change does and why. For anything you can see, add a screenshot or a short recording.
- Write commit subjects the way the history does: a type, a colon, then what the commit does, as in
  `fix: use the bundle identifier io.baconbit.pipsqueak`. Title the pull request the same way: it is
  squashed into one commit whose subject is the title, or a lone commit's own subject, and that
  subject decides the release (see [Releases](#releases)). A check on the pull request holds the
  title, and a lone commit's subject, to that form, and the pull request cannot be merged until it
  passes. Fixing the title runs the check again.

## Releases

Merging into `main` releases nothing. A release is made by hand, by someone who can write to the
repository: run the Release workflow on `main`, from the repository's Actions tab or with

    gh workflow run release.yml

It runs the tests, then [semantic-release](https://semantic-release.gitbook.io), which reads the
subjects of the commits since the last release. When one of them calls for a release, it tags the
commit, writes the release notes from the subjects and publishes the release on GitHub, with the
app, built by `scripts/package.sh`, as its download. When none does, the run ends without a
release.

The app carries its release's version and the commit it was built from, which `scripts/bundle.sh`
writes into its `Info.plist` and About shows. With the version, the script writes the key
`PipsqueakRelease`, which marks the app as a release build: only a release build checks for updates
when it opens, and only a release build puts a newer release in its own place. A build of your own
is bundled with no version given. It has the version in `Support/Info.plist`, `-dirty` after the
commit where it has changes that are not committed, and no marker: it checks only when you choose
Check for Updates…, which holds the latest release against the version in `Support/Info.plist`,
and it is offered the release's page, never an install. The one exception is a debug build pointed
at a feed of its own, under [Watching an update](#watching-an-update).

Of the commits a release takes in, the one that calls for the most decides its version:

| Subject | Releases |
| --- | --- |
| `feat: …` | a minor version, as from 0.1.0 to 0.2.0 |
| `fix: …` or `perf: …` | a patch, as from 0.1.0 to 0.1.1 |
| `build:`, `chore:`, `ci:`, `docs:`, `refactor:`, `style:` or `test:` | nothing |

A `!` after the type, as in `feat!: …`, or a `BREAKING CHANGE:` footer marks a breaking change.
While the version starts with 0, a breaking change raises the minor version, the same as a feature.
To release 1.0.0, take that rule out of `release.config.mjs`.

The release tooling is the one place the repository uses Node: `package.json` pins semantic-release
for the release workflow, and none of it goes into the app.

### What a release must look like

From the first release that checks for updates, every installed copy finds the next release by what
is listed here, and installs it only if it is made as listed here. A copy that is out cannot be
told of a change to any of it, so none of it is free to change.

- **The repository's owner and name.** A copy asks GitHub's API for the latest release of
  `baconbit-io/pipsqueak`, at the address in `UpdateCheck.swift`. GitHub never gives a draft or a
  prerelease as the latest.
- **The tag:** `v`, then the version as three numbers, as in `v0.3.0`, which is how
  semantic-release writes it. A tag of another form, such as `0.3.0` or `v0.3.0-beta.1`, is not
  read as a version: while such a release is the latest, every check fails, and no copy hears of an
  update.
- **The zip's name:** `Pipsqueak-<version>.zip`, as `scripts/package.sh` gives it. The check looks
  for the zip by that name, and reads the SHA-256 digest GitHub lists for it, which is what an
  install holds the download to. A release that lacks either is announced all the same, and no copy
  can install it: each offers the release's page.
- **What the zip holds:** `Pipsqueak.app` and nothing beside it, zipped as `scripts/package.sh`
  zips it. The app goes by the identifier in `Support/Info.plist`, `io.baconbit.pipsqueak`, carries
  the tag's version, and is signed once everything else is in it, as `scripts/bundle.sh` signs it.
  A copy checks each of these on what it has downloaded, and installs nothing that fails one.
- **The macOS it needs:** `LSMinimumSystemVersion` in the app's `Info.plist`, which comes from
  `Support/Info.plist`, as one to three numbers with a dot between two, such as `26.0`. A copy
  installs a release only where its Mac runs that macOS or a later one. A release that lacks the
  key, or writes it another way, is installed by no copy.

The live suite against GitHub, under [Tests](#tests), checks the latest release for the tag, the
zip and its digest.

A release also has to keep the marker, which it gets by being bundled with its version given, as
`scripts/package.sh` bundles it. Without the marker it would take itself for a build of your own:
it would never check by itself, and never install a release. `scripts/package.sh` reads the marker
back from the bundle before it zips it, and stops where it is missing: the release stops there,
and so does the packaging every pull request runs.

A copy takes a release for an update only when the release's version is greater than its own,
number by number, and an install goes forward only. To mend a release that went wrong, publish a
newer one: taking it down leaves the copies that have it where they are.

GitHub's answer does not say which macOS a release needs, so the check cannot tell. Raise
`LSMinimumSystemVersion` in `Support/Info.plist`, and a copy on an older macOS is told of that
release like any other, with Install and Relaunch. The install then stops once the download is
checked, and says which macOS the release needs: the copy stays as it was, on the last version its
Mac opens. The key is all that an install reads of this. Raise it whenever you raise the platform
in `Package.swift`, which is what the app is built for.

### Before the first release that updates itself

Three things are to be done by hand before a release carries the updater to anyone:

- **Make the repository public.** Until it is, GitHub answers every check with 404: nothing shows
  when Pipsqueak opens, and Check for Updates… says that GitHub answered with an error. Then run
  the live suite against GitHub, which can pass from that day on.
- **Watch one update,** as under [Watching an update](#watching-an-update), from a copy downloaded
  with a browser and opened with Open Anyway. Whether macOS lets an app signed ad hoc replace
  itself is written down nowhere. It was tried on macOS 27.2.1, with a stand-in app bundled,
  signed and zipped as Pipsqueak is, and never with Pipsqueak itself.
- **Watch the same on macOS 26,** if a Mac or a virtual machine that runs it is at hand: the trial
  did not cover it.

Only a version that has the updater can update itself. Everyone on 0.2.0 or earlier updates by
hand once more, as the README's Install section tells them.

## License

Pipsqueak is released under the [MIT License](LICENSE). By contributing, you agree that your
contribution is released under the same license.
