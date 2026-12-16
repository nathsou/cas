// Terminal REPL for the kernel (no dependencies).
//   node scripts/repl.mjs            interactive
//   node scripts/repl.mjs file.cas   run a file, print results
//   echo 'factor(x^4-1)' | node scripts/repl.mjs
import { createInterface } from 'node:readline';
import { readFileSync } from 'node:fs';
import { loadKernel } from '../web/load-kernel.js';
import { asciiPlot } from '../web/plot.js';
import { TOPICS, parseTopic, section, usage, seeAlso } from '../web/reference.js';

// The WebAssembly kernel where Node supports it; CAS_KERNEL=js forces the
// JavaScript one.
const { K } = await loadKernel(process.env.CAS_KERNEL);
// A new seed for each session, so random() differs from one to the next.
K.kernel_eval(`seed(${crypto.getRandomValues(new Uint32Array(2)).join('')})`);
const tty = process.stdout.isTTY;
const c = (code, s) => (tty ? `\x1b[${code}m${s}\x1b[0m` : s);
let showLatex = false;

function run(src) {
  const t0 = performance.now();
  // While the kernel computes, the terminal is out of raw mode, so that
  // Ctrl+C interrupts (and ends) a computation that runs too long.
  const raw = process.stdin.isTTY && process.stdin.isRaw;
  if (raw) process.stdin.setRawMode(false);
  let res;
  try { res = JSON.parse(K.kernel_eval(src)); } finally { if (raw) process.stdin.setRawMode(true); }
  const ms = performance.now() - t0;
  for (const o of res.outputs) {
    if (o.kind === 'plot') console.log(asciiPlot(o.plot));
    else if (o.kind === 'cplot') console.log(c('2', `(domain colouring of ${o.cplot.fn}: open the notebook to see it)`));
    else if (o.kind === 'string') console.log(o.text);
    else {
      console.log(o.kind === 'value' ? o.text : c('2', o.text));
      if (showLatex && o.latex) console.log(c('2', '  ' + o.latex));
    }
  }
  if (res.error) {
    const e = res.error;
    const where = e.line != null ? `line ${e.line}${e.col != null ? `:${e.col}` : ''}: ` : '';
    console.log(c('31', `${e.syntax ? 'syntax error' : 'error'}: ${where}${e.message}`));
  }
  if (tty && ms > 500) console.log(c('2', `(${(ms / 1000).toFixed(2)} s)`));
  return res.ok;
}

// The reference manual, for ?name.
const DOCS = JSON.parse(K.kernel_docs());
const canonical = new Map();
for (const d of DOCS) for (const n of [d.name, ...d.aliases]) canonical.set(n, d.name);
let pages = null;
function referencePage(name) {
  if (!pages) {
    pages = new Map();
    for (const f of TOPICS) {
      const t = parseTopic(readFileSync(new URL(`../web/reference/${f}.md`, import.meta.url), 'utf8'), f);
      for (const p of t.pages) pages.set(p.name, { topic: t, page: p });
    }
  }
  return pages.get(canonical.get(name) ?? name);
}

