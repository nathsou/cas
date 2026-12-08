// Runs the example notebooks (web/notebooks/*.md) as "Run all" does: the
// cells of a notebook one after the other, in one session. Fails on any
// error, and on a notebook that takes too long.
//
//   node scripts/notebooks.mjs              check every notebook
//   node scripts/notebooks.mjs calculus     check some notebooks
//   node scripts/notebooks.mjs --show pi-algorithms   also print the outputs
//
// KERNEL=web/kernel-wasm.js runs them on the WebAssembly build.
import { readFileSync, readdirSync } from 'node:fs';
import { NOTEBOOKS, parseNotebook } from '../web/notebooks.js';

const K = await import(new URL(process.env.KERNEL ? '../' + process.env.KERNEL : '../web/kernel.js', import.meta.url));
const args = process.argv.slice(2);
const show = args.includes('--show');
const only = new Set(args.filter((a) => !a.startsWith('--')));
const dir = new URL('../web/notebooks/', import.meta.url);
const problems = [];

const files = readdirSync(dir).filter((f) => f.endsWith('.md')).map((f) => f.slice(0, -3));
for (const f of files) if (!NOTEBOOKS.some((n) => n.id === f)) problems.push(`${f}.md is not listed in NOTEBOOKS (web/notebooks.js)`);

const LIMIT_MS = 8000;
let cellsRun = 0;
for (const nb of NOTEBOOKS) {
  if (only.size && !only.has(nb.id)) continue;
  let src;
  try { src = readFileSync(new URL(`${nb.id}.md`, dir), 'utf8'); } catch { problems.push(`missing web/notebooks/${nb.id}.md`); continue; }
  const cells = parseNotebook(src);
  if (cells[0]?.type !== 'text' || !cells[0].src.startsWith('# ')) problems.push(`${nb.id}: the first cell must be a text cell starting with a # title`);
  K.kernel_reset();
  K.kernel_eval('seed(2026)');
  const t0 = performance.now();
  for (const [i, c] of cells.entries()) {
    if (show && c.type === 'text') console.log(`\n${c.src.split('\n')[0].slice(0, 100)}`);
    if (c.type !== 'code') continue;
    const t1 = performance.now();
    const res = JSON.parse(K.kernel_eval(c.src));
    cellsRun++;
    const ms = performance.now() - t1;
    if (show) {
      console.log(c.src.split('\n').map((l) => '  > ' + l).join('\n'));
      for (const o of res.outputs) console.log('    ' + (o.kind === 'plot' ? '(plot)' : o.kind === 'cplot' ? '(cplot)' : (o.text ?? '').slice(0, 400)));
      if (ms > 500) console.log(`    [${ms.toFixed(0)} ms]`);
    }
    if (res.error) problems.push(`${nb.id}, cell ${i + 1}: ${c.src.split('\n')[0]}\n    ${res.error.message}`);
  }
  const ms = performance.now() - t0;
  if (ms > LIMIT_MS) problems.push(`${nb.id} takes ${ms.toFixed(0)} ms (more than ${LIMIT_MS})`);
  console.log(`${nb.id}: ${cells.length} cells, ${ms.toFixed(0)} ms`);
}
for (const p of problems) console.log(`FAIL ${p}`);
console.log(`notebooks: ${cellsRun} code cells${problems.length ? `, ${problems.length} problems` : ', all ran'}`);
process.exit(problems.length ? 1 : 0);
