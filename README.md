<p align="center">
  <img src="docs/app-icon.png" width="128" height="128" alt="Pipsqueak's icon: a mouse seen from the side, whose head is a red play button, with two round orange ears">
</p>

<h1 align="center">Pipsqueak</h1>

<p align="center">
  <strong>YouTube and Netflix in a small window that floats above everything else on your Mac.</strong><br>
  A Picture-in-Picture player that you can also browse them in.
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
title bar, no Dock icon and no menus, only a small icon in the menu bar. Browse YouTube or Netflix in
it, pick a video, press ⇧⌘M, and the window becomes the video and nothing else.

- **Always on top.** It stays above your other apps on every Space, an app in full screen included.
- **A browser and a mini player in one window.** ⇧⌘M switches between them, and each remembers its
  own size and place.
- **Nothing in the way.** In the mini player the control bar shows while the pointer moves over the
  window and fades once it rests.
- **Full screen that stays put.** YouTube's full-screen button, or Netflix's, gives the video the
  whole window, not the whole display.
- **The real YouTube and the real Netflix.** Not an embed: sign in once to each, and what you follow,
  your lists and your history are there, along with each one's own controls and keyboard shortcuts.
- **One click is enough.** A click on the player acts at once, even while you are working in another
  app.
- **Stays on the service you chose.** A link that leads anywhere else opens in your default browser.
- **Small enough to read.** About thirty short Swift files on what comes with macOS, with no
  dependencies. It has no server, and all it sends anywhere itself is a
  [check for a new version](#updates), which you can switch off, and the download of that version
  when you ask for it; your sign-in is kept on your Mac, as it would be in a browser.

## Two modes

| Browser | Mini player |
| :---: | :---: |
| <img src="docs/screenshots/browser.png" width="440" alt="Browser mode: YouTube's page for a video, with Pipsqueak's slim control bar above it"> | <img src="docs/screenshots/mini-player.png" width="230" alt="Mini player: the same video fills the whole window, with no controls showing"> |
| YouTube or Netflix with a slim control bar above it.<br>Search, sign in, pick a video. | The video fills the window.<br>The bar comes back when the pointer moves. |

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

One download is all it takes: from then on Pipsqueak [updates itself](#updates), with no warning
from macOS and no Open Anyway. Version 0.2.0 and those before it have no updater: from one of them,
download the latest release once more.

### Build it yourself

Building Pipsqueak takes well under a minute. It needs macOS 26 or later and the Swift 6 toolchain
that comes with Xcode.

    git clone https://github.com/baconbit-io/pipsqueak.git
    cd pipsqueak
    ./scripts/bundle.sh
    open build/Pipsqueak.app

With [just](https://just.systems) installed, `just` does the last two steps, and replaces any copy
that is running, wherever it was opened from.

Move `build/Pipsqueak.app` to `/Applications` to keep it. The bundle is signed for this Mac only,
and never updates itself: to update it, build it again.

Run the bundle, not `swift run`: the bundle's `Info.plist` is what makes Pipsqueak an agent app and
gives it the identifier under which your sign-ins and the window positions are kept.

## Using it

The window remembers a size and a place for each of its two modes. The first time, the browser
opens in the middle of the screen and the mini player in the bottom-right corner.

In the mini player the control bar shows while the pointer moves over the window, and fades once the
pointer rests on the video or leaves.

| To | Do |
| --- | --- |
| Switch modes | the button at the right end of the bar, or ⇧⌘M |
| Choose YouTube or Netflix | the name on the bar in browser mode, or its name under the icon in the menu bar |
| Go to the service's home page | the house on the bar, or ⇧⌘H |
| Give the video the whole window | the full-screen button of YouTube's player or Netflix's, or F on YouTube; the same again, or Esc, to go back |
| Move the window | drag the bar |
| Resize it | drag an edge or a corner |
| Go back or forward | the arrows on the bar, ⌘[ and ⌘], or a two-finger swipe |
| Reload | ⌘R |
| Close, which quits | the ✕ on the bar, ⌘W or ⌘Q |
| See which version you have | About Pipsqueak, under the icon in the menu bar |
| Check for a newer version | Check for Updates…, under the icon in the menu bar |
| Install a newer version | Install and Relaunch, in the window that tells you of it |
| Add the Extension to your browser | Install Browser Extension…, under the icon in the menu bar |

Pipsqueak opens on the home page of the service it last showed, however you came to it. The first
time, that is YouTube.

To choose a service, click the mouse in the menu bar, Pipsqueak's icon,
and then YouTube or Netflix: a tick marks the one on show. Pipsqueak comes forward on that service's
home page, in browser mode, with the keyboard in the page, from whichever app you are in. The page
takes the place of whatever was showing, without asking, and the back arrow, or ⌘[, returns to it.
Choosing the service already on show goes to its home page, and so does the house on the bar, in
either mode. Netflix takes an account of your own: sign in to it once, in Pipsqueak.

In browser mode the control bar offers the same choice. Between the arrows and the page's title it
has the name of the service on show, with a small down arrow: click it, and choose from the list. The
name is off the bar in the mini player and in full screen, where the bar lies over the video.

Under the icon in the menu bar, About Pipsqueak gives the version and, in brackets, the commit it was
built from: quote both in a bug report. Check for Updates… is under [Updates](#updates), and Install
Browser Extension… under [Add the Extension](#add-the-extension). Settings…, or ⌘,, has one setting:
whether Pipsqueak checks for updates when it opens. Quit Pipsqueak quits, from whichever app you are
in. While About, Settings, the update window or the Extension's window is the window in front, ⌘W
closes it alone.

Where the keyboard layout types [ and ] only with Option held, macOS gives ⌘[ and ⌘] to other
keys. On Canadian – CSA they are ⌘^ and ⌘ç, the two keys to the right of P.

The shortcuts, and the service's own keys such as Space, act while the player is the window you last
clicked, or once you have chosen a service. A link that leaves the service on show opens in your
default browser. One from YouTube to Netflix does too, so a click never puts another service in the
place of your video. A link to a mail address opens your mail app, and one to any other app does
nothing.

Full screen is the window, not the display: the video fills the window where it is, at the size it
is, in either mode. While it does, the control bar shows and fades as in the mini player.

## Move to Pipsqueak

The Extension, for Chrome, Brave or Edge, takes the YouTube video or the Netflix title playing in a
tab into Pipsqueak. It needs Pipsqueak 0.4.0 or later, and a version later than 0.5.0 for Netflix.

On a page where one plays, click Move to Pipsqueak, the mouse in the browser's toolbar, or press
⌥⇧P. The video pauses in the tab and carries on in the mini player from the same second: that is a
Move. It plays when it arrives, even if you had paused it, and plays again from the start if it had
ended. The tab stays open on its page.

**On YouTube,** a Move brings the video's playlist along. It works on a watch page, on YouTube's own
small player in the corner while you browse its home page or its search, and on a Short, which fills
the mini player like any other video. A live stream arrives at the live point.

**On Netflix,** a Move works on the page that plays a title, and not on the previews that play while
you browse. Sign in to Netflix in Pipsqueak first: until you do, Netflix shows its page about the
title there, and not the title. The title plays in the profile chosen in Pipsqueak, whichever one the
tab is in. While Netflix loads a title, the button shows `none` until the video is on the page: click
again a moment later. From then until the title starts, a click leaves it to Netflix where the title
goes on from. A Move may be off during an ad, whose time may be taken for the title's, and on a live
event, which may not arrive at the live point: nobody has tried either yet.

If Pipsqueak is not running, the click opens it on the video, with no home page first, whichever
service it last showed. If it is, the video takes the place of whatever was showing, without asking,
and the back arrow, or ⌘[, returns to it. In browser mode Pipsqueak switches to the mini player, and
each mode keeps its own size and place. macOS brings Pipsqueak forward, and a browser in full screen
stays where it is, with the mini player over it. To find something else to watch from there, click the
house on the bar: it goes to the service's home page, in browser mode.

Right-click a link to a YouTube video or a Netflix title, on any site, and choose Open link in
Pipsqueak to play it in the mini player, from the time the link gives. Where it gives none, a YouTube
video plays from the start, and Netflix decides where a title does. The item goes by the look of a
link, so it can show on one that names no video or title after all, which Pipsqueak then ignores.

Where neither a YouTube video nor a Netflix title plays, the button shows `none` for three seconds.

The Extension asks for no access to your sites. It reads the tab you click in, when you click, and
hands the video to Pipsqueak on your Mac through a [Pipsqueak link](#pipsqueak-links): it sends
nothing over the network. On Netflix's page it reads the address and how far the title has played,
pauses it, and changes nothing else. Pipsqueak keeps sign-ins of its own, apart from the browser's: a
YouTube video that needs you signed in shows YouTube's sign-in in Pipsqueak, and YouTube may play an
ad there before the video.

### Add the Extension

The Extension is in no browser's store. It comes inside Pipsqueak, from 0.5.0 on, and the browser
loads it from a folder Pipsqueak keeps:

1. Choose Install Browser Extension… under the icon in the menu bar. Pipsqueak puts the Extension in
   `~/Library/Application Support/Pipsqueak/Extension`, and a window shows the steps that follow.
2. Open the browser's extensions page: `chrome://extensions`, `brave://extensions` or
   `edge://extensions`.
3. Switch on Developer mode.
4. Click Load unpacked, press ⌘⇧G, paste the folder's path, press Return, and click Select. Copy
   Path, in Pipsqueak's window, puts the path on the clipboard: Finder hides the Library folder, so
   the dialog does not show the way there by itself. Show in Finder opens the folder, to drag into
   the dialog in place of its path.
5. To keep the button in the toolbar, pin it from the Extensions menu, the puzzle piece. ⌥⇧P and
   the right-click item work without it.

The browser loads the Extension from that folder each time it starts, so leave the folder where it
is. Install Browser Extension… puts the Extension there afresh each time you choose it, which mends
a folder that was changed or removed. If you loaded the Extension from a clone of this repository,
as before 0.5.0, load it from Pipsqueak's folder: it takes the clone's place, with the same ID.

**Updates.** Pipsqueak keeps the Extension up to date. The first time a newer Pipsqueak opens, after
Install and Relaunch or once you put it in place yourself, it puts its own Extension in the folder,
in place of the older one. The Extension looks in its folder whenever a window of the browser comes
to the front, and reloads itself when it finds another version there: by the time you are back in
the browser, it is the new one. It never reloads in the middle of a Move. Pipsqueak never puts an
older Extension in place of a newer one, and touches no folder until Install Browser Extension…
has made it.

The first Move asks before it opens Pipsqueak. Chrome's prompt, Open Pipsqueak?, names the
Extension by its ID, `oalldedibgblhlgcleimgmclipjookgg`, rather than by its name. Tick Always allow,
and Pipsqueak opens without asking from then on. The ID is the same wherever the folder is, so
reloading the Extension, or loading it from another folder, does not ask again. Brave asks as Chrome
does. Edge may ask each time.

When Pipsqueak is not installed, or is older than 0.4.0, a Move only pauses the video in the tab,
Open link in Pipsqueak does nothing, and the Extension has no way to tell. Pipsqueak 0.4.0 and 0.5.0
play YouTube's videos, and ignore a Netflix title without a word.

**The shortcut.** ⌥⇧P does what a click does. To change it, or to set one where another extension
had ⌥⇧P first, go to `chrome://extensions/shortcuts`, or `brave://` or `edge://` in place of
`chrome://`.

**Incognito.** The Extension is off in incognito and other private windows unless you switch it on,
in its details on the extensions page. A Move from a private window is not private in Pipsqueak:
the video plays in the YouTube account Pipsqueak is signed into, or in the Netflix profile chosen
there, and goes into that account's or that profile's history.

### Pipsqueak links

The Extension reaches Pipsqueak through a link of Pipsqueak's own, which Pipsqueak 0.4.0 and later
understand. Anything else on your Mac can open one too: a bookmarklet, Shortcuts, Raycast or
Terminal.

    pipsqueak://open?url=<address>

The address is the link's one parameter, percent-encoded as JavaScript's `encodeURIComponent` encodes
it. Pipsqueak plays it in the mini player when it is a YouTube video or a Netflix title, over http or
https.

A YouTube video is on `youtube.com`, `www.youtube.com`, `m.youtube.com` or `youtu.be`:

- a watch page, `/watch?v=<id>`
- a live stream, `/live/<id>`
- a Short, `/shorts/<id>`, which Pipsqueak opens as the watch page for the same video
- `youtu.be/<id>`

The rest of the address goes along as it is, YouTube's `t=` for where to start and `list=` for a
playlist among it.

A Netflix title is on `netflix.com` or `www.netflix.com`, and takes a Pipsqueak later than 0.5.0 that
is signed in to Netflix:

- the page that plays a title, `/watch/<id>`, whose address goes along as it is
- the title's own page, `/title/<id>`, where Netflix's Share button leads, which Pipsqueak opens as
  the page that plays the title
- either one behind a country, such as `/us/title/<id>` or `/fr-en/watch/<id>`, which Pipsqueak opens
  as the same address without it

The ID is digits alone, with nothing after it in the path, not even a slash. Netflix's own `t=` says
where to start, in seconds, as in `/title/<id>?t=600`. It is all that Pipsqueak keeps of what follows
a `/title/` address, and only where it is a whole number. Without it Netflix decides where to start,
and with a link to a series, which episode to play.

Pipsqueak ignores every other link, and it changes nothing: YouTube's pages that are not a video, such
as its home page, a channel, a search or a playlist, and YouTube Music; Netflix's pages that are not a
title, such as its home page, a search, or a title opened over the page you browse, `/browse?jbv=<id>`;
other sites; and a link with anything in it besides the address. A link that Pipsqueak plays now means
the same in every later version.

From Terminal, the first of these plays Big Buck Bunny from 1:30, and the second an episode on Netflix
from 10:00:

    open 'pipsqueak://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3Daqz-KE-bpKQ%26t%3D90s'
    open 'pipsqueak://open?url=https%3A%2F%2Fwww.netflix.com%2Fwatch%2F80077368%3Ft%3D600'

In a browser without the Extension, such as Safari or Firefox, a bookmarklet opens the page's video
in Pipsqueak. Bookmark any page, and change the bookmark's address to this line:

    javascript:void(location.href='pipsqueak://open?url='+encodeURIComponent(location.href))

It hands over the page's own address, and not the second the tab is at. So a YouTube video plays from
the start, while a Netflix title may go on from where Netflix saved it. The tab goes on playing until
you pause it. The browser may ask each time before it opens Pipsqueak.

## Updates

Pipsqueak asks GitHub whether a newer version is out when it opens, at most once a day, and
whenever you choose Check for Updates… under the icon in the menu bar. When there is one, a window
offers Install and Relaunch, Release Notes and Later. Nothing is downloaded until you click Install
and Relaunch. To stop the check when Pipsqueak opens, clear its box in Settings… (⌘,).

Install and Relaunch downloads the new version, checks it, puts it in place of yours and opens it, on
the home page of the service yours last showed, with your sign-ins and window positions as you left
them. Closing the window calls the update off: you are left with one whole Pipsqueak, never part of
two. An update that fails says why, and offers the release's page. Where you added the Extension, the
new version brings its Extension up to date too, as under [Add the Extension](#add-the-extension).

**If macOS asks for your keychain password.** After an update, macOS may say that Pipsqueak wants to
use “Pipsqueak WebCrypto Master Key” in your keychain. WebKit, which shows the pages, keeps that key
there to protect the encryption keys that a site such as Netflix stores in Pipsqueak. macOS lets only
the app that made it use it, and takes each new version for another app, as Pipsqueak is signed ad
hoc. Type the password you log in to your Mac with and click Always Allow, and macOS should not ask
again until the next update. The password goes to macOS, and Pipsqueak never sees it. If you click
Deny, a site that needs the key may not work.

Where Pipsqueak cannot replace itself, it offers the release's page instead, to update by hand as
under [Install](#install): when it was opened from where it was unzipped and not from Applications,
when it is in a folder your account may not change, when you built it yourself, and when GitHub
lists the release's zip with no SHA-256 digest.

**What an update checks.** An update does not pass through Gatekeeper, so Pipsqueak's own checks are
all there is: the download's SHA-256 is the one GitHub lists for the release, the zip holds
Pipsqueak and nothing else, it is the version you were offered and newer than yours, its code
signature is intact, and your macOS can run it. That proves you got the file GitHub lists, whole. It
does not prove who made it: Pipsqueak is signed ad hoc and not notarized. What you trust is HTTPS
and whoever can publish a release here, as when you download one yourself.

**What it sends.** A check is one HTTPS request to
`https://api.github.com/repos/baconbit-io/pipsqueak/releases/latest`, on a connection apart from
the player's. It carries the app's name and version, as `Pipsqueak/0.3.0`, and `en` for a
language: no cookie, no account, and nothing that identifies you or your Mac. GitHub sees your IP
address, as any site does. The download goes over the same connection and carries no more.

## How the mini player works

Pipsqueak shows the real YouTube watch page. For the mini player it marks the page's root element, and
a stylesheet that applies to YouTube's pages alone then hides everything but the video player and
pins the player to the window.

Netflix's player fills its page by itself, so there the mini player hides and restyles nothing: it is
the page as Netflix made it.

Everything Pipsqueak knows about YouTube's markup is in
[`Sources/Pipsqueak/YouTube.swift`](Sources/Pipsqueak/YouTube.swift), with the addresses that are
YouTube's. When YouTube changes its page and the mini player stops filling the window, that is the
file to fix. This checks it against the live site:

    PIPSQUEAK_LIVE=1 swift test --filter LiveYouTube

and `./scripts/bundle.sh debug` builds an app that Safari's Web Inspector can attach to, to look at
the page. `swift test` on its own runs the tests that need no network.

## How full screen works

WebKit's own full screen takes the video out of the window and over the whole display, so it stays
switched off. In its place
[`Sources/Pipsqueak/FullScreenPage.swift`](Sources/Pipsqueak/FullScreenPage.swift) gives every page
a stand-in for the standard Fullscreen API: the element a page puts in full screen fills the page,
and nothing else of the page shows, as in a browser; the page is told that the screen is the size of
the window, and the window gives the page all of its room.

The stand-in knows nothing of YouTube's markup or of Netflix's, but it goes only as far as YouTube's
player uses the API, which is far enough for Netflix's. If YouTube's full-screen button stops working,
the live check above says so. No check watches Netflix's, as that takes an account.

## Limits

- It is a browser of its own, apart from the one you use: you sign in to YouTube and to Netflix in it
  separately, and it blocks no ads.
- The mini player fills the window on YouTube's watch pages, and on Netflix while a title plays. Shorts
  and every other page show as they are.
- [Move to Pipsqueak](#move-to-pipsqueak), Open link in Pipsqueak and
  [Pipsqueak links](#pipsqueak-links) are for YouTube videos and Netflix titles only.
- A Move of a Netflix title takes the title and its time, and not the language, the subtitles, the
  speed or the profile it plays in.
- Protected video, such as Netflix's, shows black in screenshots and recordings.
- Netflix sounds as it does in Safari, and can be quieter than in Chrome or Brave: it gives Safari's
  engine, which Pipsqueak runs on, a different soundtrack.
- Full screen never covers the display. For that, make the window as large as the display.
- A mode's window position is saved when you switch modes and when you quit, so a force-quit loses
  the last move.

## Contributing

Bug reports and pull requests are welcome. Pipsqueak leans on YouTube's markup, which changes
without notice, so the fix that helps most is often a few lines in one file.
[CONTRIBUTING.md](CONTRIBUTING.md) has the set-up, the tests and where things are.

## License

Pipsqueak is released under the [MIT License](LICENSE).

It is an independent project, not affiliated with or endorsed by YouTube, Google or Netflix. YouTube
is a trademark of Google LLC, and Netflix is a trademark of Netflix, Inc.
