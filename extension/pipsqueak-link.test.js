import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
    pipsqueakLinkForAddress,
    pipsqueakLinkForMove,
    pipsqueakLinkForNetflixMove,
} from './pipsqueak-link.js';

// Holds a Pipsqueak link to its whole format: the scheme, the `open` host, and one `url`
// parameter that decodes to the video's address, as Pipsqueak reads it.
function assertPipsqueakLink(link, address) {
    const url = new URL(link);
    assert.equal(url.protocol, 'pipsqueak:');
    assert.equal(url.host, 'open');
    assert.equal(url.pathname, '');
    assert.equal(url.hash, '');
    assert.deepEqual([...url.searchParams.keys()], ['url']);
    assert.equal(url.searchParams.get('url'), address);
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

test('a Move of a Netflix title carries on from the whole second it was in', () => {
    const link = pipsqueakLinkForNetflixMove({ titleId: '80077368', time: 600.97, hasEnded: false });

    assertPipsqueakLink(link, 'https://www.netflix.com/watch/80077368?t=600');
});

test('a Move of a Netflix title still at 0 leaves Netflix to decide where to start', () => {
    // A page still loading a title says 0 before it goes to the position Netflix saved.
    const link = pipsqueakLinkForNetflixMove({ titleId: '80077368', time: 0, hasEnded: false });

    assertPipsqueakLink(link, 'https://www.netflix.com/watch/80077368');
});

test('a Move of a Netflix title within its first second leaves Netflix to decide where to start', () => {
    const link = pipsqueakLinkForNetflixMove({ titleId: '80077368', time: 0.97, hasEnded: false });

    assertPipsqueakLink(link, 'https://www.netflix.com/watch/80077368');
});

test('a Move made once a Netflix title has ended plays it again from the start', () => {
    // Without a start time, Netflix may go to a later position it saved.
    const link = pipsqueakLinkForNetflixMove({ titleId: '80077368', time: 3049.5, hasEnded: true });

    assertPipsqueakLink(link, 'https://www.netflix.com/watch/80077368?t=0');
});

test('a Move of a Netflix title whose time is not known leaves Netflix to decide where to start', () => {
    // What an ad and a live event are to be reported with, once somebody finds what marks them on
    // Netflix's page: the time may be the ad's, and a live event is to arrive at the live point.
    const link = pipsqueakLinkForNetflixMove({ titleId: '80077368', time: null, hasEnded: false });

    assertPipsqueakLink(link, 'https://www.netflix.com/watch/80077368');
});

// Pipsqueak judges the address, and turns a Short, or the page about a Netflix title, into the page
// that plays it: the Extension passes on what was right-clicked as it is.
for (const address of [
    'https://www.youtube.com/watch?v=dQw4w9WgXcQ&list=RDdQw4w9WgXcQ&index=2&pp=iAQB',
    'https://youtu.be/dQw4w9WgXcQ?si=Xy-1_z&t=42',
    'https://www.youtube.com/shorts/oi-qRPhQgbQ',
    'https://www.netflix.com/watch/80077368?trackId=14170286&tctx=2%2C0%2C%2C',
    'https://www.netflix.com/title/80057281?s=i&trkid=258593161&t=600&vlang=en',
    'https://netflix.com/us/title/80057281',
]) {
    test(`a right-clicked link opens as it is: ${address}`, () => {
        assertPipsqueakLink(pipsqueakLinkForAddress(address), address);
    });
}
