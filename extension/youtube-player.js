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
 * @returns {?{videoId: string, time: number, playlistId: ?string, isLive: boolean}}
 */
export function reportAndPauseThePlayer() {
    // The watch page and YouTube's corner miniplayer show #movie_player, and a Short plays in
    // #shorts-player. A player YouTube has hidden keeps the video it last held, as #movie_player
    // does on the home page once the corner miniplayer is closed, so only a player on show counts.
    const player = ['movie_player', 'shorts-player']
        .map((id) => document.getElementById(id))
        .find((element) => element?.checkVisibility() && element.getVideoData?.()?.video_id);
    if (!player) {
        return null;
    }
    // Only the video is needed for a Move. A player that lacks one of the other methods, in a later
    // YouTube build, still has its video moved: from the start, or without its playlist, or left
    // playing in the tab.
    const video = player.getVideoData();
    const report = {
        videoId: video.video_id,
        time: player.getCurrentTime?.() ?? 0,
        playlistId: player.getPlaylistId?.() ?? null,
        isLive: Boolean(video.isLive),
    };
    player.pauseVideo?.();
    return report;
}
