// What the static demo is made of, for make.mjs and test.mjs.
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';

export const here = new URL('./', import.meta.url);
export const assets = new URL('../../runtime/crates/paritas-web/assets/', here);
export const page = new URL('../../demo/index.html', here);
export const read = (url) => readFileSync(url, 'utf8').replaceAll('\r\n', '\n');

// Of those files, to tell when the page made of them is out of date.
export function fingerprint() {
  const names = ['index.html', 'style.css', 'icon.svg', ...[...read(new URL('index.html', assets)).matchAll(/<script src="\/([\w-]+\.js)"/g)].map((m) => m[1])];
  const hash = createHash('sha256');
  for (const n of names) hash.update(read(new URL(n, assets)));
  for (const n of ['static.js', 'static.css']) hash.update(read(new URL(n, here)));
  return hash.digest('hex').slice(0, 16);
}
