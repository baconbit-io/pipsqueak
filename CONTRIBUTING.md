# Contributing to Pipsqueak

Thank you for taking an interest. Pipsqueak is a small app and means to stay one, which makes it
quick to get into: about thirty short Swift files, no dependencies, and tests that run in seconds.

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
every copy goes by the same identifier, and shares the sign-ins and the window positions kept under
it.

The app has no Dock icon and no menus, only an icon in the menu bar. To quit it, choose Quit
Pipsqueak under that icon, press ⌘Q while its window is the one you last clicked, or click the ✕ on
its bar.

The Extension needs no build. To work on it, load the `extension` folder of your clone unpacked,
as the README's [Add the Extension](README.md#add-the-extension) tells but choosing that folder in
Load unpacked, and click the reload arrow on its card on the extensions page after each change.
`scripts/bundle.sh` puts the same folder inside the app, which is where Install Browser Extension…
copies it from. For a Move to reach the app you built, macOS has to send Pipsqueak links to that
copy: see [Trying the Extension](#trying-the-extension).

## Tests

    swift test

runs the tests that need no network: where links go, which Pipsqueak links let a video through and
the address each comes out as, what holds for every Service in the list, which of two Services is on
show and what follows it, choosing one from the menu under the menu bar icon or on the control bar,
the way to its home page from a video that started Pipsqueak, the name on the bar, the ticks in both
lists, the way back to what was showing, from a page that fails to load too, what the bar shows over
a video and when narrow, the two modes and their window frames, a video arriving in the mini player,
the mini player filled by a Service's CSS on the Service's own pages and on no others, the keyboard
shortcuts, which of them Pipsqueak gets before the page and which after it, dragging the window by
the bar, the room there is to grab its edges and corners by, where on the screen it may stay, full
screen, the menu bar icon with what About shows, the checkbox in Settings, and which Service
Pipsqueak opens on. They cover the Extension's folder too: what Install Browser Extension… puts
there and what its window says, and when a newer Pipsqueak puts its own Extension in place of the
one there, all on folders of the test's own, and never on yours. They cover the updater as well: how
versions compare, what the check makes of each answer GitHub can give or fail to give, what the
update window then says and offers, when Pipsqueak checks by itself as it opens, what marks a
release build, and how the session that asks GitHub is set up. And they cover the install: where
Pipsqueak can replace itself and where it cannot, each of its six steps and each way a download is
refused, a swap that fails with the disk in each state macOS can leave it in, what the window says
while an install is under way and when one fails, calling one off, what the shell that opens the new
copy is handed, and a debug build's feed.

A test's window never has the keyboard, so a test of who gets a key first, in `ShortcutTests.swift`,
does what `NSApplication` would: it offers the key to the window, then to the menu, with the menu's
commands aimed at the player. Its page takes every key it hears, as Netflix's player takes M.

Most tests of a page load it from a string, under an address that leads nowhere. That leaves nothing
to go back to, and a video that arrives is asked for at its address, so the tests of two Services, in
`ServiceOnShowTests.swift`, and the one of Back to a page that was left in full screen, in
`FullScreenTests.swift`, load their pages from `LocalSites`: a small server on your Mac, which
answers for the tests' two Services, `.videos` and `.shows`, and for any other host whose name ends
in `.localhost`. macOS answers for such a name by itself, so none of it goes over the network. A test
that clicks a link that leaves the player sets `openInDefaultBrowser` on the window controller, so
that no browser opens. A Player with every Service in the list, YouTube and Netflix, is started on a
blank page as though a video had arrived, and a test chooses neither: a home page of theirs would go
over the network.

A suite whose tests each open a page is marked `.serialized`, to open one at a time. All at once,
they are more than GitHub's runner keeps up with, and some give up waiting.

Every test makes its Player with an initializer of the tests' own, in
`PlayerWindowControllerTests.swift`. It sets `bringForward`, so that choosing a Service does not show
the player on your screen and take the keyboard from you. The Player keeps the Service last on show
in the defaults it is handed, and this initializer hands it none, so that nothing is kept: no test
may write `LastService` in the defaults of whatever runs the tests. A test of what is kept, in
`LastServiceTests.swift`, gives it defaults of the test's own, and gives YouTube and Netflix blank
pages for home pages.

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

checks the mini player and YouTube's full-screen button against the real YouTube, and that a video
arriving in a Pipsqueak link with `t=90s` plays in the mini player from about 1:30, the one thing a
Move depends on of YouTube. It needs a connection, plays videos with the sound off and takes about
fifteen seconds. Run it whenever you change `YouTube.swift`, `MiniPlayerPage.swift`,
`FullScreenPage.swift`, how the player shows a video that arrives, or anything else that acts on the
page.

    PIPSQUEAK_LIVE=1 swift test --filter LiveGitHub

asks the real GitHub for the latest release, as the app asks, and checks that the answer is still
one the updater can read: a tag that is a version, the release's zip under its name, and a SHA-256
digest for the zip. It cannot pass yet. The repository is private, and to whoever asks without a
token, as the check does, GitHub answers 404: the suite fails with that status, and in the app
every check fails with it too, until the repository is public. From then on, run it whenever you
change what the check reads, in `Release.swift`, or how a release is published.

    cd extension && node --test

runs the Extension's tests, in `pipsqueak-link.test.js`. They hold the Pipsqueak link a Move makes
to what YouTube's player reported: a time and a playlist, a video at 0, one that has ended, a live
stream, a time partway through a second, and IDs that need encoding. They hold it to what Netflix's
page reported too: a time partway through a second, a title at 0 or in its first second, one that has
ended, and a time that is not known. And they hold the link for a right-clicked address, of either
Service, which goes as it is. Each is checked as a whole Pipsqueak link, whose `url` parameter decodes
to the address expected. They need Node and nothing else: the Extension depends on nothing, so there
is nothing to install.

Two more things are left out on purpose, and left to a check by hand, under
[Trying the Extension](#trying-the-extension). No test calls Chrome's interfaces: the button, the
right-click item, the badge, the script run in the page, opening the link, and the reload by which
the Extension takes up a newer one put in its folder. A stand-in for `chrome` would test the
stand-in. And no test runs the few lines of `AppDelegate.swift` that hand a
link to the player, or hold it until the player is there: they belong to the app delegate, which
builds the real updater, and so cannot run in a test.

Every pull request runs `swift test` and the Extension's tests on GitHub, and packages the app the
way a release does, and so does every push to `main`. The Extension's tests run on the Node that
comes with GitHub's runner, with no action to set one up. The live tests are not run there: run
them yourself.

## Where things are

The app is all in `Sources/Pipsqueak`.

| File | What is in it |
| --- | --- |
| `PipsqueakApp.swift`, `AppDelegate.swift` | Starting up, opening About and Settings, having the updater check once the player is on screen and when Check for Updates… is chosen, putting the Extension in its folder when Install Browser Extension… is chosen and bringing it up to date as a newer Pipsqueak opens, receiving Pipsqueak links, whether Pipsqueak is running or a link starts it, and quitting. A link that is ignored leaves a line in the log, under the category `links` |
| `PlayerWindow.swift` | The window that floats above the others, with its title bar hidden, which it has for the wider edges that AppKit then gives it to resize by |
| `PlayerWindowController.swift` | The two modes, the window frame each one keeps, showing a video that arrives in a Pipsqueak link, giving a page that fails to load its place in the history, choosing a Service, which is one command, `choose(_:)`, with the items that a menu offers it by, giving a page in full screen the whole window, showing and fading the bar, and working out from each page which Service is on show, which `$serviceOnShow` tells the rest of the app, to keep links on it |
| `PlayerDefaults.swift` | What the Player keeps in the app's defaults: the Service last on show, for Pipsqueak to open on. It is under `LastService`, as `youtube` or `netflix`, and anything else there means the first Service in the list, YouTube. The key and the names are fixed once a version ships with them |
| `PlayerMode.swift` | The modes themselves and where each first appears |
| `PlayerContentView.swift` | How the bar and the page are laid out: the bar docked above the page, or floating over it, where it does not name the Service on show |
| `ControlBar.swift` | The bar: its buttons, among them the one that names the Service on show and lists those to choose from, its title, and dragging the window by it |
| `PlayerWebView.swift` | How the web view is set up, the Safari user agent included, Esc out of full screen, and offering a key held with Command to Pipsqueak's own shortcuts before the page gets it |
| `Service.swift` | What a Service is: its name, the one it is stored under, its home page, the addresses that are its own, those it signs in through, its CSS for the mini player and the videos it takes from Pipsqueak links. The list of every Service is here |
| `YouTube.swift` | YouTube, as a Service: everything the app knows about its addresses and its markup |
| `Netflix.swift` | Netflix, as a Service: its name, its addresses and which of those are titles, and nothing of its markup |
| `MiniPlayerPage.swift` | Putting a page in the mini player and back, with the CSS of whichever Service it belongs to. Every page gets every Service's CSS as it starts, and an attribute of its root element says which one applies, by the name the Service is stored under |
| `FullScreenPage.swift` | The stand-in for the Fullscreen API that keeps full screen inside the window |
| `LinkPolicy.swift` | Which links stay in the player, those of the Service on show, which open in the default browser, and which go nowhere, so that no page can open another app on the Mac |
| `PipsqueakLink.swift` | Pipsqueak links, `pipsqueak://open?url=<address>`: which ones are read, and the video of a Service that each lets through to the player. Which addresses are its videos, and the address each is shown at, is the Service's to say, in its own file: `YouTube.swift` has a Short shown as its watch page, and `Netflix.swift` a title's own page as the page that plays the title. Other tools build these links, so a link that gets through never comes to mean something else |
| `MainMenu.swift` | The keyboard shortcuts, which of them are Pipsqueak's own and come before the page, which is all but the Edit commands, and the commands under the icon in the menu bar |
| `LoadFailurePage.swift` | The page shown when one cannot be loaded |
| `MenuBarItem.swift` | The icon in the menu bar, and the menu under it, with the Services to choose from |
| `AuxiliaryWindow.swift` | The window that About, Settings and the updater each open in, at the player's level so that the player does not cover it, and how any window, the player's included, comes forward from another app |
| `AboutView.swift`, `BuildInfo.swift` | What About shows: the version and the commit, read from `Info.plist`, as is the marker of a release build |
| `SettingsView.swift` | What Settings shows: one checkbox, for the check on start. A new setting goes here |
| `BrowserExtension.swift` | The Extension inside the bundle and the folder a browser loads it from, `~/Library/Application Support/Pipsqueak/Extension`: putting the Extension there in one rename, and when a newer Pipsqueak replaces the one there, which is never with an older one. The folder's path is stored in every browser that loads it, so it is not free to change |
| `BrowserExtensionView.swift` | What the window of Install Browser Extension… says: the steps that load the Extension in the browser, the folder's path, Copy Path and Show in Finder, or what kept the Extension from being put there |
| `Updater.swift` | The updater as the app sees it: the check on start and when it is made, Check for Updates…, Install and Relaunch and calling an install off, one check or install at a time, and what the update window is given to show |
| `UpdateCheck.swift` | The check itself: the address it asks, which a debug build can be given another in place of, and what it makes of the answer, or of getting none |
| `Release.swift`, `Version.swift` | What Pipsqueak reads of GitHub's answer for a release, and versions: how one is read and how two compare |
| `UpdateInstall.swift` | Whether Pipsqueak can install a release where it is, and the six steps of an install, with every check a download has to pass before it replaces the app |
| `Relaunch.swift` | The last of the six steps: the shell that opens the new copy once the old one is gone, and the quit |
| `UpdateView.swift` | What the update window says and offers in each state, with its sentence for each thing that can stop a check or an install |
| `UpdaterSurroundings.swift` | What the updater is handed of the world around it, the real one or a test's: GitHub, the defaults, the clock, the browser, the screen, the download, the macOS the Mac runs, the app's own bundle, the swap that replaces it and the relaunch. The session that asks GitHub is set up here, and with it what a check and a download send, and so is which failures of a request mean that the Mac has no connection. It is also where a debug build pointed at a feed of its own counts as a release build |
| `UpdateDefaults.swift` | What the updater keeps in the app's defaults: the setting, and the date of the last check on start that got an answer. Both names are fixed once a version ships with them. In a debug build only, the address of a feed of one's own |

The Extension is in `extension`, and the script that draws its icons in `scripts`. It is plain
JavaScript that the browser loads as it is, with no build step and no dependencies.

| File | What is in it |
| --- | --- |
| `extension/manifest.json` | What the browser knows of the Extension: its name, its version, which a release replaces with its own, the three permissions it asks for, none of which warns on install, ⌥⇧P, and its `key`. The key gives the Extension the ID `oalldedibgblhlgcleimgmclipjookgg` wherever it is loaded from, and Chrome keeps Always allow under that ID: a new key is a new ID, and everyone is asked again |
| `extension/background.js` | The wiring to Chrome: the button, and the Move it makes, which asks Netflix's page on Netflix's hosts and YouTube's players anywhere else; ⌥⇧P, which Chrome delivers as a click; the right-click item and the links it shows on; the `none` badge; opening the Pipsqueak link from the Extension's own origin, with why from there and from nowhere else; and the reload, whenever a browser window comes to the front, that takes up another version Pipsqueak put in the Extension's folder |
| `extension/youtube-player.js` | Everything the Extension knows about YouTube's page: which elements are its players, and what they answer to. It runs in the page, and asks the player on show for its video, its time and its playlist, then pauses it |
| `extension/netflix-player.js` | Everything the Extension knows about Netflix's page: which address plays a title, and that the title plays in a video element. It runs apart from the page's own scripts, reads the title's ID from the address, and its time and whether it has ended from that element, then pauses it |
| `extension/pipsqueak-link.js` | The Extension's one piece of logic: the Pipsqueak link it opens, for a Move from YouTube or from Netflix, and for a right-clicked link. It touches nothing of Chrome's, so that Node can test it |
| `extension/pipsqueak-link.test.js` | Its tests |
| `extension/package.json` | Tells Node that the Extension's scripts are ES modules, as Chrome loads them, so that `node --test` runs them. Nothing is installed from it |
| `extension/icons` | The Extension's icon, at the four sizes Chrome asks for |
| `scripts/extension-icons.sh` | Draws those four from `Support/AppIcon.icon` |

`Support/Info.plist` and `scripts/bundle.sh` make the app bundle, with the Extension inside it, and
the `Justfile` builds it and opens it. `Info.plist` is also where the app claims the `pipsqueak` scheme of Pipsqueak links.
`Support/AppIcon.icon` is the icon, a mouse whose head is a play button, in the colours of the
BaconBit logo: it is an Icon Composer document, so open it in Icon Composer, which comes with Xcode,
to change it. `Support/MenuBarIcon.svg` is the same mouse for the menu bar, which shows the
shape of an icon in its own colour: the drawing needs one colour only, and carries the size it is
shown at, in points. Keep it within 18 points each way, the size of the icons beside it.
`scripts/package.sh` makes the zip a release offers, and `release.config.mjs` and
`.github/workflows` hold the rest of the pipeline. The screenshots in the README are in
`docs/screenshots`. The icon the README opens with, `docs/app-icon.png`, is the app's icon as macOS
draws it, and so are the Extension's, in `extension/icons`. No build makes them: when you change
`Support/AppIcon.icon`, run `scripts/readme-icon.sh` and `scripts/extension-icons.sh`, which draw
them again with the tool that comes with Icon Composer, and commit the files with the change.

`CLAUDE.md` and `docs/agents` are for coding agents, and none of it goes into the app. They say
where the issues are, which labels sort them, and where the glossary and the records of decisions
are. `GLOSSARY.md` gives the words for what Pipsqueak is made of and does, the Player, the
Extension, a Move and the rest: use them in code, tests and copy. `docs/adr` records the decisions
that shape it, starting with why the Extension reaches the Player through a link.

## Adding a Service

A Service is a video site the Player can show. Each is one value, in a file of its own, and
`YouTube.swift` is the one to start from.

To be in the list, a Service has to sign in, browse, play, fill the mini player with the video, and
go full screen within the window. Someone with an account checks that by hand, and the pull request
says who did.

What to write:

1. A file with the Service in it, as an `extension Service`. The compiler asks for its name, the name
   it is stored under, its home page and the domains that are its own. The stored name is how
   Pipsqueak finds the Service it last showed when it opens again. It is fixed once a version ships
   with it, so choose one that no Service has had, even one that has left the list.
2. The pages it signs in through, where they are on another site. Where a clicked link is redirected,
   the app asks `LinkPolicy.swift` about each redirect as though it were the link, so a page that is
   missing opens in the default browser halfway through signing in. Give the path too where the other
   site does more than sign people in, and list each country's host where they differ.
3. Its CSS for the mini player, unless its player fills the page by itself. The rules apply in the
   mini player alone, and on the Service's own pages alone. They are nested in a rule for the root
   element, so write `&` in place of `html`. Hide the page and show the player, rather than covering
   one with the other. Where the player will not be pinned to the window, look for a `transform` on
   something around it.
4. A line in the list, in `Service.swift`. The menu under the icon in the menu bar and the list on
   the control bar are both built from it, so that line is all it takes to open the new Service: run
   the app and choose it in either. The tests in `ServiceTests.swift` run on it too, and the one in
   `MainMenuTests.swift` that spells the menu out needs its name.

Move to Pipsqueak and Pipsqueak links are extras, which YouTube and Netflix have and a new Service can
do without. For Pipsqueak links, the Service's `video` says which addresses are its videos, and the
one the player shows for each: what it accepts is fixed once a version ships with it. A Move and Open
link in Pipsqueak take that first, then the Service's hosts and links in `extension/background.js`, a
module for its page beside `youtube-player.js` and `netflix-player.js`, and the link to build in
`pipsqueak-link.js`. `moveForPage`, in `background.js`, has to choose the new Service on its hosts:
until it does, a Move asks the page for YouTube's players, and shows `none`.

A Service that stops working, and that nobody can mend, leaves the list in the next release until
someone does, so that everything on the list works.

## When the mini player breaks

The mini player works by hiding everything on YouTube's watch page except the video player. When
YouTube renames one of the elements involved, the video stops filling the window, or the rest of the
page shows around it.

1. Run the live tests against YouTube. A failure there tells you it is the markup and not your Mac.
2. Build with `./scripts/bundle.sh debug`, open a video, and attach Safari's Web Inspector.
3. Find what has become of the elements named at the top of `YouTube.swift`: `ytd-app`, the
   whole page; `ytd-watch-flexy`, the watch page; `#movie_player`, the video player; and
   `ytd-popup-container`, which holds YouTube's dialogs.
4. Change the stylesheet in `YouTube.swift`. The live tests name the same elements in
   `Tests/PipsqueakTests/LiveYouTubeTests.swift`, so change them there too.
5. Run the live tests again.

Full screen is another matter. `FullScreenPage.swift` names nothing of YouTube's: it stands in for
the standard Fullscreen API, as far as YouTube's player uses it. If the player's full-screen button
stops working, the live tests say so, and what to find out is which part of the API the player has
started to use.

A Move leans on the page too, in Chrome. The Extension names YouTube's players in one file,
`extension/youtube-player.js`: `#movie_player`, the player of the watch page and of YouTube's own
small player in the corner; `#shorts-player`, a Short's; and `#c4-player`, the one a channel's home
page plays its trailer in. It asks the one on show for its video, its time and its playlist, and
whether it has ended or an ad plays (the player's `ad-showing` class), and pauses it.

Of Netflix's page it needs less, in `extension/netflix-player.js`: the address, `/watch/<id>` with or
without a country before it and with nothing after the ID, and the largest video element on the page,
which it asks for its time and whether it has ended, and pauses. What marks an ad or a live event
there is not known yet, so a Move sends the time it reads in both. Whoever finds the mark has the file
answer with no time for either, and takes the warning out of the README.

When a Move shows `none` where a video plays, or leaves the video playing in the tab, the Service's
file is the one to fix. No test runs either against the real page: try a Move by hand, as under
[Trying the Extension](#trying-the-extension).

## Trying Netflix

Netflix plays for its members alone, so no test signs in to it, and a change on its side is found by
someone using it. Try what follows by hand, with an account of yours, before a release that changes
`Netflix.swift`, `PipsqueakLink.swift`, `PlayerWebView.swift`, `PlayerWindowController.swift`,
`FullScreenPage.swift`, `MainMenu.swift`, or anything else that acts on the page:

- **Choosing a service.** Switch between YouTube and Netflix from the name on the control bar, then
  from the menu under the icon in the menu bar, with another app in front. Each time, type without
  clicking: the keys reach the page. Then Back returns to what was showing.
- **The sign-in, and what Pipsqueak opens on.** Sign in to Netflix, quit, and open Pipsqueak again: it
  opens on Netflix, and you are still signed in.
- **The shortcut, and Netflix's own keys.** Play a title. ⇧⌘M switches to the mini player and back,
  and the sound stays as it was; M alone mutes.
- **The mini player.** At its default size, the video fills the window, and Netflix's controls show
  over it and can be used.
- **Full screen.** Netflix's full-screen button gives the video the whole window, and Esc brings it
  back.
- **A Move while Netflix plays.** Move a YouTube video from the Browser: it plays in the mini player
  and fills it, and Back returns to Netflix. This one needs the Extension, as under
  [Trying the Extension](#trying-the-extension), where the Moves of Netflix titles are too.
- **Links to titles.** Point the `pipsqueak` scheme at the copy you built, as under
  [Trying the Extension](#trying-the-extension), and open a link with a start time from Terminal:

      open 'pipsqueak://open?url=https%3A%2F%2Fwww.netflix.com%2Fwatch%2F80077368%3Ft%3D600'

  The episode starts at 10:00, in the mini player. Then open links to titles' own pages, this one to a
  series and one to a film, with the film's ID in place of the series': each plays.

      open 'pipsqueak://open?url=https%3A%2F%2Fwww.netflix.com%2Ftitle%2F80057281'

- **A title while YouTube shows.** Open one of those links with a YouTube video in the player: the
  title plays in the mini player, and Back returns to YouTube.
- **A link before Netflix is ready for it.** Open one while signed out of Netflix in Pipsqueak, and
  see where Netflix leads once you have signed in. Open another while Netflix asks for a profile, and
  see where it leads once you have chosen one.

A screenshot or a recording of a title comes out black, as its video is protected. Say in the pull
request what you saw instead.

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
sign-ins and the window's positions are as they were, and the player opens on the service it last
showed.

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

If you added the Extension, choose Install Browser Extension… from the copy you use once you are
done. Opening, 9.9.9 put its own Extension in the folder the browser loads, at version 9.9.9, and
no release will ever be newer than that: Pipsqueak never puts an older Extension in place of a
newer one, so every release from then on would leave 9.9.9 there. Install Browser Extension… puts
its copy's Extension there whatever the version it finds.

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
will ever be newer than. Put your own copy back in Applications when you are done, and choose
Install Browser Extension… from it, as above.

## Trying the Extension

No test reaches what happens between the Extension's button and the player: Chrome's prompt, macOS
opening Pipsqueak for a link, and YouTube's and Netflix's pages as they are in Chrome. Try what
follows by hand before a release that changes the Extension, `BrowserExtension.swift`,
`PipsqueakLink.swift`, `YouTube.swift`, `Netflix.swift`, or how the app receives a link or shows a
video that arrives.

macOS learns that a copy of Pipsqueak claims the `pipsqueak` scheme when the copy is opened or
registered, and gives a link to one copy among those that claim it, which need not be the one you
just built: a copy in Applications gets the links even while a build is running. Quit the copy you
use, then build the app, take the claim from the copy in Applications, which leaves the app itself as
it is, and register the build:

    ./scripts/bundle.sh debug
    lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
    "$lsregister" -u /Applications/Pipsqueak.app
    "$lsregister" -f build/Pipsqueak.app
    "$lsregister" -dump | grep -i pipsqueak

The dump lists every copy of Pipsqueak that macOS knows of, each by its path, with a line of
claimed schemes that holds `pipsqueak:` under each copy that claims it. To see which one gets the
links, send one that names no video, which every copy ignores:

    open 'pipsqueak://open?url=https%3A%2F%2Fexample.com'

About, under the icon in the menu bar, gives the commit of the copy that opened. Until you are done,
leave the copy in Applications closed: opening it gives it the links back, and puts its own Extension
in place of the build's where its own is newer.

When you are done, quit the build, register the copy you use, with `-f` as above, and open it.
Registering it is not enough: until it is opened, the dump has `launch-disabled` among its flags, and
the links go to another build where macOS knows of one.

Then add the Extension from the copy you built, with Install Browser Extension…, as the README's
[Add the Extension](README.md#add-the-extension) tells, and try each of these:

- **Install Browser Extension….** The window gives the folder's path. Copy Path, then ⌘⇧G in the
  dialog Load unpacked opens, finds the folder, and so does dragging it in from Show in Finder. The
  Extension's card on the extensions page then says it is loaded from
  `~/Library/Application Support/Pipsqueak/Extension`.
- **An update reaching the Extension.** Quit Pipsqueak, change `version` in the folder's
  `manifest.json` to `0.0.1`, and bring a browser window to the front: the card shows 0.0.1, which
  the Extension reloaded itself to. Open the copy you built: it puts its own Extension, of the
  version in the repository, in place of the older one, and leaves a line under the category
  `extension` of the app's log. Bring a browser window to the front again, and the card shows that
  version. A release's Extension carries the release's version, so every release's is newer than
  the last.
- **The first prompt.** In a Chrome profile that has never opened Pipsqueak, a new one for
  instance, the first Move asks Open Pipsqueak?, and names
  `chrome-extension://oalldedibgblhlgcleimgmclipjookgg` rather than the Extension. Tick Always
  allow: the next Move, and Open link in Pipsqueak, go straight through. Reload the Extension on
  the extensions page, and it still does not ask.
- **Pipsqueak quit.** Quit Pipsqueak and make a Move: Pipsqueak opens on the video, in the mini
  player, at the second the tab was at, with no home page first. Open a Pipsqueak link from
  Terminal too, once with Pipsqueak quit and once with it open in browser mode:

      open 'pipsqueak://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3Daqz-KE-bpKQ%26t%3D90s'

  Big Buck Bunny plays from 1:30 in the mini player. Where Pipsqueak was open, the back arrow
  returns to what it showed before.
- **YouTube's corner player.** On a watch page, press I to send the video to YouTube's own small
  player in the corner, then go to YouTube's home page: a Move takes that video. Close the corner
  player, and a Move on the home page shows `none`.
- **A Short, and a live stream.** A Short moves and fills the mini player, on its watch page. A live
  stream arrives at the live point.
- **A link off YouTube.** On a page that is not YouTube's, an issue here that links a video for
  instance, right-click a link to a YouTube video: Open link in Pipsqueak plays it from the start.
  The item is not there on a link to a site that is neither YouTube nor Netflix, nor on YouTube's links
  that are not videos, such as a channel's, or a watch link that names none, like
  `https://www.youtube.com/watch?pv=1`.
- **⌥⇧P** makes a Move, as a click does.
- **No video.** On a YouTube page where no video plays, and on a page of neither YouTube's nor
  Netflix's, a click shows `none` on the button for three seconds, and nothing else happens. A Move
  that works within those three seconds, in the same tab, takes `none` away.
- **Two quick clicks.** A double click on the button opens Pipsqueak once, and so does ⌥⇧P held
  down: the Extension ignores a click in a tab for a second after a Move there.
- **Off and on again.** Quit the browser and open it again, and turn the Extension off and on again
  on the extensions page: each time a Move still works, and Open link in Pipsqueak is still on a
  YouTube video link. The button is never greyed out: Chrome draws the button of an extension that
  holds activeTab as live on every page.
- **A channel's trailer.** Signed out of YouTube, open a channel's home page that plays a trailer,
  `https://www.youtube.com/@veritasium` for instance: a Move takes the trailer.
- **A video that has ended.** Let a video play to its end, then make a Move: it plays from the
  start in the mini player, not on YouTube's end screen.
- **An ad.** Make a Move while an ad plays before a video, as one often does on a popular music
  video when signed out: the video, not the ad, moves, and plays from its start.
- **A playlist.** Move a video that plays in a playlist: when it ends in the mini player, the
  playlist's next video follows.
- **Full screen.** Put Chrome in full screen, with ⌃⌘F, and make a Move: the mini player shows over
  it, and Chrome stays in its own Space.
- **An ignored link.** Watch the app's log of links in one Terminal window, and open a link it
  should ignore in another:

      log stream --predicate 'subsystem == "io.baconbit.pipsqueak" AND category == "links"'

      open 'pipsqueak://open?url=https%3A%2F%2Fexample.com'

  The player stays as it was, and the log gets a line under the category `links`: Ignored a link
  that names no video of a Service, with the link itself shown as `<private>`.

These take a Netflix account, signed in both in the browser and in Pipsqueak:

- **A Netflix title.** Move a film, and an episode of a series, by the button and by ⌥⇧P, with
  Pipsqueak open and with it quit. The title pauses in the tab, where Netflix's controls show it
  paused, and plays in the mini player from the same second.
- **A title still loading, and one that has ended.** Click while Netflix loads a title you are partway
  through. Until the page shows its video, the button shows `none`, and another click a moment later
  works. The title then goes on from the place Netflix saved, and does not start over. Let a title play
  to its end, then make a Move: it plays from the start.
- **A preview.** On Netflix's browse page, while a preview plays, a click shows `none`.
- **An ad on Netflix, and a live event.** Make a Move during an ad, on a plan that has them, and of a
  live event, when there is one. The README says that a Move may be off in both, as nobody has tried
  either: say in the pull request what you saw.
- **Links to Netflix.** Open link in Pipsqueak is there on links to `/watch/`, `/title/` and
  `/us/title/`, and not on Netflix's other links.

## Conventions

- **No dependencies.** Pipsqueak is built on what comes with macOS alone: AppKit and WebKit, and
  for the updater Foundation's networking, CryptoKit, the Security framework, and tools every Mac
  has, `ditto` and `open` among them. The Extension is plain JavaScript that the browser loads as
  it is, with no build step. If a change seems to need a package, raise it in an issue first.
- **A Service's markup and addresses stay in its own file.** No selector, element name or address
  of YouTube's belongs anywhere in `Sources` but `YouTube.swift`, and no address of Netflix's but in
  `Netflix.swift`. In `extension`, a selector or an element name of a Service's page belongs in the
  module for that page alone, `youtube-player.js` or `netflix-player.js`.
- **Netflix's pages stay as Netflix made them.** Its terms of use forbid altering or obscuring its
  interface, so Netflix has no CSS for the mini player, which hides and restyles nothing there. In
  full screen, which Netflix's own button asks for, the stand-in in `FullScreenPage.swift` shows the
  element it is given and nothing else, as a browser does. A Move reads the page's address and its
  video element, pauses that element, and does so only on a click. It leaves alone Netflix's own
  player object, which Netflix does not document.
- **Comments say why.** The code says what it does; a comment is for what the code cannot say, such
  as the reason for a workaround.
- **Tests come with the change.** They use Swift Testing, and each is named for the behaviour it
  checks, like `eachModeComesBackToTheFrameItWasLeftIn`. A new shortcut goes in `MainMenu.swift` and
  gets a case in `MainMenuTests.swift`, and one in `ShortcutTests.swift` for whether it comes before
  the page. The Extension's tests use Node's own test runner, and are
  named the same way, like `a Move carries on from the whole second it was in`.
- **A Pipsqueak link keeps its meaning.** Bookmarklets, Shortcuts and scripts build
  `pipsqueak://open?url=<address>` themselves, and cannot be told of a change. A later version may let
  more through, but a link that gets through keeps the meaning it had: see
  `docs/adr/0001-pipsqueak-links-not-native-messaging.md`. `PipsqueakLink.swift` decides which links
  are read, and each Service's own file which addresses are its videos. The Extension hands a
  right-clicked address on as it is. For a Move, though, `extension/netflix-player.js` says which
  address plays a title, by the same country and ID as `Netflix.swift`: change both together. Where
  only the app takes more, a Move from such a page shows `none`. Where only the Extension takes another
  ID, a Move pauses the tab, and Pipsqueak ignores its link.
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
  acts on the page. If you touched the Extension, make sure `node --test` passes in `extension`, and
  try what you changed under [Trying the Extension](#trying-the-extension).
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

The release tooling and the Extension's tests are the two places the repository uses Node. The
`package.json` at the root pins semantic-release for the release workflow, and none of it goes into
the app.

A release carries the Extension inside the app, and `scripts/bundle.sh` writes the release's
version into its `manifest.json`, in place of the one in the repository. That is what brings it to
the people who added it: a newer Pipsqueak puts its Extension in place of the one a browser loads
only when its own is newer, and the Extension reloads itself only when its version changed. So the
version in `extension/manifest.json` is only that of a build of your own, and stays below that of
every release that carries the Extension, from 0.5.0 on: a build of your own that carried a version
above a release's would keep that release's Extension from replacing its own. `scripts/package.sh` reads the Extension's version back before it zips the app, and
stops where it is not the release's.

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
