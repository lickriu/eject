// ==UserScript==
// @name         Eject · Hide Instagram Reels
// @namespace    com.rickliu.eject
// @version      1.0
// @match        https://instagram.com/*
// @match        https://www.instagram.com/*
// @match        https://m.instagram.com/*
// @run-at       document-start
// @inject-into  content
// @grant        none
// ==/UserScript==
(() => {
  'use strict';

  const instagram = /^(?:(?:www|m)\.)?instagram\.com$/;
  if (window !== window.top || !instagram.test(location.hostname)) return;

  const feed = /^\/(?:(?!stories\/|p\/|direct\/|share\/)([\w.]+)\/)?reels?\/?$/i;
  const clip = /^\/(?:(?!stories\/|p\/|direct\/|share\/)[\w.]+\/)?reels?\/[\w-]+\/?$/i;
  const direct = /^\/direct(?:\/|$)/;
  const style = new CSSStyleSheet();
  // A caption can mention a clip. Look for the card's media or timestamp
  // before hiding an article, and keep attachments in the viewer and DMs.
  style.replaceSync(`
    a[data-eject-feed],
    :is(html[data-eject-view="browse"], nav, [role="navigation"], [role="tablist"])
    :is(a, button, [role="tab"], [role="button"], [role="link"]):is(
      [aria-label="Reels" i], :has(svg[aria-label="Reels" i])
    ),
    html[data-eject-view="browse"] :is(
      a[data-eject-clip]:not(article a),
      article:has(a[data-eject-clip] :is(time, img, video), video + a[data-eject-clip]),
      a:has(svg:is([aria-label="Clip" i], [aria-label="Reel" i])),
      [role="link"]:has(svg:is([aria-label="Clip" i], [aria-label="Reel" i]))
    ),
    html[data-eject-view="clip"] :is(button, [role="button"]):is(
      [aria-label="Next" i], :has(svg[aria-label="Next" i])
    ) {
      display: none !important;
    }
  `);
  document.adoptedStyleSheets.push(style);

  function mark(anchor) {
    const local = instagram.test(anchor.hostname);
    anchor.toggleAttribute('data-eject-feed', local && feed.test(anchor.pathname));
    anchor.toggleAttribute('data-eject-clip', local && clip.test(anchor.pathname));
  }

  let lastPath, sharedClip, timer, gestures;

  // Older WebKit lacks navigation events. Only watch for source-only
  // transitions while a shared clip is actually open and visible.
  function watchClip() {
    clearInterval(timer);
    if (!window.navigation && !document.hidden && sharedClip) {
      timer = setInterval(updateRoute, 500);
    }
  }

  function updateRoute() {
    const path = location.pathname;
    if (path === lastPath) return;
    lastPath = path;
    const match = feed.exec(path);
    if (match) {
      location.replace(match[1] ? '/' + match[1] + '/' : '/');
      return;
    }
    // A site-initiated transition from one clip to the next bypasses the
    // gesture handlers. Pin this viewer until the user leaves it.
    const id = clip.test(path) ? path.split('/').filter(Boolean).at(-1) : null;
    if (id && sharedClip && id !== sharedClip.id) {
      location.replace(sharedClip.href);
      return;
    }
    sharedClip = id ? { id, href: location.href } : null;
    watchClip();
    gestures?.abort();
    gestures = null;
    if (id || direct.test(path)) {
      gestures = new AbortController();
      protectViewer(gestures.signal);
    }
    document.documentElement.dataset.ejectView = id ? 'clip'
      : direct.test(path) || path.startsWith('/stories/') ? 'shared' : 'browse';
  }

  // Observe new subtrees and recycled links only. In an isolated world,
  // rewriting history.pushState would miss calls from Instagram's own scripts.
  const candidate = 'a[href*="reel" i], a[data-eject-clip], a[data-eject-feed]';
  function scan(node) {
    if (node.nodeType !== Node.ELEMENT_NODE) return;
    if (node.matches(candidate)) mark(node);
    if (node.firstElementChild) node.querySelectorAll(candidate).forEach(mark);
  }
  const observer = new MutationObserver(records => {
    if (!document.documentElement) return;
    updateRoute();
    for (const record of records) {
      if (record.type === 'attributes') {
        if (record.target.matches(candidate)) mark(record.target);
      } else {
        record.addedNodes.forEach(scan);
      }
    }
  });
  observer.observe(document, { childList: true, subtree: true, attributeFilter: ['href'] });
  if (document.documentElement) {
    updateRoute();
    scan(document.documentElement);
  }
  window.addEventListener('pageshow', updateRoute);
  window.addEventListener('popstate', updateRoute);
  if (window.navigation) navigation.addEventListener('currententrychange', updateRoute);
  else document.addEventListener('visibilitychange', watchClip);

  // Instagram also opens clips over a DM without changing the URL.
  // Inspect only the stack at the viewport center, never the whole thread.
  function hasVideoOverlay() {
    const stack = document.elementsFromPoint(innerWidth / 2, innerHeight / 2);
    const video = stack.find(el => el.tagName === 'VIDEO');
    if (!video) return false;
    const rect = video.getBoundingClientRect();
    if (rect.width < innerWidth * 0.7 || rect.height < innerHeight * 0.7) return false;
    for (let el = video; el && el !== document.body; el = el.parentElement) {
      const css = getComputedStyle(el);
      if (css.position === 'fixed' || css.scrollSnapType.startsWith('y') ||
          el.matches('[role="dialog"], [aria-modal="true"]')) return true;
      if (/auto|scroll/.test(css.overflowY) && el.scrollHeight > el.clientHeight) return false;
    }
    return false;
  }

  function inViewer(target) {
    if (!(target instanceof Element)) return false;
    if (!clip.test(location.pathname) &&
        !(direct.test(location.pathname) && hasVideoOverlay())) return false;
    if (target.closest('input, textarea, [contenteditable="true"]')) return false;
    // Keep nested scroll surfaces, such as the comments sheet, usable.
    for (let el = target; el && el !== document.body; el = el.parentElement) {
      if (el.scrollHeight <= el.clientHeight) continue;
      const css = getComputedStyle(el);
      if (/auto|scroll/.test(css.overflowY) && css.scrollSnapType === 'none'
          && !el.querySelector('video')) return false;
    }
    return true;
  }

  // Avoid non-passive touch listeners on ordinary feeds. Route changes
  // abort the whole set so no gesture state leaks into the next view.
  function protectViewer(signal) {
    let start, blocked;
    window.addEventListener('touchstart', event => {
      blocked = false;
      start = event.touches.length === 1 && inViewer(event.target) ? event.touches[0] : null;
    }, { signal, capture: true, passive: true });

    window.addEventListener('touchmove', event => {
      if (!start || event.touches.length !== 1) return;
      const point = event.touches[0];
      if (start.clientY - point.clientY <= Math.abs(point.clientX - start.clientX)) return;
      blocked = true;
      event.preventDefault();
      event.stopImmediatePropagation();
    }, { signal, capture: true, passive: false });

    window.addEventListener('touchend', event => {
      if (blocked) {
        event.preventDefault();
        event.stopImmediatePropagation();
      }
      start = null;
      blocked = false;
    }, { signal, capture: true, passive: false });

    window.addEventListener('wheel', event => {
      if (event.deltaY <= 0 || event.ctrlKey || !inViewer(event.target)) return;
      event.preventDefault();
      event.stopImmediatePropagation();
    }, { signal, capture: true, passive: false });

    window.addEventListener('keydown', event => {
      if (!['PageDown', 'ArrowDown', 'End'].includes(event.key) || !inViewer(event.target)) return;
      event.preventDefault();
      event.stopImmediatePropagation();
    }, { signal, capture: true });

    window.addEventListener('click', event => {
      if (!(event.target instanceof Element)) return;
      const button = event.target.closest('button, [role="button"]');
      if (!button || !button.matches('[aria-label="Next" i], :has(svg[aria-label="Next" i])')) return;
      if (!inViewer(button)) return;
      event.preventDefault();
      event.stopImmediatePropagation();
    }, { signal, capture: true });
  }
})();
