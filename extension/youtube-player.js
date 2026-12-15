// Everything the Extension knows about YouTube's page: which elements are its players, and what
// they answer to. YouTube changes its page without notice. When a Move says there is no video
// where one plays, or stops pausing it, start here.

/**
 * Asks the player that shows a video what it plays, and pauses it. Answers with nothing when no
 * player shows one.
 *
 * It runs in the page's main world, where YouTube's players keep their methods. Chrome sends the
 * page this function's source alone, so it may use nothing from outside its own body.
 *
 * @returns {?{
 *     videoId: string, time: number, playlistId: ?string, isLive: boolean, hasEnded: boolean
 * }}
 */
export function reportAndPauseThePlayer() {
    // The watch page and YouTube's corner miniplayer show #movie_player, a Short plays in
    // #shorts-player, and a channel's home page plays its trailer in #c4-player, which answers to
    // the same methods. A player YouTube has hidden keeps the video it last held, as #movie_player
    // does on the home page once the corner miniplayer is closed, so only a player on show counts.
    // A plain checkVisibility() takes only `display: none` and `content-visibility` for hidden: a
    // player that is invisible, fully transparent or of no size is not on show either.
    const isOnShow = (element) => {
        const { width, height } = element.getBoundingClientRect();
        return (
            element.checkVisibility({ visibilityProperty: true, opacityProperty: true }) &&
            width > 0 &&
            height > 0
        );
    };
    const player = ['movie_player', 'shorts-player', 'c4-player']
        .map((id) => document.getElementById(id))
        .find((element) => element && isOnShow(element) && element.getVideoData?.()?.video_id);
    if (!player) {
        return null;
    }
    // Only the video is needed for a Move. A player that lacks one of the other methods, in a later
    // YouTube build, still has its video moved: from the start, or without its playlist, or left
    // playing in the tab.
    const video = player.getVideoData();
    // While an ad plays, the player has the class `ad-showing`. During an ad before the video, it
    // was seen to answer with the video's own ID, and with 0 for its time, not the ad's time. Its
    // time during an ad in the middle of the video was not seen, and may be the ad's, so a Move
    // made during any ad takes the video from the start.
    const isAdShowing = player.classList.contains('ad-showing');
    const report = {
        videoId: video.video_id,
        time: isAdShowing ? 0 : (player.getCurrentTime?.() ?? 0),
        playlistId: player.getPlaylistId?.() ?? null,
        isLive: Boolean(video.isLive),
        // The player's state is 0 once its video has ended, when its time is the video's length.
        hasEnded: player.getPlayerState?.() === 0,
    };
    player.pauseVideo?.();
    return report;
}
