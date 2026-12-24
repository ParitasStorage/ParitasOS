// Makes the moving pictures of the README and the wiki (docs/wiki/images/) from
// the web page's demo: see README.md.
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Film } from './film.mjs';
import { scenes } from './scenes.mjs';

const wanted = process.argv.slice(2);
const names = wanted.length ? wanted : Object.keys(scenes);
const out = fileURLToPath(new URL('../../docs/wiki/images/', import.meta.url));
const folder = mkdtempSync(join(tmpdir(), 'paritas-pictures-'));
try {
  for (const name of names) {
    const scene = scenes[name];
    if (!scene) throw new Error(`there is no scene ${name}: ${Object.keys(scenes).join(', ')}`);
    const f = await Film.open(name, folder, scene);
    try {
      await scene.before(f.d);
      await scene.film(f);
      await f.end();
    } catch (e) {
      await f.d.close();
      throw e;
    }
    const python = process.platform === 'win32' ? 'python' : 'python3';
    const r = spawnSync(python, [fileURLToPath(new URL('encode.py', import.meta.url)), join(folder, name), join(out, `${name}.webp`)], { stdio: 'inherit' });
    if (r.status !== 0) throw new Error('encode.py failed (it needs Pillow)');
  }
} finally {
  rmSync(folder, { recursive: true, force: true });
}
