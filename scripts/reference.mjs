// Checks the reference manual (web/reference/*.md) against the kernel:
// every builtin has a page, every page names a builtin, "See also" names
// exist, and every example's recorded output is what the kernel gives.
//
//   node scripts/reference.mjs             check
//   node scripts/reference.mjs --update    rewrite the recorded outputs
//   node scripts/reference.mjs diff solve  only the pages (or topics) named
//
// KERNEL=web/kernel-wasm.js checks against the WebAssembly build.
import { readFileSync, writeFileSync, readdirSync } from 'node:fs';
import { TOPICS, parseTopic, seeAlso, outputLines, usage } from '../web/reference.js';

const K = await import(new URL(process.env.KERNEL ? '../' + process.env.KERNEL : '../web/kernel.js', import.meta.url));
const dir = new URL('../web/reference/', import.meta.url);
const args = process.argv.slice(2);
const update = args.includes('--update');
const only = new Set(args.filter((a) => !a.startsWith('--')));

const docs = JSON.parse(K.kernel_docs());
const docByName = new Map();
for (const d of docs) for (const n of [d.name, ...d.aliases]) docByName.set(n, d);

const problems = [];
const files = readdirSync(dir).filter((f) => f.endsWith('.md')).map((f) => f.slice(0, -3));
for (const f of files) if (!TOPICS.includes(f)) problems.push(`${f}.md is not listed in TOPICS (web/reference.js)`);

const pages = new Map();
const topics = [];
for (const t of TOPICS) {
  let src;
  try { src = readFileSync(new URL(`${t}.md`, dir), 'utf8'); } catch { problems.push(`missing web/reference/${t}.md`); continue; }
  const topic = parseTopic(src, `${t}.md`);
  topics.push({ t, src, topic });
  if (!topic.title) problems.push(`${t}.md: no "# Title" line`);
  for (const p of topic.pages) {
    const where = `${t}.md:${p.line}`;
    const d = docByName.get(p.name);
    if (!d) problems.push(`${where}: page "${p.name}" is not a builtin`);
    else if (d.name !== p.name) problems.push(`${where}: page "${p.name}" should be named "${d.name}" (an alias)`);
    if (pages.has(p.name)) problems.push(`${where}: second page for "${p.name}"`);
    pages.set(p.name, p);
    if (!usage(p).length) problems.push(`${where}: no usage text before the first section`);
    if (!p.body.some((n) => n.kind === 'example')) problems.push(`${where}: no example`);
    for (const s of seeAlso(p)) if (!docByName.has(s)) problems.push(`${where}: see also "${s}" is not a builtin`);
  }
}
for (const d of docs) if (!pages.has(d.name)) problems.push(`no page for "${d.name}" (${d.group})`);

// Run the examples.
let examples = 0, mismatches = 0;
const slow = [];
for (const { t, src, topic } of topics) {
  const actual = new Map(); // block line -> items with actual output
  const blocks = [
    ...topic.intro.filter((n) => n.kind === 'example').map((n) => [null, n]),
    ...topic.pages.flatMap((p) => p.body.filter((n) => n.kind === 'example').map((n) => [p, n])),
  ];
  for (const [p, block] of blocks) {
    if (only.size && !only.has(t) && !(p && only.has(p.name))) continue;
    K.kernel_reset();
    const t0 = performance.now();
    const items = block.items.map((it) => {
      const res = JSON.parse(K.kernel_eval(it.input));
      const output = outputLines(res);
      examples++;
      if (output.join('\n') !== it.output.join('\n')) {
        mismatches++;
        if (!update) {
          problems.push(`${t}.md:${block.line}: ${it.input}\n    recorded: ${it.output.join('\n              ') || '(nothing)'}\n    kernel:   ${output.join('\n              ') || '(nothing)'}`);
        }
      }
      return { input: it.input, output };
    });
    const ms = performance.now() - t0;
    if (ms > 250) slow.push(`${t}.md:${block.line} (${p ? p.name : 'overview'}) takes ${ms.toFixed(0)} ms`);
    actual.set(block.line, items);
  }
  if (update && actual.size) {
    const lines = src.split('\n');
    const out = [];
    for (let i = 0; i < lines.length; i++) {
      out.push(lines[i]);
      if (!lines[i].startsWith('```')) continue;
      const items = actual.get(i + 1);
      let j = i + 1;
      while (j < lines.length && !lines[j].startsWith('```')) j++;
      if (items) for (const it of items) out.push(...it.input.split('\n').map((l, k) => (k ? '| ' : '> ') + l), ...it.output);
      else out.push(...lines.slice(i + 1, j));
      out.push(lines[j]);
      i = j;
    }
    const next = out.join('\n');
    if (next !== src) writeFileSync(new URL(`${t}.md`, dir), next);
  }
}

for (const s of slow) console.log(`slow: ${s}`);
for (const p of problems) console.log(`FAIL ${p}`);
console.log(`reference: ${pages.size} pages for ${docs.length} builtins, ${examples} examples${update ? `, ${mismatches} outputs updated` : ''}`);
process.exit(problems.length ? 1 : 0);
