# Pipsqueak links, not native messaging

The Extension reaches the Player through a Pipsqueak link, a `pipsqueak://` URL scheme that the
app registers, and not through Chrome's native messaging. Native messaging would report a missing
Pipsqueak, skip Chrome's one-time "Open Pipsqueak?" prompt and could leave the Browser in focus.
It would also need a helper program inside the app, a manifest in each browser's folder and a
fixed extension ID, and macOS may refuse to start a helper that comes inside a download that
Apple has not notarized. Once the focus change was accepted, the link was far less to build, and
it also serves bookmarklets, Shortcuts and Terminal.

## Consequences

- The link's format, `pipsqueak://open?url=<YouTube address>`, is something other tools depend
  on. Pipsqueak may come to accept more through it, but it never changes what a link already
  means.
- A click does nothing when Pipsqueak is missing or too old, and the Extension cannot tell. Revisit
  this choice if the Extension goes to the Chrome Web Store, where that silence would reach people
  who cannot work out why.
