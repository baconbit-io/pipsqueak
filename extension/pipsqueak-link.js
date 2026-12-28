// The Extension's one piece of logic: the Pipsqueak links it opens. Everything else in the
// Extension is wiring to Chrome. This module touches nothing of Chrome's, so that Node can test it.
//
// A Pipsqueak link is `pipsqueak://open?url=<address>`, the address of a YouTube video or a Netflix
// title, percent-encoded as one parameter. Other tools build the same link, so its format never
// changes; see docs/adr/0001-pipsqueak-links-not-native-messaging.md.

/**
 * The Pipsqueak link that carries on, in the Player, with the YouTube video a Move found in a tab.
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
 * The Pipsqueak link that carries on, in the Player, with the Netflix title a Move found in a tab.
 *
 * The start time travels as Netflix's own `t=`, in bare seconds. Without one, Netflix decides where
 * to start, from the position it saved. That is what a time of 0 calls for: a page still loading a
 * title says 0 before it goes to the saved position, and `t=0` would start the title over. It is
 * also what a time that is not known calls for, as an ad's is not the title's, and a live event is
 * to arrive at the live point. Only a title that has ended gets `t=0`, to play again.
 *
 * @param {{ titleId: string, time: ?number, hasEnded: boolean }} report What Netflix's page said of
 *     its title, as `netflix-player.js` reads it. The time is null where it is not known.
 * @returns {string}
 */
export function pipsqueakLinkForNetflixMove({ titleId, time, hasEnded }) {
    let address = `https://www.netflix.com/watch/${titleId}`;
    const seconds = Math.floor(time ?? 0);
    if (hasEnded) {
        address += '?t=0';
    } else if (seconds > 0) {
        address += `?t=${seconds}`;
    }
    return pipsqueakLinkForAddress(address);
}

/**
 * The Pipsqueak link that opens an address of YouTube's or Netflix's in the Player, such as a link
 * that was right-clicked. The address goes as it is: Pipsqueak alone decides what it accepts, and
 * it turns a Short, or the page about a Netflix title, into the page that plays it itself.
 *
 * @param {string} address
 * @returns {string}
 */
export function pipsqueakLinkForAddress(address) {
    return `pipsqueak://open?url=${encodeURIComponent(address)}`;
}
