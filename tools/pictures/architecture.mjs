// Draws how the parts of Paritas fit together, for the README: docs/images/
// architecture-light.svg and -dark.svg. Change the words here, then run
//   node tools/pictures/architecture.mjs
import { mkdirSync, writeFileSync } from 'node:fs';

const THEMES = {
  light: { ink: '#1f2933', soft: '#52606d', line: '#7b8794', plain: ['#f3f5f8', '#c5ced8'], use: ['#dcebfa', '#7aa9d8'], share: ['#fbe3ad', '#d79a1e'], safe: ['#d8f0dd', '#69ac7a'], once: ['#fde0cc', '#dd8a54'] },
  dark: { ink: '#e6edf3', soft: '#a9b4c0', line: '#8b98a5', plain: ['#1c232c', '#3d4854'], use: ['#15314e', '#3f7ab3'], share: ['#57400f', '#d79a1e'], safe: ['#173b22', '#4a9160'], once: ['#4d2b17', '#c27643'] },
};

const W = 1000;
const TITLE = 15.5;
const TEXT = 13;

// What is in the picture, top to bottom. What is not in a release yet has a *, and a block that
// is new as a whole is in NEW: take those marks away when it is released.
const NEW = ['Mirror Backup', 'Another Paritas Server', 'Pools'];
const MARKS = 'Dashed, or marked *: under development, not in a release yet';
const USES = [
  ['File Sharing', 'SMB and NFS, with users, Time Machine for Macs'],
  ['Docker', 'Compose stacks and ready-made apps'],
  ['Virtual Machines', 'Their screen in the browser, devices passed through'],
  ['Files', 'Explorer, transfers, open* and deleted* files, other computers’ shares*'],
  ['Mirror Backup', 'Encrypted copies on another Paritas server'],
];
const NETWORK = 'Ports and VLANs, Tailscale from anywhere, an allowlist of who may reach the server*';
const SHARES = 'Each is one folder over several disks, and every file lies whole on one of them. Permissions, recycle bin, snapshots*';
const PARITY = 'One or two, or up to six*: as many disks may fail';
const POOLS = ['Pools', 'Btrfs: everything on two or three disks, without parity'];
const RUNS = [
  ['Web Page, Command Line', 'Every part is set up and watched here'],
  ['Watching', 'Disk health, checksums, a UPS. Tells you by email, push or syslog*'],
  ['Updates', 'Signed. They go back by themselves if they do not start'],
  ['Boot Drive', 'The system and its settings, backed up to the disks'],
];

const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');

function wrap(text, width, size) {
  const most = Math.floor(width / (size * 0.53));
  const lines = [''];
  for (const word of text.split(' ')) {
    const last = lines[lines.length - 1];
    if (last && last.length + 1 + word.length > most) lines.push(word);
    else lines[lines.length - 1] = last ? `${last} ${word}` : word;
  }
  return lines;
}

