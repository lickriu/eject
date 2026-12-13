// ==UserScript==
// @name         Eject · Hide YouTube Shorts
// @namespace    com.rickliu.eject
// @version      1.0
// @match        https://youtube.com/*
// @match        https://www.youtube.com/*
// @match        https://m.youtube.com/*
// @run-at       document-start
// @inject-into  content
// @grant        none
// ==/UserScript==
(() => {
  'use strict';

  const hosts = ['youtube.com', 'm.youtube.com', 'www.youtube.com'];
  if (window !== window.top || !hosts.includes(location.hostname)) return;

  function redirectShorts() {
    const url = new URL(location.href);
    const video = url.pathname.match(/^\/shorts\/([\w-]+)\/?$/);
    if (video) {
      url.pathname = '/watch';
      url.searchParams.set('v', video[1]);
    } else if (/^\/shorts\/?$/.test(url.pathname)) {
      url.pathname = '/';
    } else if (/^\/(?:@[^/]+|(?:channel|c|user)\/[^/]+)\/shorts\/?$/.test(url.pathname)) {
      url.pathname = url.pathname.replace(/shorts\/?$/, 'videos');
    } else {
      return;
    }
    location.replace(url.href);
  }

  // YouTube replaces views in place. Older WebKit exposes YouTube's events
  // and popstate even when the Navigation API is unavailable.
  window.navigation?.addEventListener('currententrychange', redirectShorts);
  window.addEventListener('popstate', redirectShorts);
  window.addEventListener('pageshow', redirectShorts);
  document.addEventListener('yt-navigate-finish', redirectShorts, true);
  redirectShorts();

  // Install before the document has a head. Native CSS keeps up with infinite
  // scroll and recycled cells without polling or observing the whole feed.
  const shortLink = `a:is([href^="/shorts/"], ${hosts.map(host =>
    `[href^="https://${host}/shorts/"]`).join(', ')})`;
  const lockup = 'ytm-shorts-lockup-view-model, ytm-shorts-lockup-view-model-v2';
  const shelf = `ytm-reel-shelf-renderer, ytd-reel-shelf-renderer,
    ytd-rich-shelf-renderer[is-shorts], ytm-rich-shelf-renderer[is-shorts]`;
  const sheet = new CSSStyleSheet();
  sheet.replaceSync(`
    /* Navigation, channel tabs and filter chips. */
    :is(ytm-pivot-bar-item-renderer, ytd-guide-entry-renderer,
        ytd-mini-guide-entry-renderer, ytm-chip-cloud-chip-renderer,
        yt-chip-cloud-chip-renderer, yt-tab-shape, tp-yt-paper-tab):is(
      [tab-identifier="FEshorts"], [tab-title="Shorts"], [aria-label="Shorts"],
      :has(.pivot-shorts, [aria-label="Shorts"], [title="Shorts"],
           a[href="/shorts"], ${shortLink})
    ),
    :is(yt-tab-shape, tp-yt-paper-tab):has(a[href$="/shorts"]),

    /* Collapse dedicated shelves, never the entire search or subscription list. */
    ${shelf}, ${lockup},
    :is(ytm-rich-section-renderer, ytd-rich-section-renderer, grid-shelf-view-model,
        ytm-rich-shelf-renderer, ytd-rich-shelf-renderer):has(${shelf}, ${lockup}):not(:has(
      a[href*="/watch"], a[href*="/playlist"], a[href*="/live/"], a[href*="youtu.be/"],
      ytm-post-renderer, ytd-post-renderer, ytm-backstage-post-renderer, ytd-backstage-post-renderer
    )),

    /* A post or video description can itself contain a shared Shorts link. */
    :is(ytm-rich-item-renderer, ytd-rich-item-renderer,
        ytm-video-with-context-renderer, ytm-video-renderer, ytd-video-renderer,
        ytm-compact-video-renderer, ytd-compact-video-renderer,
        ytm-grid-video-renderer, ytd-grid-video-renderer, yt-lockup-view-model):has(
      ${lockup}, [overlay-style="SHORTS"], [data-style="SHORTS"],
      ${shortLink}:not(ytd-post-renderer a, ytm-post-renderer a,
                       ytd-backstage-post-renderer a, ytm-backstage-post-renderer a,
                       #description a, .yt-core-attributed-string a)
    ) {
      display: none !important;
    }
  `);
  document.adoptedStyleSheets.push(sheet);
})();
