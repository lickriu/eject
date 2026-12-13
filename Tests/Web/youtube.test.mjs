import assert from 'node:assert/strict';
import test from 'node:test';
import { withPage } from './browser.mjs';

const mobile = 'https://m.youtube.com';

test('mobile home, subscriptions and channel tabs keep ordinary content', async t => {
  const page = await withPage(t, mobile + '/feed/subscriptions', `
    <ytm-pivot-bar-item-renderer><div class="pivot-shorts">Clips</div></ytm-pivot-bar-item-renderer>
    <ytm-pivot-bar-item-renderer>Subscriptions</ytm-pivot-bar-item-renderer>
    <yt-tab-shape tab-title="Shorts">Shorts</yt-tab-shape>
    <yt-tab-shape tab-title="Videos">Videos</yt-tab-shape>
    <ytm-chip-cloud-chip-renderer><button aria-label="Shorts">Filter</button></ytm-chip-cloud-chip-renderer>
    <ytm-rich-section-renderer>Header<ytm-shorts-lockup-view-model>Short</ytm-shorts-lockup-view-model></ytm-rich-section-renderer>
    <ytm-item-section-renderer>
      <ytm-reel-shelf-renderer>Clips</ytm-reel-shelf-renderer>
      <ytm-video-with-context-renderer>Short<ytm-thumbnail-overlay-time-status-renderer data-style="SHORTS"></ytm-thumbnail-overlay-time-status-renderer></ytm-video-with-context-renderer>
      <ytm-video-with-context-renderer><a href="/watch?v=a">Shorts documentary</a></ytm-video-with-context-renderer>
    </ytm-item-section-renderer>
    <ytm-comment-renderer><a href="/shorts/shared">Comment</a></ytm-comment-renderer>
  `);
  assert.equal(await visibleText(page), 'Subscriptions Videos Shorts documentary Comment');
});

test('desktop guide, search results and recommendations hide only Shorts', async t => {
  const page = await withPage(t, 'https://www.youtube.com/results?search_query=shorts', `
    <ytd-guide-entry-renderer><a href="/shorts">Clips</a></ytd-guide-entry-renderer>
    <ytd-mini-guide-entry-renderer aria-label="Shorts">Clips</ytd-mini-guide-entry-renderer>
    <ytd-rich-section-renderer>Title<ytd-rich-shelf-renderer is-shorts>Clips</ytd-rich-shelf-renderer></ytd-rich-section-renderer>
    <grid-shelf-view-model>Title<ytm-shorts-lockup-view-model-v2>Clip</ytm-shorts-lockup-view-model-v2></grid-shelf-view-model>
    <ytd-video-renderer><a href="/watch?v=abc">Film</a><div id="description"><a href="/shorts/shared">Link</a></div></ytd-video-renderer>
    <ytd-video-renderer><a href="/shorts/abc">Clip</a></ytd-video-renderer>
    <ytd-compact-video-renderer>Clip<span overlay-style="SHORTS"></span></ytd-compact-video-renderer>
    <yt-lockup-view-model><a href="https://m.youtube.com/shorts/abc">Clip</a></yt-lockup-view-model>
    <yt-lockup-view-model><a href="/watch?v=abc&next=/shorts/abc">Next</a></yt-lockup-view-model>
    <ytd-rich-item-renderer><ytd-post-renderer><a href="/shorts/abc">Post</a></ytd-post-renderer></ytd-rich-item-renderer>
  `);
  assert.equal(await visibleText(page), 'Film Link Next Post');
});

async function visibleText(page) {
  return (await page.locator('body').innerText()).trim().replace(/\s+/g, ' ');
}

test('late and recycled cards respond to href changes in a mixed shelf', async t => {
  const page = await withPage(t, mobile + '/', '<grid-shelf-view-model>Mixed</grid-shelf-view-model>');
  await page.locator('grid-shelf-view-model').evaluate(shelf => {
    shelf.innerHTML += `
      <ytm-rich-item-renderer><a href="/watch?v=1">Movie</a></ytm-rich-item-renderer>
      <ytm-shorts-lockup-view-model-v2>Clip</ytm-shorts-lockup-view-model-v2>
      <ytm-rich-item-renderer><a id="link" href="/shorts/2">Recycled</a></ytm-rich-item-renderer>`;
  });
  assert.equal(await visibleText(page), 'Mixed Movie');
  await page.locator('#link').evaluate(link => { link.href = '/watch?v=2'; });
  assert.equal(await visibleText(page), 'Mixed Movie Recycled');
});

test('shared Shorts play in watch with the original timestamp and fragment', async t => {
  const page = await withPage(t, mobile + '/shorts/aB_9-z/?t=22&v=other&si=xyz#chapter', 'Player');
  await page.waitForURL(mobile + '/watch?t=22&v=aB_9-z&si=xyz#chapter');
});

for (const [from, to] of [
  ['/shorts', '/'],
  ['/@creator/shorts/', '/@creator/videos'],
  ['/channel/UC123/shorts', '/channel/UC123/videos'],
]) {
  test(`SPA navigation from ${from} goes to ${to}`, async t => {
    const page = await withPage(t, mobile + '/feed/subscriptions', 'Subscriptions');
    await page.evaluate(path => {
      history.pushState(null, '', path);
      document.dispatchEvent(new Event('yt-navigate-finish'));
    }, from);
    await page.waitForURL(mobile + to);
  });
}

test('other subdomains are untouched', async t => {
  const page = await withPage(t, 'https://music.youtube.com/shorts/abc', '<ytm-reel-shelf-renderer>Music</ytm-reel-shelf-renderer>');
  assert.equal(await visibleText(page), 'Music');
  assert.equal(page.url(), 'https://music.youtube.com/shorts/abc');
});

test('a history update alone redirects once and Back returns to the original video', async t => {
  const original = 'https://youtube.com/watch?v=abc&next=/shorts/keep';
  const page = await withPage(t, original, 'Player');
  assert.equal(page.url(), original);
  await page.evaluate(() => history.pushState(null, '', '/shorts/new'));
  await page.waitForURL('https://youtube.com/watch?v=new');
  await page.goBack();
  assert.equal(page.url(), original);
});

test('a mixed shelf keeps playlists, posts and videos with absolute links', async t => {
  const page = await withPage(t, mobile + '/', `
    <grid-shelf-view-model>
      <ytm-shorts-lockup-view-model>Clip</ytm-shorts-lockup-view-model>
      <ytm-rich-item-renderer><a href="https://m.youtube.com/watch?v=game">Movie</a></ytm-rich-item-renderer>
    </grid-shelf-view-model>
    <ytm-rich-section-renderer>
      <ytm-shorts-lockup-view-model>Clip</ytm-shorts-lockup-view-model>
      <a href="/playlist?list=PL1">Playlist</a>
      <ytm-post-renderer>Community</ytm-post-renderer>
    </ytm-rich-section-renderer>`);
  assert.equal(await visibleText(page), 'Movie Playlist Community');
});
