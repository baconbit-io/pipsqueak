// The Extension's one piece of logic: the Pipsqueak links it opens. Everything else in the
// Extension is wiring to Chrome. This module touches nothing of Chrome's, so that Node can test it.
//
// A Pipsqueak link is `pipsqueak://open?url=<YouTube address>`, the address percent-encoded as one
// parameter. Other tools build the same link, so its format never changes; see
// docs/adr/0001-pipsqueak-links-not-native-messaging.md.

/**
 * The Pipsqueak link that carries on, in the Player, with the video a Move found in a tab.
 *
 * The start time and the playlist travel as YouTube's own `t=` and `list=`, so that Pipsqueak
 * never needs to understand them. A live stream gets no `t=`: YouTube's player counts its time
 * from when the stream began, and the Player is to arrive at the live point. Nor does a video that
 * has ended, whose time is its whole length: the Player plays it again from the start, rather than
 * open on its end screen.
 *
 * @param {{
 *     videoId: string, time: number, playlistId: ?string, isLive: boolean, hasEnded: boolean
 * }} report What YouTube's player said of its video, as `youtube-player.js` reads it.
 * @returns {string}
 */
export function pipsqueakLinkForMove({ videoId, time, playlistId, isLive, hasEnded }) {
    let address = `https://www.youtube.com/watch?v=${encodeURIComponent(videoId)}`;
    // `t=` takes whole seconds, and a video at 0 plays from the start without one.
    const seconds = Math.floor(time);
    if (!isLive && !hasEnded && seconds > 0) {
        address += `&t=${seconds}s`;
    }
    if (playlistId) {
        address += `&list=${encodeURIComponent(playlistId)}`;
    }
    return pipsqueakLinkForAddress(address);
}

/**
 * The Pipsqueak link that opens a YouTube address in the Player, such as a link that was
 * right-clicked. The address goes as it is: Pipsqueak alone decides what it accepts, and it
 * rewrites a Short to its watch page itself.
 *
 * @param {string} address
 * @returns {string}
 */
export function pipsqueakLinkForAddress(address) {
    return `pipsqueak://open?url=${encodeURIComponent(address)}`;
}
