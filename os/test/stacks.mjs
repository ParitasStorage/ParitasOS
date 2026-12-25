// Writes the included stacks (Docker › Templates) as the page deploys them with what it
// suggests, for stacks.py:
//
//   node os/test/stacks.mjs > stacks.json
import { readFileSync } from 'node:fs';
import vm from 'node:vm';
const window = {};
vm.runInNewContext(readFileSync(new URL('../../runtime/crates/paritas-web/assets/docker-templates.js', import.meta.url), 'utf8'), { window });
const out = window.paritasTemplates.map((t) => {
  const v = Object.fromEntries(t.fields.map((f) => [f.key, f.type === 'secret' ? 'Made-up-4-this-test-9x' : f.value || '']));
  const secrets = new Set(t.fields.filter((f) => f.type === 'secret').map((f) => f.key));
  let text = t.compose;
  for (const f of t.fields.filter((x) => x.type === 'choice')) text = text.replace(`{{${f.key}}}\n`, f.options[0].text ? `${f.options[0].text}\n` : '');
  const compose = text.replace(/\{\{([A-Z_]+)\}\}/g, (_, k) => (secrets.has(k) ? `\${${k}}` : v[k] ?? `UNDEFINED_${k}`));
  return { id: t.id, compose, env: [...secrets].filter((k) => compose.includes(`\${${k}}`)).map((k) => `${k}='${v[k]}'\n`).join(''), paths: t.fields.filter((f) => f.type === 'path').map((f) => v[f.key]) };
});
const wrong = out.filter((o) => /UNDEFINED/.test(o.compose)).map((o) => o.id);
if (wrong.length) throw new Error(`fields that are not there: ${wrong}`);
console.log(JSON.stringify(out));
