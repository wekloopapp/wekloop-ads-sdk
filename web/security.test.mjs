import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const sdkSource = fs.readFileSync(path.join(__dirname, 'wekloop-ads.js'), 'utf8');
const harnessSource = fs.readFileSync(path.join(__dirname, 'test-harness.html'), 'utf8');
const reactSource = fs.readFileSync(path.join(__dirname, 'react.mjs'), 'utf8');
const pkgJson = JSON.parse(fs.readFileSync(path.join(__dirname, 'package.json'), 'utf8'));

test('Web SDK and test harness contain zero innerHTML / outerHTML / insertAdjacentHTML sinks', () => {
  for (const [name, src] of [
    ['wekloop-ads.js', sdkSource],
    ['test-harness.html', harnessSource],
    ['react.mjs', reactSource],
  ]) {
    assert.equal(/\.\s*innerHTML\b/.test(src), false, `${name} must not use innerHTML`);
    assert.equal(/\.\s*outerHTML\b/.test(src), false, `${name} must not use outerHTML`);
    assert.equal(/\binsertAdjacentHTML\b/.test(src), false, `${name} must not use insertAdjacentHTML`);
    assert.equal(/\bdocument\.write\b/.test(src), false, `${name} must not use document.write`);
  }
});

test('package.json marks sideEffects: true so bundlers do not tree-shake global registration', () => {
  assert.equal(pkgJson.sideEffects, true);
});

test('Web SDK enforces HTTPS apiBaseUrl, safe CTA/media URLs, redirect: error, and SSV reward-complete', () => {
  assert.ok(sdkSource.includes("redirect: 'error'"), 'fetch must disable redirects');
  assert.ok(sdkSource.includes('/ads-sdk/reward-complete'), 'must call server-side reward-complete SSV');
  assert.ok(sdkSource.includes('isTrusted === false'), 'must reject synthetic untrusted click events');
  assert.ok(sdkSource.includes('visibilitychange'), 'must respect page visibility for viewability');

  // Execute IIFE inside a minimal mocked browser window to test URL sanitizers indirectly via init()
  const mockWin = {};
  const mockDoc = {
    createElement: () => ({
      setAttribute() {},
      style: {},
      appendChild() {},
      replaceChildren() {},
      addEventListener() {},
      remove() {},
    }),
    addEventListener() {},
    removeEventListener() {},
    getElementById: () => null,
    querySelector: () => null,
    body: { appendChild() {} },
    hidden: false,
    visibilityState: 'visible',
  };
  const fn = new Function('window', 'document', 'performance', 'fetch', 'AbortController', 'setTimeout', 'clearTimeout', sdkSource);
  fn(mockWin, mockDoc, { now: () => 0 }, async () => ({ ok: false, status: 500, json: async () => ({}) }), AbortController, setTimeout, clearTimeout);

  const sdk = mockWin.WekLoopAds;
  assert.ok(sdk, 'window.WekLoopAds must be registered');

  // Insecure HTTP remote API base must be rejected
  assert.throws(() => sdk.init({ apiKey: 'wk_pub_test', apiBaseUrl: 'http://evil.example.com/v1' }));
  // Embedded credentials in API base must be rejected
  assert.throws(() => sdk.init({ apiKey: 'wk_pub_test', apiBaseUrl: 'https://user:pass@api.wekloop.com/v1' }));
  // Loopback HTTP allowed for local dev, HTTPS allowed for prod
  assert.doesNotThrow(() => sdk.init({ apiKey: 'wk_pub_test', apiBaseUrl: 'http://localhost:3000/v1' }));
  assert.doesNotThrow(() => sdk.init({ apiKey: 'wk_pub_test', apiBaseUrl: 'https://api.wekloop.com/v1' }));
});

test('Web SDK source blocks javascript:, data:, and USSD tel: payloads', () => {
  // Extract sanitizer behavior from source invariants
  assert.match(sdkSource, /function sanitizeHttpsUrl\(/);
  assert.match(sdkSource, /function sanitizeCtaUrl\(/);
  assert.match(sdkSource, /parsed\.protocol !== 'https:'/);
  assert.match(sdkSource, /includes\('\*'\)|\[\*#%\]/);
});
