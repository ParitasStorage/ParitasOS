// Makes demo/index.html: the web page's demo as one file, which opens in any
// browser without a server (see README.md).
//
// The page is the real one, as the runtime serves it, with its scripts and
// styles put into it. What the server's demo answers is recorded from it, and
// static.js gives those answers. Two demos started some time apart tell which
// numbers in them are times: those that differ by as much.
import { mkdirSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { Demo, sleep } from '../../runtime/tools/web-tests/browser.mjs';
import { assets, fingerprint, here, page as OUT, read } from './assets.mjs';

const APART = 45;

// Runs in the page before its scripts: keeps the answers to what it asks.
const RECORDER = `(() => {
  const kept = window.__recorded = {};
  const ask = window.fetch.bind(window);
  window.fetch = async (url, options) => {
    const r = await ask(url, options);
    const method = ((options && options.method) || 'GET').toUpperCase();
    if (method === 'GET' && String(url).startsWith('/api/') && !String(url).startsWith('/api/console/output')) {
      const text = await r.clone().text();
      let body = text;
      try { body = JSON.parse(text); } catch {}
      if (!(url in kept)) kept[url] = { status: r.status, at: Date.now(), body };
    }
    return r;
  };
})()`;

// Looks at every page, and asks for what a click there would.
async function record(d) {
  await d.send('Page.addScriptToEvaluateOnNewDocument', { source: RECORDER });
  await d.load();
  await d.login();
  // The demo's clock is behind, to show that this is told.
  await d.js('post("/api/system/clock", { time: Math.round(Date.now() / 1000) }).then(() => 1)');
  // What was answered before that, and before the login, is asked again.
  await d.js('for (const k of Object.keys(window.__recorded)) delete window.__recorded[k]; Promise.all(["/api/session", "/api/system"].map((u) => fetch(u))).then(() => 1)');
  const routes = await d.js('[...new Set([...document.querySelectorAll("#menu a[data-route], .page-tabs a")].map((a) => a.getAttribute("href").slice(2)).concat(paritasActions.names().map(([to]) => to)))]');
  const { projects } = (await d.js('fetch("/api/docker").then((r) => r.json())')).docker;
  const { containers } = (await d.js('fetch("/api/docker/objects").then((r) => r.json())')).objects;
  const { machines } = (await d.js('fetch("/api/vms").then((r) => r.json())')).vms;
  const members = await d.js('lastStatus.status.members.map((m) => diskHref(m.name).slice(2))');
  const q = encodeURIComponent;
  for (const route of [...routes, ...members, ...projects.map((p) => `docker/stacks/${q(p.name)}`), ...containers.map((c) => `docker/containers/${q(c.name)}`), ...machines.map((m) => `vms/machines/${q(m.name)}`)]) {
    await d.go(route);
    await sleep(500);
  }
  const lines = await d.js('[...document.getElementById("docker-clogs-lines").options].map((o) => o.value)');
  const more = [
    '/api/history?range=hour', '/api/history?range=day', '/api/usage', ...['backup', 'media', 'isos'].map((s) => `/api/share/snapshots?share=${s}`), '/api/vms/images', '/api/packages', '/api/update/releases', '/api/hardware/kernel-log', '/api/diagnostics', '/api/logs', '/api/console', '/api/certificate', '/api/acme', '/api/transfers',
    ...projects.flatMap((p) => [`/api/docker/compose?name=${q(p.name)}`, `/api/docker/env?name=${q(p.name)}`, `/api/docker/logs?name=${q(p.name)}&lines=300`]),
    ...containers.flatMap((c) => lines.map((n) => `/api/docker/container/logs?name=${q(c.name)}&lines=${n}`)),
  ];
  await d.js(`(async () => { for (const u of ${JSON.stringify(more)}) await fetch(u); })()`, 60000);
  // Every folder of every place, and where its files are. The demo's pictures
  // are none that a browser could show.
  await d.js(`(async () => {
    const json = (u) => fetch(u).then((r) => r.json());
    const { roots } = await json('/api/files/roots');
    const todo = roots.map((r) => [r.place, '']);
    const seen = new Set();
    while (todo.length) {
      const [place, path] = todo.shift();
      if (seen.has(place + '|' + path) || seen.size > 400) continue;
      seen.add(place + '|' + path);
      const list = await json('/api/files/list?' + new URLSearchParams({ place, path }));
      for (const e of list.entries || []) {
        const full = path ? path + '/' + e.name : e.name;
        if (place.startsWith('share/')) await fetch('/api/files/where?' + new URLSearchParams({ place, path: full }));
        if (e.kind === 'dir') todo.push([place, full]);
      }
    }
  })()`, 120000);
  assertClean(d);
  return d.js('window.__recorded');
}

function assertClean(d) {
  if (d.errors.length) throw new Error(`the demo has script errors: ${d.errors.join('; ')}`);
}

// `a` with its times as offsets from `at`, when it was recorded. A time in the
// other demo's answer `b` is later by one of `gaps`, in seconds: how much later
// that demo was started, or asked.
function timed(a, b, at, gaps) {
  if (Number.isInteger(a) && Number.isInteger(b)) {
    const later = (unit) => gaps.some((g) => Math.abs((b - a) / unit - g) < 5);
    if (a > 1.5e9 && a < 2.5e9 && later(1)) return `\u0001s${a - Math.floor(at / 1000)}`;
    if (a > 1.5e12 && a < 2.5e12 && later(1000)) return `\u0001m${a - at}`;
    return a;
  }
  if (Array.isArray(a)) return a.map((v, i) => timed(v, Array.isArray(b) ? b[i] : undefined, at, gaps));
  if (a && typeof a === 'object') return Object.fromEntries(Object.entries(a).map(([k, v]) => [k, timed(v, b?.[k], at, gaps)]));
  return a;
}

const starts = [Date.now()];
const demos = [await Demo.open()];
try {
  await sleep(APART * 1000);
  starts.push(Date.now());
  demos.push(await Demo.open());
  const [a, b] = [await record(demos[0]), await record(demos[1])];
  const answers = {};
  for (const [url, r] of Object.entries(a)) {
    const other = b[url];
    const gaps = [(starts[1] - starts[0]) / 1000, other ? (other.at - r.at) / 1000 : 0];
    answers[url] = { status: r.status, body: timed(r.body, other?.body, r.at, gaps) };
  }
  mkdirSync(new URL('./', OUT), { recursive: true });
  const page = build(answers);
  writeFileSync(OUT, page);
  console.log(`${fileURLToPath(OUT)}: ${Object.keys(answers).length} answers, ${Math.round(page.length / 1024)} KiB`);
} finally {
  for (const d of demos) await d.close();
}

// The runtime's page, with everything it loads put into it.
function build(answers) {
  const asset = (name) => read(new URL(name, assets));
  // Neither may end the script it is in.
  const script = (code) => code.replace(/<\/(script)/gi, '<\\/$1').replace(/<!--/g, '<\\!--');
  let page = asset('index.html');
  const icon = `data:image/svg+xml;base64,${Buffer.from(asset('icon.svg')).toString('base64')}`;
  page = page.replaceAll('"/icon.svg"', () => `"${icon}"`);
  page = page.replace('<link rel="stylesheet" href="/style.css">', () => `<style>\n${asset('style.css')}\n${read(new URL('static.css', here))}</style>`);
  const later = [];
  page = page.replace(/<script src="\/([\w-]+\.js)"( defer)?><\/script>\n/g, (_, name, defer) => {
    const inline = `<script>\n${script(asset(name))}</script>\n`;
    if (!defer) return inline;
    later.push(inline);
    return '';
  });
  const policy = "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data: blob:; base-uri 'none'; form-action 'none'";
  const data = JSON.stringify(answers).replaceAll('<', '\\u003c');
  const head = [
    `<meta http-equiv="Content-Security-Policy" content="${policy}">`,
    `<meta name="paritas-assets" content="${fingerprint()}">`,
    '<!-- Made by tools/demo/make.mjs: change the runtime\'s page, and make this again. -->',
    `<script type="application/json" id="paritas-recorded">${data}</script>`,
    `<script>\n${script(read(new URL('static.js', here)))}</script>`,
  ].join('\n');
  page = page.replace(/<meta charset="[^"]*">\n/i, (m) => `${m}${head}\n`);
  page = page.replace('</body>', () => `${later.join('')}</body>`);
  if (!page.includes('paritas-recorded') || !later.length || /(src|href)="\/[\w-]+\.(js|css|svg)"/.test(page)) throw new Error('the page is not as expected: update make.mjs');
  return page;
}
