import assert from 'node:assert/strict';
import test from 'node:test';
import { withPage } from './browser.mjs';

const site = 'https://www.instagram.com';
const navigation = `
  <nav>
    <a id="tab" href="/reels/?source=nav">Watch</a>
    <button id="icon"><svg aria-label="Reels"></svg></button>
    <a id="search" href="/explore/">Explore</a>
  </nav>`;

async function check(page, hidden, visible) {
  for (const id of hidden) assert.equal(await page.locator('#' + id).isVisible(), false, id);
  for (const id of visible) assert.equal(await page.locator('#' + id).isVisible(), true, id);
}

test('removes Reel cards but keeps posts, videos, caption links, Stories and Explore', async t => {
  const page = await withPage(t, site + '/', navigation + `
    <article id="clip"><video></video><a href="/reel/Ab_c-1/"><time>Today</time></a></article>
    <article id="videoClip"><video></video><a href="/reels/ABC/">View reel</a></article>
    <article id="photo"><img>Photo <a href="/reels/ABC/">caption reference</a></article>
    <article id="movie"><video></video><a href="/p/ABC/">Video</a></article>
    <a id="story" href="/stories/alice/123/">Story</a>
    <a id="other" href="https://example.com/reels/">Other site</a>
    <a id="user" href="/reel_fan/">Reels fan</a>`);
  await check(page, ['tab', 'icon', 'clip', 'videoClip'], ['search', 'photo', 'movie', 'story', 'other', 'user']);
});

test('handles profile tabs, Explore badges, search results and recycled tiles', async t => {
  const page = await withPage(t, 'https://m.instagram.com/alice/', `
    <a id="profile" role="tab" href="/alice/reels/">Videos</a>
    <a id="tagged" href="/alice/tagged/">Tagged</a>
    <a id="badge" href="/p/A/"><svg aria-label="Clip"></svg>Clip</a>
    <a id="post" href="/p/B/"><svg aria-label="Carousel"></svg>Post</a>`);
  await check(page, ['profile', 'badge'], ['tagged', 'post']);
  await page.evaluate(() => {
    history.pushState({}, '', '/explore/search/');
    document.body.insertAdjacentHTML('beforeend',
      '<a id="tile" href="https://instagram.com/alice/reel/A/?utm=test">Video</a>');
  });
  await check(page, ['tile'], ['post']);
  await page.locator('#tile').evaluate(a => { a.href = '/p/123/'; });
  await check(page, [], ['tile']);
});

test('redirects the endless feed and profile Reels page across SPA transitions', async t => {
  const page = await withPage(t, site + '/', navigation);
  await page.evaluate(() => history.pushState({}, '', '/alice/reels/?feed=1'));
  await page.waitForURL(site + '/alice/', { timeout: 3000 });
  await page.evaluate(() => history.replaceState({}, '', '/reels/'));
  await page.waitForURL(site + '/', { timeout: 3000 });
});

const player = `
  <video style="position:fixed;inset:0;width:100vw;height:100vh"></video>
  <div id="overlay" style="position:fixed;inset:0"></div>
  <div id="comments" style="overflow-y:auto;height:100px"><div style="height:500px">Comments</div></div>
  <textarea id="input"></textarea>`;

async function swipe(page, selector, deltaY) {
  return page.locator(selector).evaluate((target, delta) => {
    function touch(type, y) {
      const event = new Event(type, { bubbles: true, cancelable: true });
      Object.defineProperty(event, 'touches', { value: [{ clientX: 100, clientY: y }] });
      return !target.dispatchEvent(event);
    }
    touch('touchstart', 200);
    const blocked = touch('touchmove', 200 + delta);
    touch('touchend', 200 + delta);
    return blocked;
  }, deltaY);
}

test('shared clip plays, vertical gestures are contained and comments can scroll', async t => {
  const page = await withPage(t, site + '/reels/AbC-1/?igsh=abc', player + `
    <article id="shared"><a href="/reels/AbC-1/"><time>Shared</time></a></article>
    <button id="next"><svg aria-label="Next"></svg></button>`);
  await check(page, ['next'], ['shared', 'comments']);
  assert.equal(await swipe(page, '#overlay', -80), true);
  assert.equal(await swipe(page, '#overlay', 80), true);
  assert.equal(await swipe(page, '#comments', -80), false);
  assert.equal(await swipe(page, '#input', -80), false);
  await page.evaluate(() => history.pushState({}, '', '/reel/AbC-1/'));
  assert.equal(await swipe(page, '#overlay', -80), true);
});

test('DMs keep shared links and scroll normally outside the full-screen viewer', async t => {
  const page = await withPage(t, site + '/direct/t/123/', navigation + player +
    '<a id="message" href="/reel/Abc/"><svg aria-label="Reels"></svg>Shared Reel</a>');
  await check(page, ['tab', 'icon'], ['message']);
  assert.equal(await swipe(page, '#overlay', -80), true);
  assert.equal(await swipe(page, '#overlay', 80), true);
  await page.locator('video').evaluate(video => { video.style.height = '120px'; });
  assert.equal(await swipe(page, '#overlay', -80), false);
  await page.evaluate(() => {
    document.querySelector('video').style.height = '100vh';
    history.pushState({}, '', '/stories/alice/123/');
  });
  assert.equal(await swipe(page, '#overlay', -80), false);
});

