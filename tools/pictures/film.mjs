// Films what is done on the web page's demo, frame by frame: with a pointer
// that is seen, and each frame's time given rather than measured, so that a
// film is the same however fast the computer is.
import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { Demo, sleep } from '../../runtime/tools/web-tests/browser.mjs';

export const [WIDTH, HEIGHT] = [1120, 700];

// The pointer is a popover, shown again before each frame, so that it lies over
// dialogs opened since.
const POINTER = `(() => {
  const p = document.createElement('div');
  p.id = 'film-pointer';
  p.popover = 'manual';
  p.style.cssText = 'position:fixed;margin:0;padding:0;border:0;background:none;overflow:visible;width:34px;height:34px;inset:auto;pointer-events:none';
  const xmlns = 'http://www.w3.org/2000/svg';
  const svg = document.createElementNS(xmlns, 'svg');
  svg.setAttribute('viewBox', '0 0 34 34');
  svg.setAttribute('width', '34');
  svg.style.overflow = 'visible';
  const ring = document.createElementNS(xmlns, 'circle');
  for (const [k, v] of [['cx', 4], ['cy', 3], ['r', 0], ['fill', 'rgb(91 75 214 / 0.28)'], ['stroke', '#5b4bd6'], ['stroke-width', 2]]) ring.setAttribute(k, v);
  const arrow = document.createElementNS(xmlns, 'path');
  arrow.setAttribute('d', 'M4 3 L4 25 L9.6 20 L13.2 28.4 L17.2 26.7 L13.7 18.5 L21 18 Z');
  arrow.setAttribute('fill', '#111');
  arrow.setAttribute('stroke', '#fff');
  arrow.setAttribute('stroke-width', '1.8');
  svg.append(ring, arrow);
  p.append(svg);
  document.body.append(p);
  window.filmPointer = (x, y, r) => {
    p.style.left = (x - 4) + 'px';
    p.style.top = (y - 3) + 'px';
    ring.setAttribute('r', r);
    if (p.matches(':popover-open')) p.hidePopover();
    p.showPopover();
  };
})()`;

export class Film {
  static async open(name, folder, { menu = false } = {}) {
    const f = new Film();
    f.name = name;
    f.folder = join(folder, name);
    mkdirSync(f.folder, { recursive: true });
    f.frames = [];
    [f.x, f.y] = [WIDTH * 0.62, HEIGHT * 0.55];
    f.d = await Demo.open();
    await f.d.load();
    await f.d.login();
    await f.d.size(WIDTH, HEIGHT);
    // The demo's clock is behind, to show that this is told.
    await f.d.js('post("/api/system/clock", { time: Math.round(Date.now() / 1000) }).then(() => 1)');
    await f.d.load();
    // The menu narrow, for more of the page.
    if (!menu) await f.d.click('#side-toggle');
    await f.d.js(POINTER);
    return f;
  }

  // One frame, shown for `ms`.
  async shot(ms, ring = 0) {
    await this.d.js(`window.filmPointer(${this.x}, ${this.y}, ${ring})`);
    const { data } = await this.d.send('Page.captureScreenshot', { format: 'png' });
    const file = `${String(this.frames.length).padStart(4, '0')}.png`;
    writeFileSync(join(this.folder, file), Buffer.from(data, 'base64'));
    this.frames.push([file, ms]);
  }

  // Where the pointer goes: `what` is a selector, or [selector, text] for the
  // one of those that says it.
  find(what) {
    const [selector, text] = Array.isArray(what) ? what : [what, null];
    return `(() => { const all = [...document.querySelectorAll(${JSON.stringify(selector)})].filter((e) => e.getClientRects().length); const e = ${text === null ? 'all[0]' : `all.find((e) => e.textContent.trim().startsWith(${JSON.stringify(text)}))`}; if (!e) throw new Error('nothing to film at ' + ${JSON.stringify(String(what))}); return e; })()`;
  }

  async to(what) {
    const e = this.find(what);
    const at = () => this.d.js(`(() => { const r = ${e}.getBoundingClientRect(); return [r.left + Math.min(r.width * 0.5, 90), r.top + r.height * 0.55, r.top, r.bottom]; })()`);
    let [x, y, top, bottom] = await at();
    if (top < 70 || bottom > HEIGHT - 20) {
      await this.d.js(`${e}.scrollIntoView({ block: 'center' })`);
      await sleep(250);
      await this.shot(350);
      [x, y, top, bottom] = await at();
    }
    const [fromX, fromY] = [this.x, this.y];
    const steps = Math.max(4, Math.min(11, Math.round(Math.hypot(x - fromX, y - fromY) / 55)));
    for (let i = 1; i <= steps; i++) {
      const t = i / steps;
      const eased = t < 0.5 ? 2 * t * t : 1 - (-2 * t + 2) ** 2 / 2;
      [this.x, this.y] = [fromX + (x - fromX) * eased, fromY + (y - fromY) * eased];
      await this.shot(45);
    }
    await this.shot(180);
  }

  // Goes there and clicks; `then` (code) is waited for, and the page shown for
  // `ms`.
  async click(what, then, ms = 700) {
    await this.to(what);
    await this.shot(70, 9);
    await this.shot(90, 15);
    await this.d.js(`${this.find(what)}.click()`);
    if (then) await this.d.until(then);
    await sleep(450);
    await this.shot(ms);
  }

  // Types into a field.
  async type(id, text) {
    await this.to(`#${id}`);
    await this.shot(70, 9);
    await this.d.js(`document.getElementById(${JSON.stringify(id)}).focus()`);
    for (let n = 1; n <= text.length; n++) {
      await this.d.set(id, text.slice(0, n));
      await this.shot(75);
    }
    await this.shot(350);
  }

  // Chooses from a list: the option that says `text`.
  async choose(what, text) {
    await this.to(what);
    await this.shot(70, 9);
    await this.shot(90, 15);
    await this.d.js(`(() => { const s = ${this.find(what)}; const o = [...s.options].find((o) => o.textContent.includes(${JSON.stringify(text)})); if (!o) throw new Error('no choice says ' + ${JSON.stringify(text)} + ': ' + [...s.options].map((o) => o.textContent).join('; ')); s.value = o.value; for (const t of ['input', 'change']) s.dispatchEvent(new Event(t, { bubbles: true })); })()`);
    await sleep(350);
    await this.shot(800);
  }

  // `count` frames, one each `every` ms of the demo's time, shown quicker.
  async lapse(count, every, ms) {
    for (let i = 0; i < count; i++) {
      await sleep(every);
      await this.shot(ms);
    }
  }

  async end(ms = 2600) {
    await sleep(200);
    await this.shot(ms);
    writeFileSync(join(this.folder, 'frames.json'), JSON.stringify(this.frames));
    if (this.d.errors.length) throw new Error(`${this.name}: script errors: ${this.d.errors.join('; ')}`);
    await this.d.close();
  }
}
