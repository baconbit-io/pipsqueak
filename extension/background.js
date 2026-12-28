// The Extension's wiring to Chrome: the toolbar button and its shortcut, which make a Move, the
// right-click item, which opens a link to a YouTube video or a Netflix title in the Player, and the
// reload that takes up the Extension Pipsqueak puts in its folder. What a Pipsqueak link holds is
// decided in pipsqueak-link.js, what YouTube's page is asked in youtube-player.js, and what
// Netflix's is asked in netflix-player.js.

import { reportAndPauseTheTitle } from './netflix-player.js';
import {
    pipsqueakLinkForAddress,
    pipsqueakLinkForMove,
    pipsqueakLinkForNetflixMove,
} from './pipsqueak-link.js';
import { reportAndPauseThePlayer } from './youtube-player.js';

// YouTube's own hosts, the ones Pipsqueak takes videos from, which the right-click item's links
// must be on. YouTube Music and the rest of YouTube's subdomains are left out, as Pipsqueak ignores
// them.
const youtubeHosts = ['youtube.com', 'www.youtube.com', 'm.youtube.com'];

// The links to YouTube the right-click item shows on: the kinds of video address Pipsqueak accepts,
// as near as a match pattern comes to them. A pattern's path takes in the query, so a watch page's
// has to carry a `v` parameter, first or after another, and not one such as `pv` that ends in a v.
// A pattern cannot tell more than that: the item also shows on an address Pipsqueak turns away,
// such as a Short's or a youtu.be link's with no video in it, and Pipsqueak then ignores the link.
const youtubeVideoLinks = [
    ...youtubeHosts.flatMap((host) => [
        `*://${host}/watch?v=*`,
        `*://${host}/watch?*&v=*`,
        `*://${host}/shorts/*`,
        `*://${host}/live/*`,
    ]),
    '*://youtu.be/*',
];

// Netflix's own hosts, the ones Pipsqueak takes titles from. A Move asks Netflix's page on them,
// and the right-click item's links to Netflix must be on them.
const netflixHosts = ['netflix.com', 'www.netflix.com'];

// The links to Netflix the right-click item shows on: the page that plays a title and the page
// about one, each with or without a country before it, as in /us/title/<id>. A pattern cannot hold
// the country to its two or four letters, nor the ID to digits, so here too the item can show on an
// address that Pipsqueak then ignores.
const netflixTitleLinks = netflixHosts.flatMap((host) => [
    `*://${host}/watch/*`,
    `*://${host}/*/watch/*`,
    `*://${host}/title/*`,
    `*://${host}/*/title/*`,
]);

// What a Move asks of each Service's page: the function that runs in the page, the world it runs
// in, and the Pipsqueak link that its report becomes. YouTube's players keep their methods in the
// page's main world. Netflix's page is asked for nothing but its address and its video element,
// which the Extension's own, isolated world has too, so the Extension stays apart from the page's
// scripts.
const youtubeMove = {
    world: 'MAIN',
    reportAndPause: reportAndPauseThePlayer,
    pipsqueakLink: pipsqueakLinkForMove,
};
const netflixMove = {
    world: 'ISOLATED',
    reportAndPause: reportAndPauseTheTitle,
    pipsqueakLink: pipsqueakLinkForNetflixMove,
};

const openLinkInPipsqueak = 'open-link-in-pipsqueak';

// Long enough to be read. Chrome also takes a tab's badge away when the tab loads another page.
const noVideoBadgeMilliseconds = 3000;
const noVideoBadgeTimers = new Map();

// The tabs whose Move is under way, and when each tab's last Move opened its link. A double click,
// or the shortcut held down, would otherwise make a second Move, either while the first still asks
// the page or just after it opened the link, and Pipsqueak would load the video twice.
const tabsMoving = new Set();
const lastMoveOpened = new Map();
const quietAfterMoveMilliseconds = 1000;

// The button is live on every page, and a click where no YouTube video or Netflix title plays shows
// `none`. It is not greyed out on other sites: Chrome draws the button of an extension that holds
// activeTab as live on any page it could be granted, since a click is what grants it, whatever
// chrome.action.disable() says. Disabled, it would look live and do nothing, so the Extension
// leaves it enabled and answers.

// Chrome keeps the menu item across restarts and updates, and while the Extension is turned off, so
// it is set once, when the Extension is installed or updated, in place of what an earlier version
// set.
chrome.runtime.onInstalled.addListener(() => {
    chrome.contextMenus.removeAll(() => {
        chrome.contextMenus.create({
            id: openLinkInPipsqueak,
            title: 'Open link in Pipsqueak',
            contexts: ['link'],
            targetUrlPatterns: [...youtubeVideoLinks, ...netflixTitleLinks],
        });
    });
});

