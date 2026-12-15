import assert from 'node:assert/strict';
import { test } from 'node:test';

import { pipsqueakLinkForAddress, pipsqueakLinkForMove } from './pipsqueak-link.js';

// Holds a Pipsqueak link to its whole format: the scheme, the `open` host, and one `url`
// parameter that decodes to the YouTube address, as Pipsqueak reads it.
function assertPipsqueakLink(link, youtubeAddress) {
    const url = new URL(link);
    assert.equal(url.protocol, 'pipsqueak:');
    assert.equal(url.host, 'open');
    assert.equal(url.pathname, '');
    assert.equal(url.hash, '');
    assert.deepEqual([...url.searchParams.keys()], ['url']);
    assert.equal(url.searchParams.get('url'), youtubeAddress);
}

test('a Move carries on at the second it was made, with its playlist', () => {
    const link = pipsqueakLinkForMove({
        videoId: 'dQw4w9WgXcQ',
        time: 42,
        playlistId: 'RDdQw4w9WgXcQ',
        isLive: false,
        hasEnded: false,
    });

    assertPipsqueakLink(link, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=42s&list=RDdQw4w9WgXcQ');
});

test('a Move made before the video has started plays it from the start', () => {
    const link = pipsqueakLinkForMove({
        videoId: 'dQw4w9WgXcQ',
        time: 0,
        playlistId: 'RDdQw4w9WgXcQ',
        isLive: false,
        hasEnded: false,
    });

    assertPipsqueakLink(link, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ&list=RDdQw4w9WgXcQ');
});

test('a Move made once the video has ended plays it from the start, with its playlist', () => {
    // YouTube's player gives a video that has ended its whole length for its time.
    const link = pipsqueakLinkForMove({
        videoId: 'jNQXAC9IVRw',
        time: 19.021,
        playlistId: 'RDjNQXAC9IVRw',
        isLive: false,
        hasEnded: true,
    });

    assertPipsqueakLink(link, 'https://www.youtube.com/watch?v=jNQXAC9IVRw&list=RDjNQXAC9IVRw');
});

test('a Move of a live stream arrives at the live point, with no playlist', () => {
    // YouTube's player counts a live stream's time from when the stream began.
    const link = pipsqueakLinkForMove({
        videoId: 'p2UYWjuci6g',
        time: 5523.609342,
        playlistId: null,
        isLive: true,
        hasEnded: false,
    });

    assertPipsqueakLink(link, 'https://www.youtube.com/watch?v=p2UYWjuci6g');
});

test('a Move carries on from the whole second it was in', () => {
    const link = pipsqueakLinkForMove({
        videoId: 'dQw4w9WgXcQ',
        time: 90.97,
        playlistId: null,
        isLive: false,
        hasEnded: false,
    });

    assertPipsqueakLink(link, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=90s');
});

test('a Move keeps IDs that need encoding whole, each in its own parameter', () => {
    const link = pipsqueakLinkForMove({
        videoId: 'a&b=c',
        time: 5,
        playlistId: 'PL#1 2',
        isLive: false,
        hasEnded: false,
    });

    assertPipsqueakLink(link, 'https://www.youtube.com/watch?v=a%26b%3Dc&t=5s&list=PL%231%202');
});

// Pipsqueak judges the address, and rewrites a Short to its watch page: the Extension passes
// on what was right-clicked as it is.
for (const address of [
    'https://www.youtube.com/watch?v=dQw4w9WgXcQ&list=RDdQw4w9WgXcQ&index=2&pp=iAQB',
    'https://youtu.be/dQw4w9WgXcQ?si=Xy-1_z&t=42',
    'https://www.youtube.com/shorts/oi-qRPhQgbQ',
]) {
    test(`a right-clicked link opens as it is: ${address}`, () => {
        assertPipsqueakLink(pipsqueakLinkForAddress(address), address);
    });
}
