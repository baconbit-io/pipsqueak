# Pipsqueak

Streaming video in one small window that floats above everything else on a Mac, and the browser
extension that brings videos to it from the web browser the user browses in.

## Language

### The app

**Player**:
Pipsqueak's one window, showing a Service in Browser mode or as the Mini player.
_Avoid_: main window, PiP window

**Service**:
A video site the Player can show, such as YouTube or Netflix.
_Avoid_: platform, provider, site, channel (YouTube has channels of its own)

**Service on show**:
The Service that the page the Player last loaded belongs to. A page that belongs to none, such as a
sign-in page on another site, leaves it as it was.
_Avoid_: current service, active service, selected service

**Browser mode**:
The Player's mode for finding a video: the pages of the Service on show, whole.
_Avoid_: browser (on its own), page mode

**Mini player**:
The Player's mode in which the video fills the window and nothing else of the page shows.
_Avoid_: PiP mode, video mode

### Around the app

**Browser**:
The web browser the user browses in, such as Chrome, apart from Pipsqueak.
_Avoid_: using it for Browser mode

**Default browser**:
The browser macOS opens links in: where the Player sends links that leave the Service on show. It
need not be the Browser a video comes from.
_Avoid_: the browser, when the default one is meant

**Extension**:
Pipsqueak's companion in the Browser: it starts a Move, or opens a link to a Service's video in the
Player.
_Avoid_: plugin, add-on

**Pipsqueak link**:
A `pipsqueak://` link that asks the Player to show a Service's video: the way the Extension, or
anything else, reaches it.
_Avoid_: deep link, URL scheme, protocol

**Move**:
Taking the video playing in a Browser tab into the Player, at the same second, leaving the tab
paused.
_Avoid_: Handoff (Apple's feature of that name), send, cast, open
