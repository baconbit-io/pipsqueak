<h1 align="center">Pipsqueak</h1>

<p align="center">
  <strong>YouTube in a small window that floats above everything else on your Mac.</strong><br>
  A Picture-in-Picture player that you can also browse YouTube in.
</p>

<p align="center">
  <img src="docs/screenshots/mini-player-controls.png" width="526" alt="Pipsqueak's mini player: a video fills a small window with rounded corners, a translucent control bar across its top and YouTube's own controls along the bottom">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-000000?logo=apple&logoColor=white" alt="macOS 26 or later">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT License"></a>
</p>

Keep a video in the corner of your screen while you work. Pipsqueak is one small window with no
title bar, no Dock icon and no menus, only a small icon in the menu bar. Browse YouTube in it, pick
a video, press ⇧⌘M, and the window becomes the video and nothing else.

- **Always on top.** It stays above your other apps on every Space, an app in full screen included.
- **A browser and a mini player in one window.** ⇧⌘M switches between them, and each remembers its
  own size and place.
- **Nothing in the way.** In the mini player the control bar shows while the pointer moves over the
  window and fades once it rests.
- **Full screen that stays put.** YouTube's full-screen button gives the video the whole window, not
  the whole display.
- **The real YouTube.** Not an embed: sign in once and your subscriptions, playlists and history are
  there, along with YouTube's own keyboard shortcuts.
- **One click is enough.** A click on the player acts at once, even while you are working in another
  app.
