// Terminal REPL for the kernel (no dependencies).
//   node scripts/repl.mjs            interactive
//   node scripts/repl.mjs file.cas   run a file, print results
//   echo 'factor(x^4-1)' | node scripts/repl.mjs
import { createInterface } from 'node:readline';
import { readFileSync } from 'node:fs';
import { loadKernel } from '../web/load-kernel.js';
import { asciiPlot } from '../web/plot.js';

// The WebAssembly kernel where Node supports it; CAS_KERNEL=js forces the
// JavaScript one.
const { K } = await loadKernel(process.env.CAS_KERNEL);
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

const file = process.argv[2];
if (file) {
  process.exit(run(readFileSync(file, 'utf8')) ? 0 : 1);
}

if (!process.stdin.isTTY) {
  let input = '';
  process.stdin.on('data', (d) => (input += d));
  process.stdin.on('end', () => process.exit(run(input) ? 0 : 1));
} else {
  console.log(c('1', 'CAS') + ' — type an expression, ?name for help on a function, :help for commands, :quit to leave.');
  const rl = createInterface({ input: process.stdin, output: process.stdout, prompt: c('36', '› '),
    completer: (line) => {
      const m = line.match(/[A-Za-z_]\w*$/);
      if (!m) return [[], line];
      return [JSON.parse(K.kernel_complete(m[0])).map((n) => line.slice(0, m.index) + n), line];
    } });
  let buffer = '';
  rl.prompt();
  rl.on('line', (line) => {
    if (!buffer) {
      const cmd = line.trim();
      if (cmd === ':quit' || cmd === ':q') { rl.close(); return; }
      if (/^\?\s*[\wπ∞]*$/.test(cmd)) { run(`help(${cmd.slice(1).trim()})`); rl.prompt(); return; }
      if (cmd === ':reset') { K.kernel_reset(); console.log('cleared'); rl.prompt(); return; }
      if (cmd === ':latex') { showLatex = !showLatex; console.log(`latex output ${showLatex ? 'on' : 'off'}`); rl.prompt(); return; }
      if (cmd === ':help') {
        console.log(':reset clear all variables · :latex toggle LaTeX output · :quit leave\n' +
          'help(name) or ?name describes a function; help() lists them all.\n' +
          'End a line with \\ to continue it on the next line. Tab completes names.');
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
