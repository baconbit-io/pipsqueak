# Contributing to Pipsqueak

Thank you for taking an interest. Pipsqueak is a small app and means to stay one, which makes it
quick to get into: fewer than twenty short Swift files, no dependencies, and tests that run in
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
keyboard shortcuts, dragging the window by the bar, full screen, and the menu bar icon with what
About shows.

    PIPSQUEAK_LIVE=1 swift test --filter LiveYouTube

checks the mini player and YouTube's full-screen button against the real YouTube. It needs a
connection, plays a video with the sound off and takes about ten seconds. Run it whenever you change
`MiniPlayerPage.swift`, `FullScreenPage.swift` or anything else that acts on the page.

Every pull request runs `swift test` on GitHub and packages the app the way a release does, and so
does every push to `main`. The live tests are not run there: run them yourself.

## Where things are

Everything is in `Sources/Pipsqueak`.

| File | What is in it |
| --- | --- |
| `PipsqueakApp.swift`, `AppDelegate.swift` | Starting up, opening About and Settings, and quitting |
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
| `AuxiliaryWindow.swift` | The window that About and Settings each open in, at the player's level so that the player does not cover it |
| `AboutView.swift`, `BuildInfo.swift` | What About shows: the version and the commit, read from `Info.plist` |
| `SettingsView.swift` | What Settings shows, which is nothing yet: the first setting goes here |

`Support/Info.plist` and `scripts/bundle.sh` make the app bundle, and the `Justfile` builds it and
opens it. `Support/AppIcon.icon` is the icon, a mouse whose head is a play button, in the colours of
the BaconBit logo: it is an Icon Composer document, so open it in Icon Composer, which comes with
Xcode, to change it. `Support/MenuBarIcon.svg` is the same mouse for the menu bar, which shows the
shape of an icon in its own colour: the drawing needs one colour only, and carries the size it is
shown at, in points. Keep it within 18 points each way, the size of the icons beside it.
`scripts/package.sh` makes the zip a release offers, and `release.config.mjs` and
`.github/workflows` hold the rest of the pipeline. The screenshots in the README are in
`docs/screenshots`.

`CLAUDE.md` and `docs/agents` are for coding agents, and none of it goes into the app. They say
where the issues are, which labels sort them, and where a glossary and the records of decisions go
once there are any.

## When the mini player breaks

The mini player works by hiding everything on YouTube's watch page except the video player. When
YouTube renames one of the elements involved, the video stops filling the window, or the rest of the
page shows around it.

1. Run the live tests. A failure there tells you it is the markup and not your Mac.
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

## Conventions

- **No dependencies.** Pipsqueak is built on AppKit and WebKit alone. If a change seems to need a
  package, raise it in an issue first.
- **YouTube's markup stays in one file.** No selector or element name of YouTube's belongs anywhere
  in `Sources` but `MiniPlayerPage.swift`.
- **Comments say why.** The code says what it does; a comment is for what the code cannot say, such
  as the reason for a workaround.
- **Tests come with the change.** They use Swift Testing, and each is named for the behaviour it
  checks, like `eachModeComesBackToTheFrameItWasLeftIn`. A new shortcut goes in `MainMenu.swift` and
  gets a case in `MainMenuTests.swift`.
- **Style follows the code around it.** There is no formatter or linter to run.
- **The README stays true.** If you change a shortcut, a behaviour or a limit, change the README in
  the same pull request.

## Pull requests

- Branch from `main` and keep a pull request to one change.
- Make sure `swift test` passes, and the live tests too if you touched anything that acts on the page.
- Say what the change does and why. For anything you can see, add a screenshot or a short recording.
- Write commit subjects the way the history does: a type, a colon, then what the commit does, as in
  `fix: use the bundle identifier io.baconbit.pipsqueak`. Title the pull request the same way: it is
  squashed into one commit whose subject is the title, or a lone commit's own subject, and that
  subject decides the release (see [Releases](#releases)). A check on the pull request flags a title
  or subject that does not fit.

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
writes into its `Info.plist` and About shows. A build of your own has the version in
`Support/Info.plist`, and `-dirty` after the commit where it has changes that are not committed.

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

## License

Pipsqueak is released under the [MIT License](LICENSE). By contributing, you agree that your
contribution is released under the same license.