// LaTeX formulas as plain text: enough to read them in a terminal.
const SYMBOLS = {
  pi: 'π', lambda: 'λ', theta: 'θ', Gamma: 'Γ', varphi: 'φ', phi: 'φ', sigma: 'σ', tau: 'τ', mu: 'μ', alpha: 'α',
  beta: 'β', gamma: 'γ', zeta: 'ζ', infty: '∞', partial: '∂', pm: '±', times: '×', cdot: '·', le: '≤', ge: '≥',
  ne: '≠', equiv: '≡', approx: '≈', mid: '|', in: '∈', to: '→', mapsto: '↦', setminus: '∖', ldots: '…', dots: '…',
  lfloor: '⌊', rfloor: '⌋', lceil: '⌈', rceil: '⌉', sum: 'Σ', prod: 'Π', int: '∫', oint: '∮',
};
function plainTex(t) {
  let prev;
  do {
    prev = t;
    t = t.replace(/\\[dt]?frac\{([^{}]*)\}\{([^{}]*)\}/g, (_, a, b) => `${/^\w+$/.test(a) ? a : `(${a})`}/${/^\w+$/.test(b) ? b : `(${b})`}`)
      .replace(/\\sqrt\{([^{}]*)\}/g, '√($1)')
      .replace(/\\(?:operatorname|mathrm|mathsf|mathit|text|bar)\{([^{}]*)\}/g, '$1')
      .replace(/\\mathbb\{([A-Z])\}/g, (_, l) => ({ Q: 'ℚ', R: 'ℝ', C: 'ℂ', Z: 'ℤ', N: 'ℕ' })[l] ?? l)
      .replace(/\\binom\{([^{}]*)\}\{([^{}]*)\}/g, 'C($1, $2)')
      .replace(/\\pmod\{([^{}]*)\}/g, ' (mod $1)')
      .replace(/([_^])\{([^{}]*)\}/g, (_, op, x) => op + (/^[\w′]+$/.test(x) ? x : `(${x})`));
  } while (t !== prev);
  return t.replace(/\\not\\equiv/g, '≢').replace(/\\not\\mid/g, '∤')
    .replace(/\\(left|right|big)\b/g, '').replace(/\\[,;! ]/g, ' ')
    .replace(/\\([a-zA-Z]+)/g, (_, n) => SYMBOLS[n] ?? n)
    .replace(/\\([{}|#])/g, '$1')
    .replace(/[{}]/g, '');
}
const plainMd = (md) => md.replace(/\$([^$]+)\$/g, (_, t) => plainTex(t)).replace(/\*\*([^*]+)\*\*/g, '$1')
  .replace(/(^|[^*\w])\*([^*\s][^*]*)\*/g, '$1$2');

function printPage(hit) {
  const { topic, page } = hit;
  const out = [c('1', page.name) + c('2', `  (${topic.title})`)];
  const text = (nodes, indent) => {
    for (const n of nodes) {
      if (n.kind === 'text') out.push(...plainMd(n.md).split('\n').map((l) => indent + l));
      else if (n.kind === 'heading') out.push('', indent + c('1', n.text));
      else if (n.kind === 'example') {
        for (const it of n.items) {
          out.push(indent + c('36', '› ') + it.input.replace(/\n/g, '\n' + indent + '  '));
          for (const l of it.output) out.push(indent + '  ' + (l.startsWith('Error:') ? c('31', l) : l));
        }
      }
    }
  };
  text(usage(page), '');
  const details = section(page, 'Details');
  if (details.length) { out.push('', c('1', 'Details')); text(details, ''); }
  const ex = section(page, 'Examples');
  if (ex.length) { out.push('', c('1', 'Examples')); text(ex, '  '); }
  const also = seeAlso(page);
  if (also.length) out.push('', c('1', 'See also: ') + also.join(', '));
  console.log(out.join('\n'));
}

const file = process.argv[2];
if (file) {
  process.exit(run(readFileSync(file, 'utf8')) ? 0 : 1);
}

if (!process.stdin.isTTY) {
  let input = '';
  process.stdin.on('data', (d) => (input += d));
  process.stdin.on('end', () => process.exit(run(input) ? 0 : 1));
} else {
  console.log(c('1', 'CAS') + ' — type an expression, ?name for the reference page of a function, :help for commands, :quit to leave.');
  const rl = createInterface({ input: process.stdin, output: process.stdout, prompt: c('36', '› '),
    completer: (line) => {
      const m = line.match(/[A-Za-z_]\w*$/);
      if (!m) return [[], line];
      return [JSON.parse(K.kernel_complete(m[0])).map((n) => line.slice(0, m.index) + n), line];
    } });
  let buffer = '';
  // A derivation goes on over the lines that start with a relation
  // (= < > <= >= <=>); the first line that does not ends it. Lines of
  // assume and goal, which apply to the derivations of their cell, start
  // the same block, so that they reach the derivation typed after them.
  let deriving = false;
  const isStep = (l) => /^\s*(<=>|<=|>=|==|=|<|>|≤|≥|⇔)/.test(l);
  const startsDerive = (l) => /^\s*(([A-Za-z_]\w*\s*=\s*)?derive|assume|goal)\b/.test(l);
  rl.prompt();
  rl.on('line', (line) => {
    if (deriving) {
      if (isStep(line) || (startsDerive(line) && !line.endsWith('\\'))) { buffer += line + '\n'; rl.prompt(); return; }
      deriving = false;
      const src = buffer;
      buffer = '';
      rl.setPrompt(c('36', '› '));
      run(src);
      if (!line.trim()) { rl.prompt(); return; }
    }
    if (!buffer && startsDerive(line) && !line.endsWith('\\')) {
      deriving = true;
      buffer = line + '\n';
      rl.setPrompt(c('36', '… '));
      rl.prompt();
      return;
    }
    if (!buffer) {
      const cmd = line.trim();
      if (cmd === ':quit' || cmd === ':q') { rl.close(); return; }
      if (/^\?\s*[\wπ∞]*$/.test(cmd)) {
        // ?name prints the reference page, ?? the short description.
        const name = cmd.slice(1).trim();
        const hit = name && referencePage(name);
        if (hit) printPage(hit); else run(`help(${name})`);
        rl.prompt(); return;
      }
      if (/^\?\?\s*[\wπ∞]+$/.test(cmd)) { run(`help(${cmd.slice(2).trim()})`); rl.prompt(); return; }
      if (cmd === ':reset') { K.kernel_reset(); console.log('cleared'); rl.prompt(); return; }
      if (cmd === ':latex') { showLatex = !showLatex; console.log(`latex output ${showLatex ? 'on' : 'off'}`); rl.prompt(); return; }
      if (cmd === ':help') {
        console.log(':reset clear all variables · :latex toggle LaTeX output · :quit leave\n' +
          '?name shows the reference page of a function, ??name or help(name) its summary; help() lists them all.\n' +
          'End a line with \\ to continue it on the next line. After derive, lines starting with = (or <, <=, <=>) are its steps; assume and goal lines join the derivation that follows; an empty line ends it. Tab completes names.');
        rl.prompt(); return;
      }
    }
    if (line.endsWith('\\')) { buffer += line.slice(0, -1) + '\n'; rl.setPrompt(c('36', '… ')); rl.prompt(); return; }
    const src = buffer + line;
    buffer = '';
    rl.setPrompt(c('36', '› '));
    if (src.trim()) run(src);
    rl.prompt();
  });
  rl.on('close', () => process.exit(0));
}
