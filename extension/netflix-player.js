// Everything the Extension knows about Netflix's page: which address plays a title, and that the
// title plays in a video element. Netflix changes its page without notice. When a Move says there
// is no video where a title plays, or stops pausing it, start here.
//
// Netflix's terms of use forbid altering or obscuring its interface. So a Move reads the page's
// address and its video element, pauses that element, and leaves the rest of the page alone.

/**
 * Asks Netflix's page which title it plays, and pauses it. Answers with nothing when the page plays
 * none.
 *
 * It runs in a world of the Extension's own, Chrome's isolated one, apart from the page's scripts,
 * and leaves nothing in the page. Netflix's own player object is out of its reach there, and is not
 * to be used: Netflix does not document it, and has changed it without notice. Chrome sends the
 * page this function's source alone, so it may use nothing from outside its own body.
 *
 * @returns {?{ titleId: string, time: ?number, hasEnded: boolean }} The time is never null today.
 *     Null is kept for an ad and a live event, whose time is not to be sent, for when somebody knows
 *     what marks them on this page.
 */
export function reportAndPauseTheTitle() {
    // A title plays at /watch/<id>, behind a country for some, as in /us/watch/<id>. Netflix's
    // other pages play previews by themselves, and a preview is not what the user is watching. The
    // address is read here, at the click, as it changes without a new page when the next episode
    // starts.
    //
    // Netflix.swift holds the addresses Pipsqueak plays to the same country and ID, so change both
    // together. Where only this takes another ID, a Move pauses the tab, and Pipsqueak ignores its
    // link. Where only Pipsqueak takes more, a Move from such a page shows `none`.
    const titleId = location.pathname.match(
        /^(?:\/[a-zA-Z]{2}(?:-[a-zA-Z]{2})?)?\/watch\/([0-9]+)$/,
    )?.[1];
    if (!titleId) {
        return null;
    }
    // The page may hold more than one video element. The title's is the one that takes up the most
    // of the page, and one of no size shows nothing.
    let video = null;
    let largestArea = 0;
    for (const element of document.querySelectorAll('video')) {
        const { width, height } = element.getBoundingClientRect();
        if (width * height > largestArea) {
            video = element;
            largestArea = width * height;
        }
    }
    if (!video) {
        return null;
    }
    // What marks an ad or a live event on this page is not known yet, so this cannot tell either,
    // and answers with the time it reads: during an ad that may be the ad's own, and a live event
    // may not arrive at the live point. Whoever finds the mark is to answer null for the time of
    // both. The element's `duration` is no mark: at times it is only the length of what has loaded,
    // and it grows as the title plays.
    const report = { titleId, time: video.currentTime, hasEnded: video.ended };
    video.pause();
    return report;
}
