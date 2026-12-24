// Stands in for the server in the static demo (see make.mjs): the page's
// requests are answered from what the real demo said when this copy was made,
// and whatever would change something says that it cannot. Runs before the
// page's own scripts; nothing leaves the page, which its Content-Security-Policy
// sees to as well.
'use strict';

(() => {
  // Times were recorded as so many seconds, or milliseconds, from then: they
  // are as long ago now.
  const now = Date.now();
  const recorded = JSON.parse(document.getElementById('paritas-recorded').textContent, (_, v) => {
    if (typeof v !== 'string' || v[0] !== '\u0001') return v;
    const offset = Number(v.slice(2));
    return v[1] === 's' ? Math.floor(now / 1000) + offset : now + offset;
  });
  const REFUSED = 'this is a copy of the demo without a server: look around, but nothing can be changed in it';
  const OUT = 'paritas.demo.out';
  const kept = {
    get out() {
      try {
        return sessionStorage.getItem(OUT) === '1';
      } catch {
        return false;
      }
    },
    set out(on) {
      try {
        if (on) sessionStorage.setItem(OUT, '1');
        else sessionStorage.removeItem(OUT);
      } catch {
        // Logged in again after a reload, then.
      }
    },
  };

  const answer = (status, body) => new Response(typeof body === 'string' ? body : JSON.stringify(body), { status, headers: { 'Content-Type': typeof body === 'string' ? 'text/plain; charset=utf-8' : 'application/json' } });

  async function respond(url, options = {}) {
    const path = url.split('?')[0];
    if ((options.method || 'GET').toUpperCase() === 'GET') {
      if (path === '/api/session' && kept.out) return answer(200, { ...recorded['/api/session'].body, logged_in: false, csrf: null });
      const found = recorded[url];
      return found ? answer(found.status, found.body) : answer(404, { error: 'this copy of the demo does not have that' });
    }
    if (path === '/api/login') {
      if (JSON.parse(options.body || '{}').password !== 'demo') return answer(401, { error: 'wrong password' });
      kept.out = false;
      return answer(200, { logged_in: true, csrf: 'demo' });
    }
    if (path.startsWith('/api/logout')) {
      kept.out = true;
      return answer(200, { done: 'logged out' });
    }
    return answer(403, { error: REFUSED });
  }

  window.fetch = (url, options) => new Promise((done) => setTimeout(() => done(respond(String(url), options)), 40));

  // An upload, which the page watches the progress of.
  window.XMLHttpRequest = class extends EventTarget {
    constructor() {
      super();
      this.upload = new EventTarget();
      this.status = 0;
      this.responseText = '';
    }

    open() {}

    setRequestHeader() {}

    abort() {}

    send() {
      setTimeout(() => {
        this.status = 403;
        this.responseText = JSON.stringify({ error: REFUSED });
        this.dispatchEvent(new Event('load'));
        this.onload?.(new Event('load'));
      }, 40);
    }
  };

  // Pictures the server would send (the page shows an icon instead), and files
  // it would give.
  const src = Object.getOwnPropertyDescriptor(HTMLImageElement.prototype, 'src');
  Object.defineProperty(HTMLImageElement.prototype, 'src', {
    ...src,
    set(url) {
      src.set.call(this, String(url).startsWith('/api/') ? 'data:,' : url);
    },
  });
  const isDownload = (a) => (a.getAttribute('href') || '').startsWith('/api/');
  const refuse = () => showNotice('crit', `${REFUSED[0].toUpperCase()}${REFUSED.slice(1)}.`);
  const click = HTMLAnchorElement.prototype.click;
  HTMLAnchorElement.prototype.click = function () {
    if (isDownload(this)) refuse();
    else click.call(this);
  };
  document.addEventListener('click', (event) => {
    const a = event.target.closest?.('a[href]');
    if (!a || !isDownload(a)) return;
    event.preventDefault();
    refuse();
  }, true);

  document.addEventListener('DOMContentLoaded', () => {
    const note = document.createElement('a');
    note.id = 'paritas-static-demo';
    note.href = 'https://github.com/ParitasStorage/ParitasOS';
    note.target = '_blank';
    note.rel = 'noopener';
    note.textContent = 'Demo of a made-up server. About Paritas';
    document.body.append(note);
  });
})();