test('ignores lookalike domains', async t => {
  const page = await withPage(t, 'https://fake.instagram.com/', navigation);
  await check(page, [], ['tab', 'icon', 'search']);
});

test('guards trackpad and keyboard advances while leaving form controls usable', async t => {
  const page = await withPage(t, 'https://instagram.com/reel/XY123/', player);
  const results = await page.evaluate(() => {
    const options = { bubbles: true, cancelable: true };
    return [
      document.body.dispatchEvent(new WheelEvent('wheel', { ...options, deltaY: 100 })),
      document.body.dispatchEvent(new KeyboardEvent('keydown', { ...options, key: 'ArrowDown' })),
      document.querySelector('textarea').dispatchEvent(
        new KeyboardEvent('keydown', { ...options, key: 'ArrowDown' })),
    ];
  });
  assert.deepEqual(results, [false, false, true]);
});

test('an ordinary video with a Reel mentioned in its caption stays visible', async t => {
  const page = await withPage(t, site + '/', `
    <article id="video"><a href="/p/Cat/"><video></video></a>
      <span>See also <a href="/reel/Dog/">this clip</a></span>
    </article>
    <article id="reel"><a href="/reel/Dog/"><video></video></a></article>`);
  await check(page, ['reel'], ['video']);
});

test('an inline portrait attachment cannot trap a person in a DM conversation', async t => {
  const page = await withPage(t, site + '/direct/t/1/', `
    <section style="overflow-y:auto;height:100vh">
      <video style="height:90vh;width:90vw"></video>
      <div id="conversation" style="height:100vh">Other messages</div>
    </section>`);
  assert.equal(await swipe(page, '#conversation', -90), false);
});

test('a viewer cannot advance to a second Reel using a route change', async t => {
  const page = await withPage(t, site + '/reel/OnlyOne/', player);
  await page.evaluate(() => history.replaceState(null, '', '/reels/Another/'));
  await page.waitForURL(site + '/reel/OnlyOne/', { timeout: 2000 });
  await page.evaluate(() => history.pushState(null, '', '/direct/inbox/'));
  await page.evaluate(() => history.pushState(null, '', '/reels/Another/'));
  assert.equal(new URL(page.url()).pathname, '/reels/Another/');
});

test('a share token resolves to the real clip before viewer containment starts', async t => {
  const page = await withPage(t, site + '/share/reel/Token/', player);
  await page.evaluate(() => history.replaceState(null, '', '/reel/Canonical/'));
  await page.evaluate(() => history.replaceState(null, '', '/reel/Other/'));
  await page.waitForURL(site + '/reel/Canonical/', { timeout: 2000 });
});

test('a DM viewer stops Next taps, and closing it restores ordinary controls', async t => {
  const page = await withPage(t, site + '/direct/t/123/', player +
    '<button id="next" aria-label="Next">Next</button>');
  const next = () => page.locator('#next').evaluate(button =>
    button.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true })));
  assert.equal(await next(), false);
  await page.locator('video').evaluate(video => video.remove());
  assert.equal(await next(), true);
  await page.evaluate(() => history.pushState(null, '', '/explore/'));
  assert.equal(await swipe(page, '#overlay', -80), false);
});

const reelPager = `
  <style>
    body { margin: 0; }
    #pager { position: fixed; inset: 0; scroll-snap-type: y mandatory; overflow-y: auto; }
    #pager article { height: 100vh; scroll-snap-align: start; position: relative; }
    #pager video { width: 100%; height: 100%; pointer-events: none; }
    #glass { position: absolute; inset: 0; }
  </style>
  <div id="pager" role="dialog">
    <article id="sent"><video></video><div id="glass"></div></article>
    <article id="more"><video></video></article>
  </div>`;

test('a DM Reel stays on the sent video when the pager scrolls without changing URL', async t => {
  const page = await withPage(t, site + '/direct/t/123/', reelPager);
  const visible = await page.evaluate(async () => {
    const pager = document.querySelector('#pager');
    const frame = () => new Promise(requestAnimationFrame);
    await frame();
    await frame();
    pager.scrollTop += pager.clientHeight;
    await frame();
    await frame();
    return document.elementFromPoint(innerWidth / 2, innerHeight / 2)?.closest('article')?.id;
  });
  assert.equal(visible, 'sent');
});

test('a DM Reel accepts no swipes through a transparent control layer', async t => {
  const page = await withPage(t, site + '/direct/t/123/', reelPager);
  assert.equal(await swipe(page, '#glass', -75), true);
  assert.equal(await swipe(page, '#glass', 75), true);
});

