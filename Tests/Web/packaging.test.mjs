import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

test('the Safari extension and standalone scripts target the same sites at document start', async () => {
  const manifest = JSON.parse(await readFile(new URL('../../Safari/manifest.json', import.meta.url)));
  assert.equal(manifest.content_scripts.length, 2);
  for (const { matches, js, run_at } of manifest.content_scripts) {
    assert.equal(run_at, 'document_start');
    assert.equal(js.length, 1);
    assert.match(js[0], /^(youtube|instagram)\.user\.js$/);
    const source = await readFile(new URL('../../Filters/' + js[0], import.meta.url), 'utf8');
    assert.deepEqual([...source.matchAll(/^\/\/ @match\s+(\S+)$/gm)].map(match => match[1]), matches);
    assert.match(source, /^\/\/ @run-at\s+document-start$/m);
  }
});
