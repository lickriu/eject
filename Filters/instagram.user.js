// ==UserScript==
// @name         Eject · Hide Instagram Reels
// @namespace    com.rickliu.eject
// @version      1.1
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
  const share = /^\/share\/reels?\/[^/]+\/?$/i;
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
      [aria-label="Next" i], [aria-label="Previous" i],
      :has(svg:is([aria-label="Next" i], [aria-label="Previous" i]))
    ) {
      display: none !important;
    }
    [data-eject-pager] {
      overflow-y: hidden !important;
      scroll-behavior: auto !important;
      scroll-snap-type: none !important;
      overscroll-behavior-y: none !important;
      touch-action: pan-x pinch-zoom !important;
    }
  `);
  document.adoptedStyleSheets.push(style);

  function mark(anchor) {
    const local = instagram.test(anchor.hostname);
    anchor.toggleAttribute('data-eject-feed', local && feed.test(anchor.pathname));
    anchor.toggleAttribute('data-eject-clip', local && clip.test(anchor.pathname));
  }

  let lastPath, sharedClip, timer, gestures, viewer;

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
    gestures = viewer = null;
    const standalone = !!id || share.test(path);
    if (standalone || direct.test(path)) {
      gestures = new AbortController();
      viewer = protectViewer(gestures.signal, standalone);
    }
    document.documentElement.dataset.ejectView = standalone ? 'clip'
      : direct.test(path) || path.startsWith('/stories/') ? 'shared' : 'browse';
  }

  // Observe new subtrees and recycled links only. In an isolated world,
  // rewriting history.pushState would miss calls from Instagram's own scripts.
  const candidate = 'a[href*="reel" i], a[data-eject-clip], a[data-eject-feed]';
  function scan(node) {
    if (node.nodeType !== Node.ELEMENT_NODE) return;
    if (viewer && (node.tagName === 'VIDEO' || (node.firstElementChild && node.querySelector('video')))) {
      viewer.schedule();
    }
    if (node.matches(candidate)) mark(node);
    if (node.firstElementChild) node.querySelectorAll(candidate).forEach(mark);
  }
  const observer = new MutationObserver(records => {
    if (!document.documentElement) return;
    updateRoute();
    viewer?.releaseDetached();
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

  const modal = '[role="dialog"], [aria-modal="true"]';
  const vertical = css => /^(y|both|block)\b/.test(css.scrollSnapType);
  const scrollable = (el, css) => /auto|scroll/.test(css.overflowY) && el.scrollHeight > el.clientHeight;

  // A Reel can open in a layer over a conversation. The video itself often
  // ignores pointer events, so look inside the centered layer, not just at hits.
  function findPlayer(standalone) {
    const x = innerWidth / 2, y = innerHeight / 2;
    for (const layer of document.elementsFromPoint(x, y)) {
      if (layer === document.body || layer === document.documentElement) break;
      const css = getComputedStyle(layer);
      const snap = vertical(css);
      const overlay = layer.matches(modal) || css.position === 'fixed';
      if (!snap && !overlay && !(standalone && scrollable(layer, css))) continue;
      const videos = layer.tagName === 'VIDEO' ? [layer] : layer.querySelectorAll('video');
      for (const video of videos) {
        const rect = video.getBoundingClientRect();
        if (rect.left > x || rect.right < x || rect.top > y || rect.bottom < y) continue;
        if (!standalone && !snap && (rect.width < x || rect.height < y)) continue;
        // A normal conversation can itself sit inside a fixed application shell.
        // Never turn its message list into a locked pager.
        let pager = null;
        for (let el = video; el && el !== document.body; el = el.parentElement) {
          const style = getComputedStyle(el);
          if (vertical(style)) { pager = el; break; }
          if (scrollable(el, style)) {
            if (!standalone && !el.closest(modal) &&
                (style.position !== 'fixed' || el.matches('[role="log"], [role="grid"]'))) break;
            pager = el;
            break;
          }
          if (el === layer) return { video, layer };
        }
        if (pager) return { video, layer: pager, pager };
      }
    }
    return null;
  }

  function protectViewer(signal, standalone) {
    const capture = { signal, capture: true };
    const cancelable = { ...capture, passive: false };
    let player, frame, offset;

    function release() {
      if (player?.pager) {
        player.pager.removeEventListener('scroll', pin);
        player.pager.removeAttribute('data-eject-pager');
      }
      player = null;
    }

    // Overflow stops native momentum. Instagram can also set scrollTop itself.
    // Preserve the actual starting offset, including a clip in the middle.
    function pin() {
      const pager = player?.pager;
      if (pager && pager.scrollTop !== offset) pager.scrollTop = offset;
    }

    function refresh() {
      if (player) {
        const rect = player.video.getBoundingClientRect();
        if (player.layer.isConnected && player.layer.contains(player.video) &&
            rect.width && rect.height && (standalone || player.pager ||
            (rect.width >= innerWidth / 2 && rect.height >= innerHeight / 2))) return player;
        release();
      }
      player = findPlayer(standalone);
      if (player?.pager) {
        const { pager } = player;
        offset = pager.scrollTop;
        pager.setAttribute('data-eject-pager', '');
        pager.addEventListener('scroll', pin, { passive: true });
      }
      return player;
    }

    function schedule() {
      if (!frame) frame = requestAnimationFrame(() => { frame = 0; refresh(); });
    }
    schedule();
    signal.addEventListener('abort', () => {
      cancelAnimationFrame(frame);
      release();
    });
    window.addEventListener('play', event => {
      if (event.target instanceof HTMLVideoElement) schedule();
    }, capture);

    function inViewer(target) {
      if (!(target instanceof Element) ||
          target.closest('input, textarea, select, [contenteditable="true"], [role="slider"]')) return false;
      const current = refresh();
      if (!current && !standalone) return false;
      // A nested comments sheet scrolls independently of the clip behind it.
      for (let el = target; el && el !== document.body; el = el.parentElement) {
        if (el === current?.layer) break;
        const css = getComputedStyle(el);
        if (scrollable(el, css) && !vertical(css) && !el.contains(current?.video ?? null)) return false;
      }
      return true;
    }

    function stop(event) {
      if (event.cancelable) event.preventDefault();
      event.stopImmediatePropagation();
    }

    // Capture both iOS touch events and pointer-driven custom carousels.
    // Remember coordinates, since some engines reuse mutable Touch objects.
    function guardDrag(prefix) {
      let start, blocked;
      const point = event => event.touches ? event.touches[0] ?? event.changedTouches?.[0] : event;
      const reset = () => { start = null; blocked = false; };
      const verticalDrag = p => start && p &&
        Math.abs(start.y - p.clientY) > Math.max(3, Math.abs(start.x - p.clientX));
      window.addEventListener(prefix === 'touch' ? 'touchstart' : 'pointerdown', event => {
        reset();
        if (event.touches?.length > 1 || event.isPrimary === false || !inViewer(event.target)) return;
        const p = point(event);
        if (p) start = { x: p.clientX, y: p.clientY };
      }, { ...capture, passive: true });
      window.addEventListener(prefix + 'move', event => {
        if (!start) return;
        if (event.touches?.length > 1) return reset();
        if (blocked || verticalDrag(point(event))) {
          blocked = true;
          stop(event);
        }
      }, cancelable);
      window.addEventListener(prefix === 'touch' ? 'touchend' : 'pointerup', event => {
        if (blocked || verticalDrag(point(event))) stop(event);
        reset();
      }, cancelable);
      window.addEventListener(prefix + 'cancel', reset, capture);
    }
    guardDrag('touch');
    guardDrag('pointer');

    window.addEventListener('wheel', event => {
      if (event.deltaY && !event.ctrlKey && inViewer(event.target)) stop(event);
    }, cancelable);
    window.addEventListener('keydown', event => {
      if (['PageDown', 'PageUp', 'ArrowDown', 'ArrowUp', 'End', 'Home'].includes(event.key)
          && inViewer(event.target)) stop(event);
    }, capture);
    window.addEventListener('click', event => {
      if (!(event.target instanceof Element)) return;
      const button = event.target.closest('button, [role="button"], a');
      if (!button) return;
      const name = button.getAttribute('aria-label') || button.querySelector('svg')?.getAttribute('aria-label');
      if (/^(next|previous)( reel)?$/i.test(name) && inViewer(button)) stop(event);
    }, capture);

    return {
      schedule,
      releaseDetached() {
        if (player && (!player.video.isConnected || !player.layer.contains(player.video))) release();
      },
    };
  }
})();