// A click on the button, or its shortcut, which Chrome delivers as a click. Either grants the
// Extension the tab, its address included, for as long as it stays on its page, which is all a Move
// reads.
chrome.action.onClicked.addListener(async (tab) => {
    if (tabsMoving.has(tab.id) || movedMomentsAgo(tab.id)) {
        return;
    }
    tabsMoving.add(tab.id);
    try {
        const move = moveForPage(tab.url);
        const report = await askThePage(tab.id, move);
        if (!report) {
            showNoVideo(tab.id);
            return;
        }
        // A click a moment before may have found no video, as on a page still loading, and its
        // `none` would otherwise stay up beside a Move that worked.
        hideNoVideo(tab.id);
        lastMoveOpened.set(tab.id, Date.now());
        openInTab(tab.id, move.pipsqueakLink(report));
    } finally {
        tabsMoving.delete(tab.id);
    }
});

chrome.contextMenus.onClicked.addListener((info, tab) => {
    if (info.menuItemId === openLinkInPipsqueak && tab) {
        openInTab(tab.id, pipsqueakLinkForAddress(info.linkUrl));
    }
});

// Pipsqueak keeps the folder the browser loads the Extension from, and puts its own, newer
// Extension there when a new version of Pipsqueak opens, as after an update: see
// BrowserExtension.swift. The browser goes on running the Extension it loaded until it restarts or
// the Extension is reloaded, and nothing on the Mac can tell it to, so the Extension looks for
// itself. It looks whenever a browser window comes to the front, as one does when the user comes
// back from Pipsqueak's relaunch, before the next click. No permission is needed for either.
chrome.windows.onFocusChanged.addListener((windowId) => {
    // WINDOW_ID_NONE is the browser losing the focus, to Pipsqueak for one.
    if (windowId !== chrome.windows.WINDOW_ID_NONE) {
        reloadIfReplaced();
    }
});

// An unpacked extension's own files are read from its folder each time they are fetched, while the
// manifest it runs on was read when it was loaded: two versions that differ mean the folder holds
// another Extension, and a reload loads it. Not in the middle of a Move, which the reload would cut
// off: the next focus looks again.
async function reloadIfReplaced() {
    try {
        const response = await fetch(chrome.runtime.getURL('manifest.json'), { cache: 'no-store' });
        const { version } = await response.json();
        if (version !== chrome.runtime.getManifest().version && tabsMoving.size === 0) {
            chrome.runtime.reload();
        }
    } catch (error) {
        // A folder that is not there, or holds no manifest to read, is not one to reload from.
        console.warn('Pipsqueak could not read the Extension in its folder:', error);
    }
}

function movedMomentsAgo(tabId) {
    return Date.now() - (lastMoveOpened.get(tabId) ?? 0) < quietAfterMoveMilliseconds;
}

// The tab's address decides whom a Move asks: Netflix's page on Netflix's hosts, and YouTube's
// players on every other page, where a page that has none of them answers with nothing. A tab may
// have no address to read, as before its first page has loaded.
function moveForPage(address) {
    const isNetflix = URL.canParse(address) && netflixHosts.includes(new URL(address).hostname);
    return isNetflix ? netflixMove : youtubeMove;
}

async function askThePage(tabId, { world, reportAndPause }) {
    try {
        const [frame] = await chrome.scripting.executeScript({
            target: { tabId },
            world,
            func: reportAndPause,
        });
        return frame?.result ?? null;
    } catch (error) {
        // Chrome runs no script in a page it shows in place of the site's, such as its own error
        // page, and there is no video there to move.
        console.warn('Pipsqueak could not ask the page for its video:', error);
        return null;
    }
}

// Points the tab at the Pipsqueak link from here, the Extension's own origin, and not from the
// page: Chrome asks before it opens Pipsqueak, and keeps Always allow for whoever asked. Granted to
// youtube.com or netflix.com, it would let any script there open Pipsqueak. Chrome stops the
// navigation once Pipsqueak is open, and the tab keeps its page, where a new tab would be left
// empty if the prompt were cancelled. An offscreen document cannot show Chrome's prompt, and a
// popup cuts it off, so neither is used.
function openInTab(tabId, pipsqueakLink) {
    // A tab closed between the click and the link can't be pointed at it: Chrome rejects the call.
    chrome.tabs.update(tabId, { url: pipsqueakLink }).catch((error) => {
        console.warn('Pipsqueak could not open the link in the tab:', error);
    });
}

function showNoVideo(tabId) {
    // A tab closed while the page was asked shows no badge, and Chrome rejects the call.
    chrome.action.setBadgeText({ tabId, text: 'none' }).catch(() => {});
    // A second click shows `none` for its own three seconds, which the first click's timer would
    // otherwise cut short.
    clearTimeout(noVideoBadgeTimers.get(tabId));
    noVideoBadgeTimers.set(tabId, setTimeout(() => hideNoVideo(tabId), noVideoBadgeMilliseconds));
}

// The badge is cleared even when no timer is kept for the tab: a service worker that Chrome stopped
// in the meantime has lost its timers, and left their badges up.
function hideNoVideo(tabId) {
    clearTimeout(noVideoBadgeTimers.get(tabId));
    noVideoBadgeTimers.delete(tabId);
    // A tab closed in the meantime has taken its badge with it, and Chrome rejects the call.
    chrome.action.setBadgeText({ tabId, text: '' }).catch(() => {});
}