- **Stays on YouTube.** A link that leads anywhere else opens in your default browser.
- **Small enough to read.** Fewer than thirty short Swift files on what comes with macOS, with no
  dependencies. It has no server, and all it sends anywhere itself is a
  [check for a new version](#updates), which you can switch off, and the download of that version
  when you ask for it; your sign-in is kept on your Mac, as it would be in a browser.

## Two modes

| Browser | Mini player |
| :---: | :---: |
| <img src="docs/screenshots/browser.png" width="440" alt="Browser mode: YouTube's page for a video, with Pipsqueak's slim control bar above it"> | <img src="docs/screenshots/mini-player.png" width="230" alt="Mini player: the same video fills the whole window, with no controls showing"> |
| YouTube with a slim control bar above it.<br>Search, sign in, pick a video. | The video fills the window.<br>The bar comes back when the pointer moves. |

<sub>The video in the screenshots is [Big Buck Bunny](https://peach.blender.org/), © 2008 Blender
Foundation, shown under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/).</sub>

## Install

Download `Pipsqueak-<version>.zip` from the
[latest release](https://github.com/baconbit-io/pipsqueak/releases/latest), open it, and move
Pipsqueak to your Applications folder. It needs macOS 26 or later, on Apple silicon or Intel.

Pipsqueak is not notarized by Apple, so the first time you open it macOS stops it, saying Apple
could not verify it is free of malware. Click Done, open System Settings › Privacy & Security, and
near the bottom click Open Anyway beside the line about Pipsqueak. macOS asks this once for each
copy you download.

One download is all it takes. From then on Pipsqueak [updates itself](#updates): it tells you when
a newer version is out, and installs it when you say so. The new version takes the place of the old
one, keeps your sign-in and window positions, and opens with no warning from macOS and no Open
Anyway.

Where Pipsqueak [cannot replace itself](#where-pipsqueak-cannot-update-itself), as when it is
opened from where it was unzipped and not from Applications, it tells you of the newer version all
the same, and offers the release's page. Updating is then the download again, and Open Anyway once
more.

Only a version that has the updater can update itself. Version 0.2.0 and those before it have none,
and never check: from one of them, updating is the download once more.

### Build it yourself

Building Pipsqueak takes well under a minute. It needs macOS 26 or later and the Swift 6 toolchain
that comes with Xcode.

    git clone https://github.com/baconbit-io/pipsqueak.git
    cd pipsqueak
    ./scripts/bundle.sh
    open build/Pipsqueak.app

With [just](https://just.systems) installed, `just` does the last two steps, and replaces any copy
that is running, wherever it was opened from.

Move `build/Pipsqueak.app` to `/Applications` to keep it. The bundle is signed for this Mac only.
Pipsqueak never replaces a copy you built with a release, and such a copy does not check for one
when it opens: to update it, build it again.

Run the bundle, not `swift run`: the bundle's `Info.plist` is what makes Pipsqueak an agent app and
gives it the identifier under which the YouTube sign-in and the window positions are kept.

## Using it

The window remembers a size and a place for each of its two modes. The first time, the browser
opens in the middle of the screen and the mini player in the bottom-right corner.

In the mini player the control bar shows while the pointer moves over the window, and fades once the
pointer rests on the video or leaves.

| To | Do |
| --- | --- |
| Switch modes | the button at the right end of the bar, or ⇧⌘M |
| Give the video the whole window | YouTube's full-screen button or F; the same again, or Esc, to go back |
| Move the window | drag the bar |
| Resize it | drag an edge or a corner |
| Go back or forward | the arrows on the bar, ⌘[ and ⌘], or a two-finger swipe |
| Reload | ⌘R |
| Close, which quits | the ✕ on the bar, ⌘W or ⌘Q |
| See which version you have | About Pipsqueak, under the icon in the menu bar |
| Check for a newer version | Check for Updates…, under the icon in the menu bar |
| Install a newer version | Install and Relaunch, in the window that tells you of it |

The mouse in the menu bar is Pipsqueak's icon. Under it, About Pipsqueak gives the version and, in
brackets, the commit it was built from: quote both in a bug report. Check for Updates… asks GitHub
whether a newer version is out, and answers in a window of its own, which is also where a newer
version is installed from: see [Updates](#updates). Settings…, or ⌘,, opens the settings, of which
there is one: whether Pipsqueak checks for updates when it opens. Quit Pipsqueak quits, from
whichever app you are in. While About, Settings or the update window is the window in front, ⌘W
closes it alone.

Where the keyboard layout types [ and ] only with Option held, macOS gives ⌘[ and ⌘] to other
keys. On Canadian – CSA they are ⌘^ and ⌘ç, the two keys to the right of P.

The shortcuts, and YouTube's own keys such as Space, act while the player is the window you last
clicked. Links that leave YouTube open in your default browser.

Full screen is the window, not the display: the video fills the window where it is, at the size it
is, in either mode. While it does, the control bar shows and fades as in the mini player.

## Updates

Pipsqueak asks GitHub whether a newer version is out: when it opens, and whenever you choose Check
for Updates… under the icon in the menu bar. When there is one, it offers to install it. It
installs nothing until you say so.

When it opens, the player comes first and the check after it. You hear of the check only when there
is a newer version: a small window names it, and the version you have. Install and Relaunch
[installs it](#installing-an-update). Release Notes opens the release's page in your default
browser, where you can read what changed, and leaves the window open. Later closes the window, and
Pipsqueak tells you again the next time it checks. Once such a check has had its answer, Pipsqueak
does not check by itself again for a day, however often you open it. A check that fails, as when
you are offline, shows nothing, and Pipsqueak tries again the next time it opens.

Check for Updates… always answers, in the same window, whatever the setting and however lately
Pipsqueak checked: a newer version is out, you have the latest, or, in a sentence, why it could not
tell. Chosen while a check or an update is under way, it brings that window forward.

### Installing an update

Install and Relaunch downloads the new version, checks the download, puts it in place of the
version you have, and has Pipsqueak quit and open again as the new one. The window says that it is
downloading, then that it is installing. Your YouTube sign-in and each mode's window position are
as you left them.

The player opens as on any start, at YouTube's home page: the video you were watching is not taken
up again. Choose Later to finish it first.

To call an update off, close the window while it is downloading or installing. Unless the new
version is in place already, nothing is installed. Closing the player quits Pipsqueak, as it always
does: what is left on your Mac is a whole Pipsqueak, the version you had or the new one, never a
part of each.

An update that fails says what failed, in a sentence, and leaves the version you have as it was,
still running. Open Release Page then opens the release's page, to update by hand. There are two
exceptions. Where the new version is in place and Pipsqueak could not open again by itself, the
window says so, and what is running is the old version until you quit it and open it again. Should
Pipsqueak quit and not come back, open it yourself: it is the new version. And on a disk in an
older format than APFS, macOS moves the version you have aside before it puts the new one in. Should
that fail halfway, Pipsqueak puts your version back where it was. Where it cannot, the window says
where your version is now. Should you have closed the window by then, it opens again to say either
of these.

### Where Pipsqueak cannot update itself

There are places Pipsqueak cannot replace itself from, and copies it will not replace. There, the
window names the new version all the same, says why Pipsqueak cannot install it, and offers Open
Release Page in place of Install and Relaunch. Update by hand from that page, as under
[Install](#install).

- **Opened from where it was unzipped.** Until a downloaded app is moved, macOS runs it from a
  read-only copy of its own making. Move Pipsqueak to Applications and open it from there.
- **In a folder your account may not change.** Pipsqueak has to change both the app and the folder
  it is in, as an administrator's account can in Applications. It never asks for an administrator's
  password.
- **A copy you built yourself.** Pipsqueak never replaces a build of your own with a release. Such
  a copy does not check when it opens either. Check for Updates… works in it all the same.
- **A release whose download cannot be checked.** Pipsqueak installs a release only where GitHub
  lists its zip with a SHA-256 digest to check the download against.

### What Pipsqueak checks, and what that proves

An update does not pass through Gatekeeper, the part of macOS that stops a copy you download the
first time you open it. What Pipsqueak checks itself is all that is checked. It installs nothing
that fails any of this:

- The download is the file GitHub lists for the release: its SHA-256 is the one in GitHub's answer.
  Nothing is unpacked before the two match.
- What is in it is Pipsqueak and nothing else: one app, by Pipsqueak's name and its identifier.
- It is the version you were told of, and that version is newer than the one you have.
- Its code signature is intact: nothing in the app has changed since it was signed.
- Your Mac can open it: the app says which macOS it needs, and yours is that one or a later one.

This proves that what is installed is the file GitHub lists for that release, whole. It does not
prove who made the release. The digest comes from GitHub in the same answer as the address of the
download: it shows the download to be the file GitHub lists, and says nothing of who put it there.
The signature names no one: Pipsqueak is signed ad hoc, with no certificate, so an intact signature
says that the app is whole, not whose it is. And Apple has looked at none of it: no version of
Pipsqueak is notarized.

What you trust, then, is HTTPS, and whoever can publish a release in Pipsqueak's repository on
GitHub. It is what you trust when you download a release yourself.

### What Pipsqueak sends

The check, and the download of a version you have it install, are all that Pipsqueak sends anywhere
itself. Each check is a single request to GitHub, where the releases are. Over HTTPS, it asks for

    https://api.github.com/repos/baconbit-io/pipsqueak/releases/latest

which is the same address for everyone. With it go the app's name and its version, as
`Pipsqueak/0.2.0`. The request carries no cookie, no account and no identifier of you or of your
Mac. It gives `en` for a language, whichever languages you read, and says nothing of your version
of macOS. GitHub also sees the IP address the request comes from, as any site you visit does.

The check has a connection of its own, apart from the player's: nothing of your YouTube sign-in
goes with it, and it keeps no cookie and no copy of GitHub's answer. On your Mac, Pipsqueak notes
when it last checked by itself and had an answer, to leave a day before the next.

The download is made only once you click Install and Relaunch. It asks for the release's zip at
the address GitHub's answer gives for it, and follows wherever GitHub sends it on from there. It
goes over the same connection as the check, and carries what the check carries and no more.

### Switching the check off

Choose Settings… under the icon in the menu bar. There is one setting, Check for updates when
Pipsqueak opens: clear its box, and Pipsqueak asks GitHub only when you choose Check for Updates….
The box is ticked until you clear it, so a copy you have just installed checks the first time it
opens. It stays as you left it from one version to the next.

## How the mini player works

Pipsqueak shows the real YouTube watch page. For the mini player it puts a class on the page's root
element, and a stylesheet it adds to every page then hides everything but the video player and pins
the player to the window.

Everything Pipsqueak knows about YouTube's markup is in
[`Sources/Pipsqueak/MiniPlayerPage.swift`](Sources/Pipsqueak/MiniPlayerPage.swift). When YouTube
changes its page and the mini player stops filling the window, that is the file to fix. This checks
it against the live site:

    PIPSQUEAK_LIVE=1 swift test --filter LiveYouTube

and `./scripts/bundle.sh debug` builds an app that Safari's Web Inspector can attach to, to look at
the page. `swift test` on its own runs the tests that need no network.

## How full screen works

WebKit's own full screen takes the video out of the window and over the whole display, so it stays
switched off. In its place
[`Sources/Pipsqueak/FullScreenPage.swift`](Sources/Pipsqueak/FullScreenPage.swift) gives every page
a stand-in for the standard Fullscreen API: the element a page puts in full screen fills the page,
the page is told that the screen is the size of the window, and the window gives the page all of its
room.

The stand-in knows nothing of YouTube's markup, but it goes only as far as YouTube's player uses the
API. If the player's full-screen button stops working, the live check above says so.

## Limits

- It is a browser of its own, apart from the one you use: it has its own YouTube sign-in and blocks
  no ads.
- The mini player fills the window on watch pages. Shorts and every other page show as they are.
- Full screen never covers the display. For that, make the window as large as the display.
- A mode's window position is saved when you switch modes and when you quit, so a force-quit loses
  the last move.

## Contributing

Bug reports and pull requests are welcome. Pipsqueak leans on YouTube's markup, which changes
without notice, so the fix that helps most is often a few lines in one file.
[CONTRIBUTING.md](CONTRIBUTING.md) has the set-up, the tests and where things are.

## License

Pipsqueak is released under the [MIT License](LICENSE).

It is an independent project, not affiliated with or endorsed by YouTube or Google. YouTube is a
trademark of Google LLC.
