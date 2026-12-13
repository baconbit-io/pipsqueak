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
- **Small enough to read.** Fewer than twenty short Swift files on AppKit and WebKit, with no
  dependencies. It has no server and sends nothing anywhere itself; your sign-in is kept on your
  Mac, as it would be in a browser.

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
download. A new version replaces the old one in Applications and keeps your sign-in and window
positions.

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

The strip of bacon in the menu bar is Pipsqueak's icon. Under it, About Pipsqueak gives the version
and, in brackets, the commit it was built from: quote both in a bug report. Settings…, or ⌘,, opens
the settings, of which there are none yet. Quit Pipsqueak quits, from whichever app you are in.
While About or Settings is the window in front, ⌘W closes it alone.

Where the keyboard layout types [ and ] only with Option held, macOS gives ⌘[ and ⌘] to other
keys. On Canadian – CSA they are ⌘^ and ⌘ç, the two keys to the right of P.

The shortcuts, and YouTube's own keys such as Space, act while the player is the window you last
clicked. Links that leave YouTube open in your default browser.

Full screen is the window, not the display: the video fills the window where it is, at the size it
is, in either mode. While it does, the control bar shows and fades as in the mini player.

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