function draw(t) {
  const out = [];
  const words = (x, y, s, { size = TEXT, bold = false, color = t.ink, anchor = 'middle' } = {}) =>
    out.push(`<text x="${x}" y="${y}" font-size="${size}"${bold ? ' font-weight="600"' : ''} fill="${color}" text-anchor="${anchor}">${esc(s)}</text>`);
  const block = (x, y, w, h, kind, title, text = '') => {
    const [fill, edge] = t[kind];
    out.push(`<rect x="${x + 0.5}" y="${y + 0.5}" width="${w - 1}" height="${h - 1}" rx="8" fill="${fill}" stroke="${edge}"${NEW.includes(title) ? ' stroke-width="1.5" stroke-dasharray="6 4"' : ''}/>`);
    const lines = text ? wrap(text, w - 24, TEXT) : [];
    const high = TITLE + lines.length * 18;
    if (high > h - 12) throw new Error(`${title}: too many words for its block`);
    let at = y + (h - high) / 2 + TITLE - 2;
    words(x + w / 2, at, title, { size: TITLE, bold: true });
    for (const line of lines) words(x + w / 2, (at += 18), line, { color: t.soft });
  };
  const arrow = (x1, y1, x2, y2, both = false) =>
    out.push(`<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" stroke="${t.line}" stroke-width="1.5" marker-end="url(#head)"${both ? ' marker-start="url(#head)"' : ''}/>`);

  // Who uses it, and the network.
  const third = (W - 48) / 3;
  const from = ['Computers, Phones, TVs', 'Web Browser', 'Another Paritas Server'];
  from.forEach((name, i) => {
    const x = i * (third + 24);
    block(x, 0, third, 40, 'plain', name);
    arrow(x + third / 2, 42, x + third / 2, 70, true);
  });
  block(0, 72, W, 56, 'plain', 'Network', NETWORK);

  // What is used, and the shares it works on.
  const wide = (W - 20 * (USES.length - 1)) / USES.length;
  USES.forEach(([name, text], i) => {
    const x = i * (wide + 20);
    arrow(x + wide / 2, 130, x + wide / 2, 158, true);
    block(x, 160, wide, 100, 'use', name, text);
    arrow(x + wide / 2, 262, x + wide / 2, 290, true);
  });
  block(0, 292, W, 62, 'share', 'Shares', SHARES);

  // Where files are.
  const [ax, aw] = [350, 320];
  block(0, 410, 210, 92, 'once', 'Cache', 'A fast SSD. One copy, or two on a pair that mirror each other');
  block(ax, 410, aw, 92, 'safe', 'Array: Data Disks', 'Any size, each with a filesystem of its own that any Linux computer can read. One array, or several*');
  arrow(105, 356, 105, 408);
  words(117, 386, 'new files first, if you like', { anchor: 'start', color: t.soft });
  const mid = ax + aw / 2;
  arrow(mid, 356, mid, 408);
  words(mid + 12, 386, 'or straight there', { anchor: 'start', color: t.soft });
  arrow(212, 456, ax - 2, 456);
  words((210 + ax) / 2, 448, 'mover, daily', { color: t.soft });
  block(740, 410, 260, 92, 'safe', ...POOLS);
  arrow(870, 356, 870, 408);
  words(882, 386, 'or in a pool', { anchor: 'start', color: t.soft });

  // Parity.
  block(0, 550, 210, 76, 'plain', 'Parity Disks', PARITY);
  block(ax, 550, aw, 76, 'plain', 'Parity Engine', 'Every read and write goes through it. It makes up for a disk that failed');
  arrow(mid, 504, mid, 548, true);
  arrow(ax - 2, 588, 212, 588);
  words((210 + ax) / 2, 580, 'keeps parity right', { color: t.soft });
  block(740, 550, 260, 76, 'plain', 'Array Upkeep', 'Checks, rebuilds, adding and taking out disks');
  arrow(738, 588, ax + aw + 2, 588);

  // What runs all of it.
  words(0, 664, 'What runs all of it', { size: TITLE, bold: true, anchor: 'start' });
  words(W, 664, MARKS, { anchor: 'end', color: t.soft });
  const each = (W - 60) / 4;
  RUNS.forEach(([name, text], i) => block(i * (each + 20), 676, each, 84, 'plain', name, text));

  const says = 'How Paritas fits together: computers and browsers come in over the network to file sharing, Docker, virtual machines and file tools. All of them work on the shares, whose files lie on the cache, on the data disks of the array, which a parity engine protects, or in pools. Some of it is under development.';
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="-4 -4 ${W + 8} 768" role="img" aria-label="${says}" font-family="-apple-system, 'Segoe UI', 'Noto Sans', Helvetica, Arial, sans-serif">
<title>How Paritas fits together</title>
<defs><marker id="head" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0L10 5L0 10z" fill="${t.line}"/></marker></defs>
${out.join('\n')}
</svg>
`;
}

const folder = new URL('../../docs/images/', import.meta.url);
mkdirSync(folder, { recursive: true });
for (const [name, theme] of Object.entries(THEMES)) writeFileSync(new URL(`architecture-${name}.svg`, folder), draw(theme));