test('closing a DM player releases the chat and the next attachment can start in the middle', async t => {
  const page = await withPage(t, site + '/direct/t/123/', '<div id="chat">Conversation</div>' + reelPager);
  await page.locator('#pager').evaluate(node => node.remove());
  assert.equal(await swipe(page, '#chat', -120), false);
  await page.evaluate(html => {
    document.body.insertAdjacentHTML('beforeend', html);
    const pager = document.querySelector('#pager');
    pager.scrollTop = pager.clientHeight;
  }, reelPager);
  assert.equal(await swipe(page, '#more', 80), true);
  const visible = await page.evaluate(async () => {
    document.querySelector('#pager').scrollTop = 0;
    await new Promise(requestAnimationFrame);
    await new Promise(requestAnimationFrame);
    return document.elementFromPoint(innerWidth / 2, innerHeight / 2).closest('article').id;
  });
  assert.equal(visible, 'more');
  await page.evaluate(() => history.pushState({}, '', '/explore/'));
  assert.equal(await page.locator('#pager').evaluate(el => getComputedStyle(el).overflowY), 'auto');
});

test('shared tokens, narrow players and nested comments keep their own scroll boundaries', async t => {
  const page = await withPage(t, site + '/share/reel/token/', reelPager.replace('width: 100%; height: 100%', 'width: 60%; height: 60%; margin: 20vh 20%'));
  await page.locator('#glass').evaluate(el => {
    el.innerHTML = '<section id="comments" style="height:90px;overflow-y:auto"><p style="height:800px">Read more</p></section><input id="seek" type="range">';
  });
  assert.equal(await swipe(page, '#glass', 80), true);
  assert.equal(await swipe(page, '#comments', -80), false);
  assert.equal(await swipe(page, '#seek', 80), false);
  assert.equal(await page.locator('#comments').evaluate(el => (el.scrollTop = 65, el.scrollTop)), 65);
});

test('neither previous nor next works by trackpad, arrow key or tap in a DM viewer', async t => {
  const page = await withPage(t, site + '/direct/t/12/', reelPager);
  const allowed = await page.locator('#glass').evaluate(el => {
    const opts = { bubbles: true, cancelable: true };
    const click = label => {
      const button = document.createElement('button');
      button.setAttribute('aria-label', label);
      el.append(button);
      return button.dispatchEvent(new MouseEvent('click', opts));
    };
    return [
      ...[-120, 120].map(deltaY => el.dispatchEvent(new WheelEvent('wheel', { ...opts, deltaY }))),
      ...['ArrowUp', 'ArrowDown', 'PageUp', 'Home', 'End', 'Escape'].map(key =>
        el.dispatchEvent(new KeyboardEvent('keydown', { ...opts, key }))),
      ...['Previous', 'Next reel', 'Close', 'Play'].map(click)
    ];
  });
  assert.deepEqual(allowed, [false, false, false, false, false, false, false, true, false, false, true, true]);
});

test('pointer drags cannot load a new clip and a cancelled gesture leaves taps usable', async t => {
  const page = await withPage(t, site + '/direct/t/42/', reelPager);
  const delivered = await page.locator('#glass').evaluate(target => {
    const fire = (type, x, y) => target.dispatchEvent(new PointerEvent('pointer' + type, {
      pointerType: 'touch', isPrimary: true, clientX: x, clientY: y, bubbles: true, cancelable: true,
    }));
    fire('down', 110, 200);
    const up = fire('move', 110, 120);
    const reverse = fire('move', 110, 220);
    fire('cancel', 110, 200);
    const tap = fire('down', 110, 200) && fire('up', 110, 200);
    fire('down', 110, 200);
    const scrub = fire('move', 200, 202) && fire('up', 210, 202);
    return [up, reverse, tap, scrub];
  });
  assert.deepEqual(delivered, [false, false, true, true]);
});

test('a plain scrolling player under a modal still locks, then releases when the video is removed', async t => {
  const page = await withPage(t, site + '/direct/t/7/', `
    <div role="dialog" style="position:fixed;inset:0">
      <section id="list" style="height:100%;overflow-y:auto">
        <video style="width:100%;height:90vh"></video>
        <div style="height:110vh">More</div>
      </section>
    </div>`);
  assert.equal(await swipe(page, '#list', -90), true);
  assert.equal(await page.locator('#list').evaluate(el => getComputedStyle(el).overflowY), 'hidden');
  await page.locator('video').evaluate(el => el.remove());
  assert.equal(await page.locator('#list').evaluate(el => getComputedStyle(el).overflowY), 'auto');
  assert.equal(await swipe(page, '#list', -90), false);
});

test('a fixed ordinary chat can scroll past an inline attachment', async t => {
  const page = await withPage(t, site + '/direct/t/7/', `
    <section id="thread" role="log" style="position:fixed;inset:0;overflow-y:auto">
      <video style="width:80%;height:90vh"></video>
      <div style="height:200vh">History</div>
    </section>`);
  assert.equal(await swipe(page, '#thread', 100), false);
  assert.equal(await page.locator('#thread').evaluate(el => getComputedStyle(el).overflowY), 'auto');
});
