// The static demo in a real browser, opened as a file: every page of its menu
// opens and fits, nothing is asked of any server, and it is as new as the
// runtime's page (see README.md).
import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';
import { Demo, sleep } from '../../runtime/tools/web-tests/browser.mjs';
import { fingerprint, page, read } from './assets.mjs';

let d;
const asked = [];
before(async () => {
  d = await Demo.open();
  const heard = d.heard.bind(d);
  d.heard = (m) => {
    const url = m.method === 'Network.requestWillBeSent' ? m.params.request.url : '';
    if (/^https?:/.test(url)) asked.push(url);
    heard(m);
  };
  await d.send('Network.enable');
  d.url = page.href;
  await d.load();
});
after(() => d?.close());

test('it is made of the page as it is now', () => {
  const made = read(page).match(/<meta name="paritas-assets" content="(\w+)">/)?.[1];
  assert.equal(made, fingerprint(), 'the page has changed: node tools/demo/make.mjs');
});

test('every page of the menu opens and fits, on a computer and a phone', { timeout: 240000 }, async () => {
  assert.equal(await d.js('session.logged_in && !document.body.classList.contains("gated")'), true);
  const routes = await d.js('[...new Set([...document.querySelectorAll("#menu a[data-route], .page-tabs a")].map((a) => a.getAttribute("href").slice(2)).concat(paritasActions.names().map(([to]) => to)))]');
  assert.ok(routes.length > 25);
  for (const [width, height] of [[1440, 950], [390, 844]]) {
    await d.size(width, height);
    for (const route of routes) {
      await d.go(route);
      await sleep(350);
      const p = await d.js(`(() => { const p = [...document.querySelectorAll('.page')].find((p) => !p.hidden); return { route: p.dataset.page, text: p.innerText, width: document.documentElement.scrollWidth }; })()`);
      assert.equal(p.route, route.replace(/^(storage\/actions)\/.*/, '$1'));
      assert.ok(p.text.length > 60, `${route} is empty`);
      assert.doesNotMatch(p.text, /does not have that|\u0001|NaN|undefined/, route);
      assert.ok(p.width <= width, `${route} is ${p.width} wide in a window of ${width}`);
    }
  }
  await d.size(1440, 950);
});

test('what lies deeper is there too: a disk, a stack, a container, a machine, a folder', async () => {
  for (const [route, words] of [['disk/disk1', /SMART|health/i], ['docker/stacks/media', /jellyfin/], ['docker/containers/media-jellyfin-1', /8096/], ['vms/machines/windows', /TPM/], ['files/share%2Fmedia', /\w+/]]) {
    await d.go(route);
    await sleep(500);
    const text = await d.js(`[...document.querySelectorAll('.page')].find((p) => !p.hidden).innerText`);
    assert.match(text, words, route);
    assert.doesNotMatch(text, /does not have that/, route);
  }
});

test('times are as long ago as they were', async () => {
  await d.go('notifications');
  await sleep(400);
  assert.match(await d.js(`[...document.querySelectorAll('.page')].find((p) => !p.hidden).innerText`), /\d+ (minutes?|hours?|days?) ago/);
});

test('a change is refused, in words, and logging out and in works', async () => {
  const [ok, body] = await d.js('post("/api/check", { action: "start" })');
  assert.equal(ok, false);
  assert.match(body.error, /nothing can be changed/);
  await d.js('logout().then(() => 1)').catch(() => {});
  await d.until('document.body.classList.contains("gated") && !document.getElementById("login-form").hidden');
  await d.js('document.getElementById("login-password").value = "demo"; document.getElementById("login-form").requestSubmit()');
  await d.until('!document.body.classList.contains("gated")');
});

test('nothing went wrong in its scripts, and nothing was asked of a server', () => {
  assert.deepEqual(d.errors, []);
  assert.deepEqual(asked, []);
});
