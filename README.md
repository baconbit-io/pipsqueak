# Pipsqueak

A small YouTube player for macOS that floats above your other windows: a Picture-in-Picture window
that you can also browse YouTube in.

The window has no title bar, and the app has no Dock icon or menu bar. It stays above other apps on
every Space, moves by its control bar and resizes from its edges.

## Build and run

Needs macOS 26 or later and the Swift 6 toolchain that comes with Xcode.

    ./scripts/bundle.sh
    open build/Pipsqueak.app

With [just](https://just.systems) installed, `just` does both, and replaces any copy that is running,
wherever it was opened from.

Run the bundle, not `swift run`: the bundle's `Info.plist` is what makes Pipsqueak an agent app and
gives it the identifier under which the YouTube sign-in and the window positions are kept. The bundle
is signed for this Mac only. Move it to `/Applications` to keep it.

## Using it

The window has two modes and remembers a size and a place for each.

- **Browser**: YouTube with a slim control bar above it. Search, sign in, pick a video.
- **Mini player**: the video fills the window. The control bar shows while the pointer moves over
  the window and fades once it rests on the video or leaves.

| To | Do |
| --- | --- |
| Switch modes | the button at the right end of the bar, or ⇧⌘M |
| Give the video the whole window | YouTube's full-screen button or F; the same again, or Esc, to go back |
| Move the window | drag the bar |
| Resize it | drag an edge or a corner |
| Go back or forward | the arrows on the bar, ⌘[ and ⌘], or a two-finger swipe |
| Reload | ⌘R |
| Close, which quits | the ✕ on the bar, ⌘W or ⌘Q |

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

Everything Pipsqueak knows about YouTube's markup is in `Sources/Pipsqueak/MiniPlayerPage.swift`.
When YouTube changes its page and the mini player stops filling the window, that is the file to fix.
This checks it against the live site:

    PIPSQUEAK_LIVE=1 swift test --filter LiveYouTube

and `./scripts/bundle.sh debug` builds an app that Safari's Web Inspector can attach to, to look at
the page. `swift test` on its own runs the tests that need no network.

## How full screen works

WebKit's own full screen takes the video out of the window and over the whole display, so it stays
switched off. In its place `Sources/Pipsqueak/FullScreenPage.swift` gives every page a stand-in for
the standard Fullscreen API: the element a page puts in full screen fills the page, the page is told
that the screen is the size of the window, and the window gives the page all of its room.

The stand-in knows nothing of YouTube's markup, but it goes only as far as YouTube's player uses the
API. If the player's full-screen button stops working, the live check above says so.

## Limits

- It is a browser of its own, apart from the one you use: it has its own YouTube sign-in and blocks
  no ads.
- The mini player fills the window on watch pages. Shorts and every other page show as they are.
- Full screen never covers the display. For that, make the window as large as the display.
- A mode's window position is saved when you switch modes and when you quit, so a force-quit loses
  the last move.
