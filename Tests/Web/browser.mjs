import assert from 'node:assert/strict';
import { after } from 'node:test';
import { fileURLToPath } from 'node:url';
import { webkit } from 'playwright';

let browser;
after(async () => (await browser)?.close());

// Each test has isolated storage. No fixture request ever leaves this process.
export async function withPage(t, url, body) {
  browser ??= webkit.launch();
  const page = await (await browser).newPage({
    viewport: { width: 390, height: 844 },
    isMobile: true,
    hasTouch: true,
    serviceWorkers: 'block',
  });
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  t.after(async () => {
    await page.close();
    assert.deepEqual(errors, []);
  });
  const { hostname } = new URL(url);
  const filter = hostname.split('.').at(-2);
  await page.addInitScript({ path: fileURLToPath(new URL(`../../Filters/${filter}.user.js`, import.meta.url)) });
  await page.route('**/*', route => {
    const request = route.request();
    if (request.isNavigationRequest() && new URL(request.url()).hostname === hostname) {
      return route.fulfill({
        contentType: 'text/html',
        body: `<!doctype html><meta name="viewport" content="width=device-width"><body>${body}</body>`,
      });
    }
    return route.abort();
  });
  await page.goto(url);
  return page;
}
