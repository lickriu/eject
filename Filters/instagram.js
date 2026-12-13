(() => {
  'use strict';

  const instagram = /^(?:(?:www|m)\.)?instagram\.com$/;
  if (window !== window.top || !instagram.test(location.hostname)) return;

  const feed = /^\/(?:(?!stories\/|p\/|direct\/)([\w.]+)\/)?reels?\/?$/i;
  const clip = /^\/(?:(?!stories\/|p\/|direct\/)[\w.]+\/)?reels?\/[\w-]+\/?$/i;
  const direct = /^\/direct(?:\/|$)/;
  const style = document.createElement('style');
  // A caption can mention a clip. Look for the card's media or timestamp
  // before hiding an article, and keep attachments in the viewer and DMs.
  style.textContent = `
    a[data-eject-feed],
    :is(html[data-eject-view="browse"], nav, [role="navigation"], [role="tablist"])
    :is(a, button, [role="tab"], [role="button"], [role="link"]):is(
      [aria-label="Reels" i], :has(svg[aria-label="Reels" i])
    ),
    html[data-eject-view="browse"] :is(
      a[data-eject-clip]:not(article a),
      article:has(a[data-eject-clip] :is(time, img, video)),
      article:has(video):has(a[data-eject-clip]):not(:has(a[href*="/p/"] time)),
      a:has(svg:is([aria-label="Clip" i], [aria-label="Reel" i])),
      [role="link"]:has(svg:is([aria-label="Clip" i], [aria-label="Reel" i]))
    ),
    html[data-eject-view="clip"] :is(button, [role="button"]):is(
      [aria-label="Next" i], :has(svg[aria-label="Next" i])
    ) {
      display: none !important;
    }
  `;

  function mark(anchor) {
    const local = instagram.test(anchor.hostname);
    anchor.toggleAttribute('data-eject-feed', local && feed.test(anchor.pathname));
    anchor.toggleAttribute('data-eject-clip', local && clip.test(anchor.pathname));
  }

  let lastPath;
  function updateRoute() {
    const path = location.pathname;
    if (path === lastPath) return;
    lastPath = path;
    const match = feed.exec(path);
    if (match) {
      location.replace(match[1] ? '/' + match[1] + '/' : '/');
      return;
    }
    document.documentElement.dataset.ejectView = clip.test(path) ? 'clip'
      : direct.test(path) || path.startsWith('/stories/') ? 'shared' : 'browse';
  }

  // Observe new subtrees and recycled links only. In an isolated world,
  // rewriting history.pushState would miss calls from Instagram's own scripts.
  const candidate = 'a[href*="reel" i], a[data-eject-clip], a[data-eject-feed]';
  function scan(node) {
    if (node.nodeType !== Node.ELEMENT_NODE) return;
    if (node.matches(candidate)) mark(node);
    node.querySelectorAll(candidate).forEach(mark);
  }
  const observer = new MutationObserver(records => {
    if (!document.documentElement) return;
    if (!style.isConnected) (document.head || document.documentElement).append(style);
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
    (document.head || document.documentElement).append(style);
    updateRoute();
    scan(document.documentElement);
  }
  window.addEventListener('pageshow', updateRoute);
  window.addEventListener('popstate', updateRoute);
  if (window.navigation) navigation.addEventListener('currententrychange', updateRoute);
  else setInterval(updateRoute, 500);

  // Instagram can open a viewer above a conversation without changing URL.
  // Check geometry once per gesture, including when the tap hits an overlay.
  function inViewer(target) {
    const dm = direct.test(location.pathname);
    if (!dm && !clip.test(location.pathname)) return false;
    if (target.closest('input, textarea, [contenteditable="true"]')) return false;
    if (dm) {
      const fullScreen = Array.from(document.querySelectorAll('video')).some(video => {
        const rect = video.getBoundingClientRect();
        return Math.min(innerHeight, rect.bottom) - Math.max(0, rect.top) >= innerHeight * 0.7
          && Math.min(innerWidth, rect.right) - Math.max(0, rect.left) >= innerWidth * 0.7;
      });
      if (!fullScreen) return false;
    }

    // Leave nested scroll surfaces such as the comments sheet alone.
    for (let el = target; el && el !== document.body; el = el.parentElement) {
      if (el.scrollHeight <= el.clientHeight) continue;
      const css = getComputedStyle(el);
      if (/auto|scroll/.test(css.overflowY) && css.scrollSnapType === 'none'
          && !el.querySelector('video')) return false;
    }
    return true;
  }

  let start;
  window.addEventListener('touchstart', event => {
    start = event.touches.length === 1 && inViewer(event.target) ? event.touches[0] : null;
  }, { capture: true, passive: true });

  window.addEventListener('touchmove', event => {
    if (!start || event.touches.length !== 1) return;
    const point = event.touches[0];
    if (start.clientY - point.clientY <= Math.abs(point.clientX - start.clientX)) return;
    event.preventDefault();
    event.stopImmediatePropagation();
  }, { capture: true, passive: false });

  window.addEventListener('wheel', event => {
    if (event.deltaY <= 0 || event.ctrlKey || !inViewer(event.target)) return;
    event.preventDefault();
    event.stopImmediatePropagation();
  }, { capture: true, passive: false });

  window.addEventListener('keydown', event => {
    if (!['PageDown', 'ArrowDown', 'End'].includes(event.key) || !inViewer(event.target)) return;
    event.preventDefault();
    event.stopImmediatePropagation();
  }, true);
})();
