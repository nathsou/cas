// The notebook: cells, editor, execution queue, reactive updates, persistence.
// No dependencies: math is rendered with native MathML, the kernel runs in a
// Web Worker so long computations never freeze the page and can be stopped.

import { loadKernel } from './load-kernel.js';
import { Plot, ComplexPlot } from './plot.js';
import { LANGUAGE } from './docs.js';
import { TOPICS, parseTopic, section, usage, seeAlso } from './reference.js';
import { texToMathML, kernelFormula } from './tex.js';
import { NOTEBOOKS, parseNotebook, notebookTitle } from './notebooks.js';

// The kernel runs in a worker; the page loads it too, for documentation,
// previews and dependency analysis. ?kernel=js or ?kernel=wasm picks a build.
const KERNEL_PREF = new URLSearchParams(location.search).get('kernel');
const { K } = await loadKernel(KERNEL_PREF);

const $ = (sel, root = document) => root.querySelector(sel);
const h = (tag, attrs = {}, ...kids) => {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
    else if (k === 'class') el.className = v;
    else if (v !== false && v != null) el.setAttribute(k, v === true ? '' : v);
  }
  for (const kid of kids.flat()) if (kid != null) el.append(kid);
  return el;
};
const esc = (s) => s.replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);

// ---------------------------------------------------------------------------
// Kernel client

class Kernel {
  constructor(onStatus) {
    this.onStatus = onStatus;
    this.seq = 0;
    this.start();
  }
  start() {
    this.waiting = new Map();
    const url = new URL('./worker.js', import.meta.url);
    if (KERNEL_PREF) url.searchParams.set('kernel', KERNEL_PREF);
    this.worker = new Worker(url, { type: 'module' });
    this.ready = new Promise((resolve) => { this.markReady = resolve; });
    this.worker.onmessage = (ev) => {
      const { id, res, ready, backend } = ev.data;
      if (ready) { this.backend = backend; this.markReady(); this.status(); return; }
      const w = this.waiting.get(id);
      if (!w) return;
      this.waiting.delete(id);
      w.resolve(res);
      this.status();
    };
    this.worker.onerror = (ev) => {
      ev.preventDefault();
      this.fail('The kernel crashed' + (ev.message ? ': ' + ev.message : '.'));
      this.start();
    };
    this.onStatus('loading');
  }
  fail(message, extra = {}) {
    for (const w of this.waiting.values()) w.resolve({ ok: false, outputs: [], error: { message }, ...extra });
    this.waiting.clear();
  }
  call(op, payload = {}) {
    const id = ++this.seq;
    return new Promise((resolve) => {
      this.waiting.set(id, { resolve, op });
      this.status();
      this.ready.then(() => this.worker.postMessage({ id, op, ...payload }));
    });
  }
  get busy() {
    for (const w of this.waiting.values()) if (w.op === 'eval') return true;
    return false;
  }
  status() { this.onStatus(this.busy ? 'busy' : 'idle'); }
  /** Terminates the worker (and with it any running computation). */
  restart(reason = 'Interrupted.') {
    this.worker.terminate();
    this.fail(reason, { interrupted: true });
    this.start();
  }
}

// ---------------------------------------------------------------------------
// State

const STORE_KEY = 'cas-notebook-v1';
const state = {
  cells: [],
  counter: 0,
  queue: [],
  running: null,
  nextId: 1,
};

let kernel;

function newCell(type = 'code', src = '') {
  return { id: state.nextId++, type, src, outputs: [], error: null, count: null, ms: null, status: 'idle', editing: type === 'code' || src === '' };
}

// ---------------------------------------------------------------------------
// Syntax highlighting for the editor overlay

// Reference documentation of every builtin, from the kernel.
const FN_DOCS = JSON.parse(K.kernel_docs());
const docFor = new Map();
for (const d of FN_DOCS) for (const n of [d.name, ...d.aliases]) docFor.set(n, d);
const BUILTINS = new Set(docFor.keys());
// Argument types and what they mean; a union such as `symbol | list` is
// explained part by part.
const TYPE_DOCS = new Map(JSON.parse(K.kernel_doc_types()));
const baseTypes = (t) => (!t ? [] : TYPE_DOCS.has(t) ? [t] : t.split(' | '));
const CONSTANTS = new Set(FN_DOCS.filter((d) => d.group === 'Constants').flatMap((d) => [d.name, ...d.aliases]));
const TOKEN = /(#[^\n]*)|("(?:[^"\\\n]|\\.)*"?)|(\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+)|([A-Za-z_Ͱ-Ͽ][A-Za-z0-9_Ͱ-Ͽ]*)|(:=|->|==|!=|<=|>=|\*\*|[-+*/^=<>!'(),;[\]])/g;

function highlight(src, caret = -1) {
  let out = '', last = 0;
  const emit = (text, cls) => {
    // Insert the caret marker inside plain text if it falls here.
    if (caret >= last && caret < last + text.length) {
      const k = caret - last;
      const a = esc(text.slice(0, k)), b = esc(text.slice(k));
      out += cls ? `<span class="${cls}">${a}<span class="caret-mark"></span>${b}</span>` : `${a}<span class="caret-mark"></span>${b}`;
    } else out += cls ? `<span class="${cls}">${esc(text)}</span>` : esc(text);
    last += text.length;
  };
  for (const m of src.matchAll(TOKEN)) {
    if (m.index > last) emit(src.slice(last, m.index), '');
    let cls = '';
    if (m[1]) cls = 'tk-comment';
    else if (m[2]) cls = 'tk-string';
    else if (m[3]) cls = 'tk-number';
    else if (m[4]) {
      const after = src.slice(m.index + m[0].length).match(/^\s*\(/);
      cls = CONSTANTS.has(m[4]) ? 'tk-const' : BUILTINS.has(m[4]) && after ? 'tk-builtin' : after ? 'tk-fn' : 'tk-ident';
    } else if (m[5]) cls = 'tk-op';
    emit(m[0], cls);
  }
  if (last < src.length) emit(src.slice(last), '');
  if (caret >= src.length) out += '<span class="caret-mark"></span>';
  return out + '\n';
}

// ---------------------------------------------------------------------------
// Minimal Markdown for text cells, with $math$ rendered through the kernel

// A formula in the input language (x^2/2, sqrt(x)) is drawn by the kernel;
// LaTeX (\frac{x^2}{2}), plain formulas and what the kernel cannot parse by
// tex.js.
function mathml(src, inline) {
  if (kernelFormula(src)) {
    try {
      const m = JSON.parse(K.kernel_preview(src));
      if (m) return inline ? m.replace('display="block"', 'display="inline"') : m;
    } catch { /* not the input language */ }
  }
  return texToMathML(src, !inline);
}

// `math` renders a formula: the notebook's text cells use the input
// language, the reference manual LaTeX.
function inlineMd(s, math = mathml) {
  const parts = [];
  s = s.replace(/\$\$([^$]+)\$\$|\$([^$\n]+)\$|`([^`]+)`/g, (_, block, inl, code) => {
    parts.push(code != null ? `<code>${esc(code)}</code>` : math(block ?? inl, block == null));
    return `\u0000${parts.length - 1}\u0000`;
  });
  s = esc(s)
    .replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
    .replace(/(^|[^*])\*([^*]+)\*/g, '$1<em>$2</em>')
    .replace(/\[([^\]]+)\]\((https?:[^)\s]+)\)/g, '<a href="$2" target="_blank" rel="noopener">$1</a>');
  return s.replace(/\u0000(\d+)\u0000/g, (_, i) => parts[+i]);
}

function markdown(src, math = mathml) {
  const lines = src.split('\n');
  let html = '', list = null, para = [];
  const flush = () => {
    if (para.length) { html += `<p>${inlineMd(para.join(' '), math)}</p>`; para = []; }
    if (list) { html += `</${list}>`; list = null; }
  };
  for (const line of lines) {
    let m;
    if ((m = line.match(/^(#{1,4})\s+(.*)$/))) { flush(); html += `<h${m[1].length + 1}>${inlineMd(m[2], math)}</h${m[1].length + 1}>`; }
    else if ((m = line.match(/^\s*[-*]\s+(.*)$/)) || (m = line.match(/^\s*\d+[.)]\s+(.*)$/))) {
      const kind = /^\s*\d/.test(line) ? 'ol' : 'ul';
      if (para.length) { html += `<p>${inlineMd(para.join(' '), math)}</p>`; para = []; }
      if (list !== kind) { if (list) html += `</${list}>`; html += `<${kind}>`; list = kind; }
      html += `<li>${inlineMd(m[1], math)}</li>`;
    } else if (/^\s*$/.test(line)) flush();
    else { if (list) { html += `</${list}>`; list = null; } para.push(line); }
  }
  flush();
  return html || '<p class="placeholder">Empty text cell — double-click to edit.</p>';
}

// ---------------------------------------------------------------------------
// Rendering

const nb = () => $('#notebook');

function adder(after) {
  return h('div', { class: 'adder' },
    h('button', { title: 'Add a code cell', onclick: () => insertCell(after, 'code') }, '+ Code'),
    h('button', { title: 'Add a text cell', onclick: () => insertCell(after, 'text') }, '+ Text'));
}

function layout() {
  const root = nb();
  root.replaceChildren(adder(-1));
  state.cells.forEach((c, i) => {
    if (!c.el) buildCell(c);
    root.append(c.el, adder(i));
  });
  save();
}

function buildCell(cell) {
  const ta = h('textarea', { spellcheck: 'false', autocapitalize: 'off', autocomplete: 'off', rows: 1, 'aria-label': cell.type === 'code' ? 'Code cell input' : 'Text cell input' });
  ta.value = cell.src;
  const hl = h('pre', { class: 'hl', 'aria-hidden': 'true' });
  const editor = h('div', { class: 'editor' }, hl, ta);
  const preview = h('div', { class: 'preview', 'aria-hidden': 'true' });
  const outputs = h('div', { class: 'outputs', 'aria-live': 'polite' });
  const rendered = h('div', { class: 'rendered', ondblclick: () => editText(cell) });
  const count = h('span', { class: 'count' });
  const runBtn = h('button', { class: 'run', title: 'Run (Shift+Enter)', 'aria-label': 'Run cell', onclick: () => runFrom(cell) }, '▶');
  const tools = h('div', { class: 'tools' },
    h('button', { title: 'Move up', 'aria-label': 'Move cell up', onclick: () => moveCell(cell, -1) }, '↑'),
    h('button', { title: 'Move down', 'aria-label': 'Move cell down', onclick: () => moveCell(cell, 1) }, '↓'),
    h('button', { title: 'Switch between code and text', onclick: () => toggleType(cell) }, cell.type === 'code' ? 'T' : 'ƒ'),
    h('button', { title: 'Delete cell', 'aria-label': 'Delete cell', onclick: () => deleteCell(cell) }, '✕'));
  cell.el = h('section', { class: `cell ${cell.type}` },
    h('div', { class: 'gutter' }, runBtn, count),
    h('div', { class: 'body' }, editor, preview, rendered, outputs),
    tools);
  Object.assign(cell, { ta, hl, preview, outputs, rendered, countEl: count });

  const sync = () => {
    cell.src = ta.value;
    hl.innerHTML = highlight(ta.value);
    schedulePreview(cell);
    save();
    // An edited example is the user's notebook now: reloading keeps it.
    if (location.hash.startsWith('#example=')) history.replaceState(null, '', location.pathname + location.search);
  };
  ta.addEventListener('input', (e) => {
    sync();
    markStale(cell);
    // Suggest names while typing; deleting or pasting closes the list.
    const word = cell.type === 'code' && e.inputType === 'insertText' && wordBefore(ta);
    if (word && word.length >= 2 && !/^\d/.test(word)) openCompletion(cell, word, true);
    else closeCompletion();
    updateSignature(cell);
  });
  for (const ev of ['click', 'keyup']) ta.addEventListener(ev, (e) => { if (!(e.key && /^(Arrow(Up|Down)|Enter|Tab|Escape)$/.test(e.key) && completion)) updateSignature(cell); });
  ta.addEventListener('keydown', (e) => onKey(e, cell));
  ta.addEventListener('focus', () => { state.focused = cell; cell.el.classList.add('focused'); });
  ta.addEventListener('blur', () => {
    cell.el.classList.remove('focused');
    // Late enough for a click on a suggestion to land; only this cell's list.
    setTimeout(() => { if (completion?.cell === cell && document.activeElement !== ta) closeCompletion(); }, 150);
    hideSignature();
    if (cell.type === 'text' && cell.src.trim()) { cell.editing = false; renderCell(cell); }
  });
  attachEditorNavigation(cell);
  hl.innerHTML = highlight(cell.src);
  renderCell(cell);
}

function renderCell(cell) {
  const el = cell.el;
  el.classList.toggle('editing', cell.type === 'code' || cell.editing);
  el.classList.toggle('error', !!cell.error);
  el.dataset.status = cell.status;
  if (cell.type === 'text') {
    if (!cell.editing) cell.rendered.innerHTML = markdown(cell.src);
    return;
  }
  cell.countEl.textContent = cell.status === 'running' ? '[*]' : cell.status === 'queued' ? '[ ]' : cell.count != null ? `[${cell.count}]` : '';
  cell.countEl.title = cell.ms != null ? `${cell.ms < 1 ? '<1' : Math.round(cell.ms)} ms` : '';
  renderOutputs(cell);
}

function renderOutputs(cell) {
  const box = cell.outputs;
  box.replaceChildren();
  for (const o of cell.outputs_ || []) box.append(renderOutput(o));
  if (cell.error) {
    const e = cell.error;
    const where = e.line != null ? (e.col != null ? `line ${e.line}, column ${e.col}: ` : `line ${e.line}: `) : '';
    const msg = h('div', { class: 'out-error' }, h('strong', {}, e.syntax ? 'Syntax error' : e.interrupted ? 'Stopped' : 'Error'), ' ', where + e.message);
    if (e.syntax && e.line != null) {
      const line = cell.src.split('\n')[e.line - 1] ?? '';
      msg.append(h('pre', {}, line + '\n' + ' '.repeat(Math.max(0, (e.col ?? 1) - 1)) + '^'));
    }
    box.append(msg);
  }
}

const plots = new Set();
function redrawPlots() {
  for (const p of plots) {
    if (p.root.isConnected) p.draw();
    else { p.ro.disconnect(); plots.delete(p); }
  }
}

function renderOutput(o) {
  if (o.kind === 'plot') {
    const div = h('div', { class: 'out out-plot' });
    queueMicrotask(() => plots.add(new Plot(div, o.plot, (x0, x1) =>
      kernel.call('plot', { fns: o.plot.series.map((s) => s.label), v: o.plot.var, x0, x1 }))));
    return div;
  }
  if (o.kind === 'cplot') {
    const div = h('div', { class: 'out out-plot' });
    queueMicrotask(() => plots.add(new ComplexPlot(div, o.cplot, (v, w, hh) =>
      kernel.call('cplot', { fn: o.cplot.fn, v: o.cplot.var, ...v, w, h: hh }))));
    return div;
  }
  if (o.kind === 'string') return h('pre', { class: 'out out-string' }, o.text);
  const math = h('div', { class: 'math' });
  math.innerHTML = o.mathml;
  const text = h('pre', { class: 'as-text' }, o.text);
  const copy = (what, val) => h('button', {
    title: `Copy as ${what}`,
    onclick: (ev) => { ev.stopPropagation(); navigator.clipboard?.writeText(val).then(() => toast(`Copied ${what}`)); },
  }, what);
  const out = h('div', { class: `out out-${o.kind}`, title: 'Click to toggle plain text', onclick: () => out.classList.toggle('show-text') },
    math, text, h('div', { class: 'out-actions' }, copy('text', o.text), copy('LaTeX', o.latex)));
  return out;
}

// Live preview of what is being typed, rendered as math.
const previewTimers = new Map();
function schedulePreview(cell) {
  if (cell.type !== 'code') return;
  clearTimeout(previewTimers.get(cell.id));
  previewTimers.set(cell.id, setTimeout(() => {
    const src = cell.src.trim();
    let html = '';
    if (src && !src.includes('\n') && /[\^/]|sqrt|int|sum|diff|lim/.test(src)) {
      try { html = JSON.parse(K.kernel_preview(src)); } catch { html = ''; }
    }
    cell.preview.innerHTML = html;
  }, 120));
}

// ---------------------------------------------------------------------------
// Cell operations

function indexOf(cell) { return state.cells.indexOf(cell); }

function insertCell(afterIndex, type = 'code', src = '', focus = true) {
  const c = newCell(type, src);
  state.cells.splice(afterIndex + 1, 0, c);
  layout();
  if (focus) focusCell(c);
  return c;
}

function deleteCell(cell) {
  const i = indexOf(cell);
  state.cells.splice(i, 1);
  if (state.cells.length === 0) state.cells.push(newCell());
  layout();
  focusCell(state.cells[Math.min(i, state.cells.length - 1)]);
  toast('Cell deleted', 'Undo', () => { state.cells.splice(i, 0, cell); layout(); focusCell(cell); });
}

function moveCell(cell, d) {
  const i = indexOf(cell), j = i + d;
  if (j < 0 || j >= state.cells.length) return;
  [state.cells[i], state.cells[j]] = [state.cells[j], state.cells[i]];
  layout();
  cell.ta.focus();
}

function toggleType(cell) {
  const i = indexOf(cell);
  const c = newCell(cell.type === 'code' ? 'text' : 'code', cell.src);
  c.editing = true;
  state.cells[i] = c;
  layout();
  focusCell(c);
}

function editText(cell) {
  cell.editing = true;
  renderCell(cell);
  cell.ta.focus();
}

function focusCell(cell, atEnd = false) {
  if (!cell) return;
  if (cell.type === 'text' && !cell.editing) { cell.el.scrollIntoView({ block: 'nearest' }); editText(cell); }
  cell.ta.focus();
  const p = atEnd ? cell.ta.value.length : 0;
  cell.ta.setSelectionRange(p, p);
  cell.el.scrollIntoView({ block: 'nearest' });
}

function markStale(cell) {
  if (cell.type === 'code' && cell.count != null) cell.el.classList.add('stale');
}

// ---------------------------------------------------------------------------
// Execution

/** Runs cells one after the other through the worker. */
function enqueue(cells) {
  for (const c of cells) {
    if (c.type !== 'code' || state.queue.includes(c) || state.running === c) continue;
    c.status = 'queued';
    renderCell(c);
    state.queue.push(c);
  }
  pump();
}

async function pump() {
  if (state.running) return;
  const cell = state.queue.shift();
  if (!cell) return;
  state.running = cell;
  cell.status = 'running';
  cell.el.classList.remove('stale');
  renderCell(cell);
  const res = await kernel.call('eval', { src: cell.src });
  state.running = null;
  cell.count = ++state.counter;
  cell.ms = res.ms;
  cell.outputs_ = res.outputs || [];
  cell.error = res.error ? { ...res.error, interrupted: !!res.interrupted } : null;
  cell.status = res.ok ? 'done' : 'error';
  renderCell(cell);
  if (res.interrupted) {
    for (const c of state.queue) { c.status = 'idle'; renderCell(c); }
    state.queue = [];
    return;
  }
  pump();
}

/** Runs a cell, then every later cell that (transitively) reads what it defines. */
function runFrom(cell) {
  if (cell.type === 'text') { cell.editing = false; renderCell(cell); return; }
  const batch = [cell];
  if ($('#auto-deps').checked) {
    const changed = new Set(analyze(cell.src).defs);
    for (const c of state.cells.slice(indexOf(cell) + 1)) {
      if (c.type !== 'code' || c.count == null || changed.size === 0) continue;
      const a = analyze(c.src);
      if (a.uses.some((u) => changed.has(u))) {
        batch.push(c);
        a.defs.forEach((d) => changed.add(d));
      }
    }
  }
  enqueue(batch);
}

function analyze(src) {
  try { return JSON.parse(K.kernel_analyze(src)); } catch { return { defs: [], uses: [] }; }
}

async function runAll() {
  await kernel.call('reset');
  state.counter = 0;
  enqueue(state.cells.filter((c) => c.type === 'code' && c.src.trim()));
}

/** Stops the computation by restarting the worker, then restores the state
 *  of the cells that had already run. */
async function stop() {
  const cell = state.running;
  if (!kernel.busy) return;
  const before = cell ? state.cells.slice(0, indexOf(cell)).filter((c) => c.type === 'code' && c.count != null && !c.error) : [];
  kernel.restart('Interrupted.');
  if (before.length) {
    toast(`Kernel restarted — replaying ${before.length} cell${before.length > 1 ? 's' : ''} to restore its state`);
    // Posted together so the worker replays them before anything run later.
    await Promise.all(before.map((c) => kernel.call('eval', { src: c.src })));
  } else toast('Kernel restarted');
}

async function restart() {
  if (kernel.busy) kernel.restart('Kernel restarted.');
  else await kernel.call('reset');
  state.counter = 0;
  for (const c of state.cells) if (c.type === 'code') { c.count = null; c.status = 'idle'; c.el.classList.add('stale'); renderCell(c); }
  toast('Kernel restarted: all variables cleared');
}

function clearOutputs() {
  for (const c of state.cells) { c.outputs_ = []; c.error = null; c.count = null; c.status = 'idle'; c.el?.classList.remove('stale'); if (c.el) renderCell(c); }
}

// ---------------------------------------------------------------------------
// Keyboard

function lineInfo(ta) {
  const v = ta.value, p = ta.selectionStart;
  return { first: !v.slice(0, p).includes('\n'), last: !v.slice(ta.selectionEnd).includes('\n') };
}

function onKey(e, cell) {
  const ta = cell.ta;
  if (completion && completion.cell === cell) {
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); moveCompletion(e.key === 'ArrowDown' ? 1 : -1); return; }
    // A list that opened by itself takes Enter only once the user moved in it.
    if (e.key === 'Tab' || (e.key === 'Enter' && !e.shiftKey && !e.ctrlKey && !e.metaKey && !e.altKey && (!completion.auto || completion.moved))) {
      e.preventDefault(); acceptCompletion(); return;
    }
    if (e.key === 'Escape') { e.preventDefault(); closeCompletion(); return; }
    if (e.key === 'Enter') closeCompletion();
  }
  const i = indexOf(cell);
  if (e.key === 'Enter' && (e.shiftKey || e.ctrlKey || e.metaKey || e.altKey)) {
    e.preventDefault();
    runFrom(cell);
    if (e.ctrlKey || e.metaKey) return;
    if (e.altKey || i === state.cells.length - 1) insertCell(i, 'code');
    else focusCell(state.cells[i + 1]);
    return;
  }
  if (e.key === 'Tab' && !e.shiftKey) {
    e.preventDefault();
    const word = wordBefore(ta);
    if (word && cell.type === 'code') openCompletion(cell, word);
    else insertText(ta, '  ');
    return;
  }
  if (e.key === 'F1') {
    // Documentation of the name under the caret, or of the enclosing call.
    e.preventDefault();
    const word = wordAtCaret(ta);
    const name = docFor.has(word) ? word : enclosingCall(ta.value, ta.selectionStart)?.name;
    showHelp(name && docFor.has(name) ? docFor.get(name).name : word);
    return;
  }
  if (e.key === 'F12' && cell.type === 'code') {
    e.preventDefault();
    const word = wordAtCaret(ta);
    if (word) goToDefinition(word, cell);
    return;
  }
  if (e.key === ' ' && e.ctrlKey) {
    e.preventDefault();
    openCompletion(cell, wordBefore(ta) || '');
    return;
  }
  if (e.key === 'Escape') {
    if (signature) { hideSignature(); return; }
    ta.blur(); return;
  }
  if (e.key === 'ArrowUp' && lineInfo(ta).first && ta.selectionStart === ta.selectionEnd && i > 0) {
    e.preventDefault(); focusCell(state.cells[i - 1], true); return;
  }
  if (e.key === 'ArrowDown' && lineInfo(ta).last && ta.selectionStart === ta.selectionEnd && i < state.cells.length - 1) {
    e.preventDefault(); focusCell(state.cells[i + 1]); return;
  }
  // Auto-close brackets when the next character is not a word character.
  const pairs = { '(': ')', '[': ']' };
  if (pairs[e.key] && cell.type === 'code' && !/\w/.test(ta.value[ta.selectionEnd] ?? '')) {
    e.preventDefault();
    const sel = ta.value.slice(ta.selectionStart, ta.selectionEnd);
    insertText(ta, e.key + sel + pairs[e.key], 1 + sel.length);
    return;
  }
  if ((e.key === ')' || e.key === ']') && ta.value[ta.selectionStart] === e.key && ta.selectionStart === ta.selectionEnd) {
    e.preventDefault();
    ta.setSelectionRange(ta.selectionStart + 1, ta.selectionStart + 1);
  }
}

function insertText(ta, text, caretOffset = text.length) {
  const s = ta.selectionStart;
  ta.setRangeText(text, s, ta.selectionEnd, 'end');
  ta.setSelectionRange(s + caretOffset, s + caretOffset);
  ta.dispatchEvent(new Event('input'));
}

// ---------------------------------------------------------------------------
// Completion and signature help

let completion = null;
let signature = null;
let showHelp = () => {};

function wordBefore(ta) {
  const m = ta.value.slice(0, ta.selectionStart).match(/[A-Za-z_Ͱ-Ͽ][A-Za-z0-9_Ͱ-Ͽ]*$/);
  return m ? m[0] : '';
}

// Top-level definitions in the notebook's code cells, in notebook order:
// `f(x) = ...`, `f(x) := ...`, `x = ...`, and lambdas `g = (a, b) -> ...`.
const DEF_RE = /^([ \t]*)([A-Za-z_Ͱ-Ͽ][\wͰ-Ͽ]*)[ \t]*(?:\(([^()]*)\))?[ \t]*:?=(?!=)[ \t]*(.*)$/gm;

function definitionSites() {
  const out = [];
  for (const cell of state.cells) {
    if (cell.type !== 'code') continue;
    for (const m of cell.src.matchAll(DEF_RE)) {
      const name = m[2];
      let params = m[3] != null ? m[3].split(',').map((p) => p.trim()).filter(Boolean) : null;
      const lambda = params == null && m[4].match(/^(?:\(([^()]*)\)|([A-Za-z_Ͱ-Ͽ][\wͰ-Ͽ]*))\s*->/);
      if (lambda) params = (lambda[1] ?? lambda[2]).split(',').map((p) => p.trim()).filter(Boolean);
      out.push({ name, params, cell, index: m.index + m[1].length, line: m[0].trim() });
    }
  }
  return out;
}

// Names defined in the notebook: functions with their parameters, variables.
// The last definition wins, as when the notebook runs top to bottom.
function userDefinitions() {
  const out = new Map();
  for (const { name, params, line } of definitionSites()) {
    out.set(name, params
      ? { name, sig: `${name}(${params.join(', ')})`, params, desc: 'Defined in this notebook.', source: line, user: true, fn: true }
      : { name, sig: name, params: [], desc: 'Variable defined in this notebook.', source: line, user: true, fn: false });
  }
  return out;
}

function candidates(prefix) {
  const user = userDefinitions();
  const all = [...user.values()];
  for (const [n, d] of docFor) if (!user.has(n)) all.push({ ...d, name: n, alias: n !== d.name ? d.name : null, fn: d.group !== 'Constants' });
  const lower = prefix.toLowerCase();
  const rank = (c) => {
    if (c.name.startsWith(prefix)) return 0;
    if (c.name.toLowerCase().startsWith(lower)) return 1;
    // Also match inside names (eig → neigenvals) and words of names (val → eigenvals).
    if (lower.length >= 2 && c.name.toLowerCase().includes(lower)) return 2;
    return -1;
  };
  return all
    .map((c) => ({ c, r: rank(c) }))
    // A function or builtin typed in full stays listed, with its documentation
    // and arguments; one of your own variables has nothing more to show.
    .filter(({ c, r }) => r >= 0 && (c.name !== prefix || c.fn || !c.user))
    // User names first, then canonical names before aliases, then shorter names.
    .sort((a, b) => a.r - b.r || (b.c.user ? 1 : 0) - (a.c.user ? 1 : 0) || (a.c.alias ? 1 : 0) - (b.c.alias ? 1 : 0) || a.c.name.length - b.c.name.length || a.c.name.localeCompare(b.c.name))
    .map(({ c }) => c);
}

function caretRect(cell) {
  cell.hl.innerHTML = highlight(cell.ta.value, cell.ta.selectionStart);
  const r = $('.caret-mark', cell.hl).getBoundingClientRect();
  cell.hl.innerHTML = highlight(cell.ta.value);
  return r;
}

function openCompletion(cell, prefix, auto = false) {
  const items = candidates(prefix).slice(0, 60);
  closeCompletion();
  if (items.length === 0) return;
  if (items.length === 1 && !auto) { insertCompletion(cell, prefix, items[0]); return; }
  const mark = caretRect(cell);
  const list = h('ul', { class: 'completion-list', role: 'listbox', id: `completion-${cell.id}` });
  items.forEach((c, k) => {
    const params = c.fn && c.params.length ? `(${c.params.join(', ')})` : c.fn ? '()' : '';
    list.append(h('li', { role: 'option', class: k === 0 ? 'active' : '', 'aria-selected': k === 0 ? 'true' : 'false',
      onmousedown: (e) => { e.preventDefault(); completion.index = k; acceptCompletion(); },
      onmousemove: () => { if (completion.index !== k) { completion.index = k; showActive(); } } },
    h('b', {}, c.name), h('code', {}, params),
    h('span', { class: 'kind' }, c.user ? 'yours' : c.alias ? `→ ${c.alias}` : c.group)));
  });
  const detail = h('div', { class: 'completion-detail' });
  const box = h('div', { class: 'completion' }, list, detail);
  box.style.left = `${Math.max(8, Math.min(mark.left + window.scrollX, window.scrollX + innerWidth - 480))}px`;
  box.style.top = `${mark.bottom + window.scrollY + 4}px`;
  document.body.append(box);
  completion = { cell, prefix, items, index: 0, el: box, list, detail, auto, moved: false };
  cell.ta.setAttribute('aria-controls', list.id);
  showActive();
}

function docDetail(c) {
  const kids = [h('div', { class: 'sig' }, c.sig), h('div', {}, c.desc)];
  if (c.aliases?.length) kids.push(h('div', { class: 'muted' }, `Also: ${c.aliases.join(', ')}`));
  if (c.example) kids.push(h('div', { class: 'muted' }, 'Example: ', h('code', {}, c.example)));
  return kids;
}

function showActive() {
  const c = completion;
  [...c.list.children].forEach((li, k) => {
    li.classList.toggle('active', k === c.index);
    li.setAttribute('aria-selected', k === c.index ? 'true' : 'false');
  });
  c.list.children[c.index].scrollIntoView({ block: 'nearest' });
  c.detail.replaceChildren(...docDetail(c.items[c.index]));
}

function moveCompletion(d) {
  const c = completion;
  c.index = (c.index + d + c.items.length) % c.items.length;
  c.moved = true;
  showActive();
}

function acceptCompletion() {
  const c = completion;
  closeCompletion();
  insertCompletion(c.cell, c.prefix, c.items[c.index]);
}

function insertCompletion(cell, prefix, item) {
  const ta = cell.ta;
  const isFn = item.fn && ta.value[ta.selectionStart] !== '(';
  // Replace the typed prefix (it may differ in case from the name).
  ta.setSelectionRange(ta.selectionStart - prefix.length, ta.selectionStart);
  insertText(ta, item.name + (isFn ? '()' : ''), item.name.length + (isFn ? 1 : 0));
  updateSignature(cell);
}

function closeCompletion() {
  if (completion) {
    completion.cell.ta.removeAttribute('aria-controls');
    completion.el.remove();
    completion = null;
  }
}

// The call around the caret: its name and the index of the argument being typed.
function enclosingCall(src, caret) {
  let depth = 0, arg = 0;
  for (let i = caret - 1; i >= 0 && caret - i < 4000; i--) {
    const ch = src[i];
    if (ch === ')' || ch === ']') depth++;
    else if (ch === '(' || ch === '[') {
      if (depth > 0) { depth--; continue; }
      if (ch === '[') { arg = 0; continue; } // inside a list argument
      const m = src.slice(0, i).match(/([A-Za-z_Ͱ-Ͽ][A-Za-z0-9_Ͱ-Ͽ]*)(\s*)$/);
      if (!m) { arg = 0; continue; } // a parenthesized group
      return { name: m[1], arg };
    } else if (ch === ',' && depth === 0) arg++;
    else if (ch === '\n' && depth === 0 && /^\s*#/.test(src.slice(i + 1))) break;
  }
  return null;
}

function updateSignature(cell) {
  const ta = cell.ta;
  if (cell.type !== 'code' || document.activeElement !== ta || ta.selectionStart !== ta.selectionEnd) { hideSignature(); return; }
  const call = enclosingCall(ta.value, ta.selectionStart);
  const user = call && userDefinitions().get(call.name);
  const d = call && (user?.fn ? user : docFor.get(call.name));
  if (!d || !d.params?.length && d.group === 'Constants') { hideSignature(); return; }
  // Which parameter is active: a trailing "..." repeats the one before it.
  const ps = d.params;
  let active = call.arg;
  if (ps.at(-1) === '...' && active >= ps.length - 1) active = ps.length - 2;
  const types = d.types ?? [];
  const sig = h('div', { class: 'sig' }, h('b', {}, call.name), '(');
  ps.forEach((p, k) => {
    if (k) sig.append(', ');
    const param = types[k] ? [p, h('span', { class: 'type' }, `: ${types[k]}`)] : [p];
    sig.append(k === active ? h('em', {}, ...param) : h('span', {}, ...param));
  });
  sig.append(')');
  const kids = [sig, h('div', { class: 'desc' }, d.desc)];
  // What the argument being typed should be.
  const t = types[active];
  if (t) {
    const meaning = baseTypes(t).map((b) => h('div', {}, h('b', {}, b), ' — ', TYPE_DOCS.get(b) ?? ''));
    kids.push(h('div', { class: 'arg' }, h('div', { class: 'arg-name' }, `${ps[active]}: ${t}`), ...meaning));
  }
  const el = signature?.el ?? h('div', { class: 'sighelp', role: 'tooltip' });
  el.replaceChildren(...kids);
  if (!signature) document.body.append(el);
  const mark = caretRect(cell);
  const lineTop = mark.top + window.scrollY;
  el.style.left = `${Math.max(8, Math.min(mark.left + window.scrollX - 12, window.scrollX + innerWidth - el.offsetWidth - 8))}px`;
  el.style.top = `${lineTop - el.offsetHeight - 6}px`;
  signature = { cell, el };
}

function hideSignature() {
  if (signature) { signature.el.remove(); signature = null; }
}

// ---------------------------------------------------------------------------
// Hover documentation and go to definition

const IS_MAC = /Mac|iPhone|iPad/.test(navigator.platform || navigator.userAgent);
const MOD_KEY = IS_MAC ? '⌘' : 'Ctrl';
const modHeld = (e) => (IS_MAC ? e.metaKey : e.ctrlKey);
let hover = null; // { cell, name, span, timer, el }
let lastPointer = null; // { cell, x, y }

// The identifier under a point of a cell's editor, from the highlighted overlay.
function tokenAt(cell, x, y) {
  for (const span of cell.hl.querySelectorAll('.tk-builtin, .tk-fn, .tk-ident, .tk-const')) {
    for (const r of span.getClientRects()) {
      if (x >= r.left - 1 && x <= r.right + 1 && y >= r.top && y <= r.bottom) return { name: span.textContent, span, rect: r };
    }
  }
  return null;
}

// What a name refers to: definitions in the notebook (the one in effect for
// `from` first), or a builtin's documentation.
function resolveName(name, from) {
  const sites = definitionSites().filter((d) => d.name === name);
  if (sites.length) {
    const at = indexOf(from);
    const before = sites.filter((d) => indexOf(d.cell) <= at);
    return { kind: 'user', site: before.length ? before[before.length - 1] : sites[0], sites, builtin: docFor.get(name) };
  }
  const doc = docFor.get(name);
  return doc ? { kind: 'builtin', doc } : null;
}

function whereText(site, from) {
  const d = indexOf(site.cell) - indexOf(from);
  const line = site.cell.src.slice(0, site.index).split('\n').length;
  const lines = site.cell.src.split('\n').length > 1 ? `, line ${line}` : '';
  if (d === 0) return `Defined in this cell${lines}`;
  return `Defined ${Math.abs(d)} cell${Math.abs(d) > 1 ? 's' : ''} ${d < 0 ? 'above' : 'below'}${lines}`;
}

function showHover(cell, tok) {
  const res = resolveName(tok.name, cell);
  if (!res) return;
  const kids = [];
  if (res.kind === 'user') {
    const s = res.site;
    kids.push(h('code', { class: 'src' }, s.line.length > 160 ? s.line.slice(0, 157) + '…' : s.line));
    const more = res.sites.length > 1 ? ` · ${res.sites.length} definitions` : '';
    kids.push(h('div', { class: 'muted' }, whereText(s, cell) + more));
    if (res.builtin) kids.push(h('div', { class: 'muted' }, `Hides the builtin ${res.builtin.sig}`));
    kids.push(h('div', { class: 'hint' }, `${MOD_KEY}-click to go to the definition`));
  } else {
    const d = res.doc;
    kids.push(...docDetail(d));
    if (tok.name !== d.name) kids.splice(1, 0, h('div', { class: 'muted' }, `${tok.name} is another name for ${d.name}`));
    kids.push(h('div', { class: 'hint' }, `${MOD_KEY}-click or F1 to open it in Help`));
  }
  hideHover();
  const el = h('div', { class: 'hovertip', role: 'tooltip' }, kids);
  document.body.append(el);
  const r = tok.rect;
  const below = r.bottom + 6 + el.offsetHeight < innerHeight;
  el.style.left = `${Math.max(8, Math.min(r.left, innerWidth - el.offsetWidth - 8)) + window.scrollX}px`;
  el.style.top = `${(below ? r.bottom + 6 : r.top - el.offsetHeight - 6) + window.scrollY}px`;
  hover = { cell, name: tok.name, el };
}

function hideHover() {
  if (hover?.timer) clearTimeout(hover.timer);
  hover?.el?.remove();
  hover = null;
}

// Underlines the name under the pointer while the modifier key is down.
function updateLink(e) {
  for (const s of document.querySelectorAll('.hl .tk-link')) s.classList.remove('tk-link');
  if (!lastPointer) return;
  const { cell, x, y } = lastPointer;
  const tok = modHeld(e) && tokenAt(cell, x, y);
  const ok = tok && resolveName(tok.name, cell);
  if (ok) tok.span.classList.add('tk-link');
  cell.ta.style.cursor = ok ? 'pointer' : '';
}

function onEditorPointer(e, cell) {
  if (cell.type !== 'code') return;
  lastPointer = { cell, x: e.clientX, y: e.clientY };
  updateLink(e);
  if (e.buttons) { hideHover(); return; } // selecting text
  const tok = tokenAt(cell, e.clientX, e.clientY);
  if (hover && tok && hover.cell === cell && hover.name === tok.name) return;
  hideHover();
  if (!tok) return;
  hover = {
    cell, name: tok.name,
    // Look again when the delay ends: output arriving above can move the text.
    timer: setTimeout(() => {
      const now = lastPointer?.cell === cell && tokenAt(cell, lastPointer.x, lastPointer.y);
      if (now && now.name === tok.name) showHover(cell, now);
      else hover = null;
    }, 350),
  };
}

// Go to where `name` is defined: its cell in the notebook, or its Help entry.
function goToDefinition(name, from) {
  hideHover();
  const res = resolveName(name, from);
  if (!res) { toast(`No definition of ${name}`); return; }
  if (res.kind === 'builtin') { showHelp(res.doc.name); return; }
  const { cell, index } = res.site;
  focusCell(cell);
  cell.ta.setSelectionRange(index, index + name.length);
  cell.el.scrollIntoView({ block: 'center', behavior: 'smooth' });
  cell.el.classList.remove('flash');
  void cell.el.offsetWidth; // restart the animation
  cell.el.classList.add('flash');
  updateSignature(cell);
}

function wordAtCaret(ta) {
  const v = ta.value, p = ta.selectionStart;
  return (v.slice(0, p).match(/[A-Za-z_Ͱ-Ͽ][\wͰ-Ͽ]*$/)?.[0] ?? '') + (v.slice(p).match(/^[\wͰ-Ͽ]*/)?.[0] ?? '');
}

function attachEditorNavigation(cell) {
  const ta = cell.ta;
  ta.addEventListener('mousemove', (e) => onEditorPointer(e, cell));
  ta.addEventListener('mouseleave', () => { hideHover(); lastPointer = null; ta.style.cursor = ''; updateLink({}); });
  ta.addEventListener('mousedown', (e) => {
    hideHover();
    if (!modHeld(e) || e.button !== 0 || cell.type !== 'code') return;
    const tok = tokenAt(cell, e.clientX, e.clientY);
    if (!tok || !resolveName(tok.name, cell)) return;
    e.preventDefault();
    goToDefinition(tok.name, cell);
  });
  ta.addEventListener('scroll', hideHover);
}

document.addEventListener('keydown', (e) => { if (e.key === 'Meta' || e.key === 'Control') updateLink(e); else hideHover(); });
document.addEventListener('keyup', (e) => { if (e.key === 'Meta' || e.key === 'Control') updateLink(e); });
window.addEventListener('scroll', hideHover, { passive: true });
window.addEventListener('blur', () => { hideHover(); updateLink({}); });

// ---------------------------------------------------------------------------
// Persistence and sharing

let saveTimer;
function save() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(() => {
    try { localStorage.setItem(STORE_KEY, JSON.stringify(serialize())); } catch { /* storage full or disabled */ }
  }, 300);
}

function serialize() {
  return { version: 1, cells: state.cells.map((c) => ({ type: c.type, src: c.src })) };
}

function load(doc) {
  state.cells = (doc.cells || []).map((c) => {
    const cell = newCell(c.type === 'text' ? 'text' : 'code', String(c.src ?? ''));
    cell.editing = cell.type === 'code' || !cell.src.trim();
    return cell;
  });
  if (state.cells.length === 0) state.cells.push(newCell());
  state.counter = 0;
  layout();
}

const b64url = {
  enc: (buf) => btoa(String.fromCharCode(...new Uint8Array(buf))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, ''),
  dec: (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0)),
};

async function pack(obj) {
  const stream = new Blob([JSON.stringify(obj)]).stream().pipeThrough(new CompressionStream('deflate-raw'));
  return b64url.enc(await new Response(stream).arrayBuffer());
}

async function unpack(s) {
  const stream = new Blob([b64url.dec(s)]).stream().pipeThrough(new DecompressionStream('deflate-raw'));
  return JSON.parse(await new Response(stream).text());
}

async function share() {
  const url = `${location.origin}${location.pathname}#nb=${await pack(serialize())}`;
  history.replaceState(null, '', url);
  try { await navigator.clipboard.writeText(url); toast('Link copied to the clipboard'); }
  catch { toast('Link is in the address bar'); }
}

function download() {
  const blob = new Blob([JSON.stringify(serialize(), null, 2)], { type: 'application/json' });
  const a = h('a', { href: URL.createObjectURL(blob), download: 'notebook.casnb.json' });
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}

function upload() {
  const input = h('input', { type: 'file', accept: '.json,.casnb,application/json,text/plain' });
  input.onchange = async () => {
    const f = input.files[0];
    if (!f) return;
    const text = await f.text();
    try { load(JSON.parse(text)); }
    catch { load({ cells: text.split(/\n\s*\n/).map((src) => ({ type: 'code', src })) }); }
    toast(`Opened ${f.name}`);
  };
  input.click();
}

// ---------------------------------------------------------------------------
// Example notebooks (web/notebooks/<id>.md)

async function fetchExample(id) {
  const r = await fetch(new URL(`./notebooks/${id}.md`, import.meta.url));
  if (!r.ok) throw new Error(`${r.status}`);
  return { cells: parseNotebook(await r.text()) };
}

function showRendered() {
  for (const c of state.cells) if (c.type === 'text' && c.src.trim()) { c.editing = false; renderCell(c); }
}

/** Replaces the notebook by an example and runs it; Undo brings back the
 *  previous notebook. */
async function openExample(id) {
  let doc;
  try { doc = await fetchExample(id); } catch { toast(`Could not load the example “${notebookTitle(id)}”`); return; }
  const prev = serialize();
  load(doc);
  showRendered();
  history.replaceState(null, '', `${location.pathname}${location.search}#example=${id}`);
  window.scrollTo(0, 0);
  toast(`Opened “${notebookTitle(id)}”`, 'Undo', () => {
    load(prev);
    showRendered();
    history.replaceState(null, '', location.pathname + location.search);
  });
  await runAll();
}

function buildExamplesMenu() {
  const btn = $('#examples');
  const menu = $('#examples-menu');
  const items = NOTEBOOKS.map((n) => h('button', {
    role: 'menuitem', class: 'menu-item', 'data-id': n.id,
    onclick: () => { close(); openExample(n.id); },
  }, h('b', {}, n.title), h('span', {}, n.summary)));
  menu.replaceChildren(...items);
  const open = () => { menu.hidden = false; btn.setAttribute('aria-expanded', 'true'); items[0].focus(); };
  const close = () => { menu.hidden = true; btn.setAttribute('aria-expanded', 'false'); };
  btn.onclick = (e) => { e.stopPropagation(); if (menu.hidden) open(); else close(); };
  document.addEventListener('click', (e) => { if (!menu.hidden && !menu.contains(e.target)) close(); });
  menu.addEventListener('keydown', (e) => {
    const i = items.indexOf(document.activeElement);
    if (e.key === 'ArrowDown') { e.preventDefault(); items[(i + 1) % items.length].focus(); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); items[(i - 1 + items.length) % items.length].focus(); }
    else if (e.key === 'Escape') { close(); btn.focus(); }
  });
}

// ---------------------------------------------------------------------------
// Toasts, help, theme

function toast(msg, action, fn) {
  const t = h('div', { class: 'toast', role: 'status' }, msg);
  if (action) t.append(h('button', { onclick: () => { fn(); t.remove(); } }, action));
  $('#toasts').append(t);
  setTimeout(() => t.classList.add('fade'), action ? 5000 : 2200);
  setTimeout(() => t.remove(), action ? 5600 : 2800);
}

// The reference manual (web/reference/*.md), loaded on first use.
let reference = null;
function loadReference() {
  reference ??= Promise.all(TOPICS.map(async (file) => {
    const r = await fetch(new URL(`./reference/${file}.md`, import.meta.url));
    if (!r.ok) throw new Error(`reference/${file}.md: HTTP ${r.status}`);
    return parseTopic(await r.text(), file);
  })).then((topics) => {
    const pages = new Map();
    for (const t of topics) for (const p of t.pages) pages.set(p.name, { topic: t, page: p });
    return { topics, pages };
  });
  reference.catch(() => { reference = null; });
  return reference;
}

function buildHelp() {
  const panel = $('#help-body');
  const filter = $('#help-filter');
  const groups = [];
  for (const d of FN_DOCS) {
    let g = groups.find((x) => x.name === d.group);
    if (!g) groups.push(g = { name: d.group, items: [] });
    g.items.push(d);
  }
  // The view: null for the index, { page: name } or { topic: file }.
  let view = null;
  const history = [];
  let token = 0; // bumped on every render, to cancel a page's live examples
  const open = (v) => {
    history.push(view);
    view = v;
    filter.value = '';
    show();
  };
  const back = () => { view = history.length ? history.pop() : null; show(); };
  const home = () => { history.length = 0; view = null; show(); };
  const show = () => {
    token++;
    document.body.classList.add('help-open');
    document.body.classList.toggle('help-page', view != null);
    panel.scrollTop = 0;
    if (view) renderView(view, token); else renderIndex();
  };
  const openGroup = async (g) => {
    const ref = await loadReference();
    const hit = ref.pages.get(g.items[0].name);
    if (hit) open({ topic: hit.topic.file });
  };

  const example = (src) => h('code', { class: 'example', title: 'Run in a new cell', onclick: () => tryExample(src) }, src);
  const renderIndex = () => {
    const q = filter.value.trim().toLowerCase();
    const hit = (...texts) => !q || texts.some((t) => t.toLowerCase().includes(q));
    panel.replaceChildren();
    const lang = LANGUAGE.filter(([src, desc]) => hit(src, desc));
    if (lang.length) {
      panel.append(h('h3', {}, 'Language'));
      panel.append(h('dl', {}, lang.flatMap(([src, desc]) => [h('dt', {}, example(src)), h('dd', {}, desc)])));
    }
    const types = [...TYPE_DOCS].filter(([t, desc]) => hit(t, desc) || (q && 'argument types'.includes(q)));
    if (types.length) {
      panel.append(h('h3', {}, 'Argument types'));
      panel.append(h('dl', { class: 'types' }, types.flatMap(([t, desc]) => [h('dt', {}, h('span', { class: 'sig' }, t)), h('dd', {}, desc)])));
    }
    // An exact name match comes first.
    const exact = q && docFor.get(filter.value.trim());
    for (const g of groups) {
      const shown = g.items.filter((d) => hit(d.name, d.desc, d.group, ...d.aliases));
      if (!shown.length) continue;
      panel.append(h('h3', {}, h('a', { href: '#', class: 'ref-link', title: `Overview of ${g.name}`, onclick: (e) => { e.preventDefault(); openGroup(g); } }, g.name)));
      const dl = h('dl');
      for (const d of shown) {
        const dt = h('dt', { id: `doc-${d.name}`, class: d === exact ? 'exact' : '' },
          h('a', { href: '#', class: 'sig ref-link', title: 'Open the reference page', onclick: (e) => { e.preventDefault(); open({ page: d.name }); } }, d.sig));
        if (d.aliases.length) dt.append(h('span', { class: 'aliases' }, ` also ${d.aliases.join(', ')}`));
        dl.append(dt, h('dd', {}, d.desc, d.example ? h('div', {}, example(d.example)) : null));
      }
      panel.append(dl);
    }
    if (exact) $(`#doc-${CSS.escape(exact.name)}`, panel)?.scrollIntoView({ block: 'nearest' });
    if (!panel.children.length) panel.append(h('p', { class: 'help-note' }, 'No function matches.'));
    else if (!q) panel.append(keys);
  };

  // --- reference pages -----------------------------------------------------
  const tex = (src, inline) => texToMathML(src, !inline);
  // Markdown with LaTeX formulas; `name` in backticks links to its page.
  const prose = (md, ref) => {
    const div = h('div', { class: 'ref-text' });
    div.innerHTML = markdown(md, tex);
    for (const c of div.querySelectorAll('code')) {
      const d = docFor.get(c.textContent);
      if (d && ref.pages.has(d.name) && d.name !== view?.page) {
        c.classList.add('ref-link');
        c.title = `Open the page of ${d.name}`;
        c.onclick = () => open({ page: d.name });
      }
    }
    return div;
  };
  // An example block: inputs that run in the notebook, and their outputs,
  // first as recorded, then as the page's own kernel renders them.
  const exampleBlock = (items, blocks) => {
    const box = h('div', { class: 'ref-example' });
    const outs = [];
    items.forEach((it, k) => {
      const src = items.slice(0, k + 1).map((x) => x.input).join('\n');
      box.append(h('div', { class: 'ref-in', title: 'Run in a new cell (with the inputs above it)', onclick: () => tryExample(src) },
        h('span', { class: 'ref-prompt' }, 'In'), h('code', {}, it.input)));
      const out = h('div', { class: 'ref-out' }, it.output.length ? h('pre', { class: 'ref-recorded' }, it.output.join('\n')) : null);
      outs.push(out);
      box.append(out);
    });
    blocks.push({ items, outs });
    return box;
  };
  const renderNodes = (nodes, into, ref, blocks) => {
    for (const n of nodes) {
      if (n.kind === 'text') into.append(prose(n.md, ref));
      else if (n.kind === 'example') into.append(exampleBlock(n.items, blocks));
    }
  };
  // Runs the examples one block at a time, each in a fresh session, so that
  // the page stays responsive; stops when the page is left.
  const runBlocks = (blocks, my) => {
    let i = 0;
    const step = () => {
      if (my !== token) return;
      if (i >= blocks.length) { K.kernel_reset(); return; }
      const b = blocks[i++];
      try {
        K.kernel_reset();
        b.items.forEach((it, k) => {
          const res = JSON.parse(K.kernel_eval(it.input));
          const kids = (res.outputs || []).map(renderOutput);
          if (res.error) kids.push(h('div', { class: 'out-error' }, h('strong', {}, 'Error'), ' ', res.error.message));
          b.outs[k].replaceChildren(...kids);
        });
      } catch { /* keep the recorded text */ }
      setTimeout(step, 0);
    };
    setTimeout(step, 50);
  };
  const nav = () => h('div', { class: 'ref-nav' },
    h('button', { onclick: back, title: 'Back' }, '← Back'),
    h('button', { onclick: home, title: 'The list of functions' }, 'All functions'));
  const topicLink = (t) => h('a', { href: '#', class: 'ref-link', onclick: (e) => { e.preventDefault(); open({ topic: t.file }); } }, t.title);

  const renderView = async (v, my) => {
    panel.replaceChildren(h('p', { class: 'help-note' }, 'Loading the reference…'));
    let ref;
    try { ref = await loadReference(); } catch (e) {
      panel.replaceChildren(nav(), h('p', { class: 'help-note' }, `The reference could not be loaded: ${e.message}`));
      return;
    }
    if (my !== token) return;
    const art = h('article', { class: 'ref' }, nav());
    const blocks = [];
    if (v.page) {
      const hit = ref.pages.get(v.page);
      if (!hit) { art.append(h('p', { class: 'help-note' }, `No reference page for ${v.page}.`)); panel.replaceChildren(art); return; }
      const { topic, page } = hit;
      const d = docFor.get(page.name);
      art.append(h('div', { class: 'ref-crumb' }, topicLink(topic)), h('h2', { class: 'ref-title' }, page.name));
      if (d?.aliases.length) art.append(h('div', { class: 'ref-aliases' }, `Also: ${d.aliases.join(', ')}`));
      const use = h('div', { class: 'ref-usage' });
      renderNodes(usage(page), use, ref, blocks);
      art.append(use);
      const details = section(page, 'Details');
      if (details.length) {
        art.append(h('h3', {}, 'Details'));
        renderNodes(details, art, ref, blocks);
      }
      const ex = section(page, 'Examples');
      if (ex.length) {
        art.append(h('h3', {}, 'Examples'));
        let into = art;
        let first = true;
        for (const n of ex) {
          if (n.kind === 'heading') {
            into = h('details', { class: 'ref-group', open: first }, h('summary', {}, n.text));
            first = false;
            art.append(into);
          } else renderNodes([n], into, ref, blocks);
        }
      }
      const also = seeAlso(page).filter((n) => ref.pages.has(n));
      if (also.length) {
        art.append(h('h3', {}, 'See also'), h('p', { class: 'ref-also' },
          also.flatMap((n, k) => [k ? ', ' : null, h('a', { href: '#', class: 'ref-link', onclick: (e) => { e.preventDefault(); open({ page: n }); } }, h('code', {}, n))])));
      }
    } else {
      const t = ref.topics.find((x) => x.file === v.topic);
      art.append(h('div', { class: 'ref-crumb' }, 'Guide'), h('h2', { class: 'ref-title' }, t.title));
      renderNodes(t.intro, art, ref, blocks);
      art.append(h('h3', {}, 'Functions'));
      art.append(h('dl', {}, t.pages.flatMap((p) => [
        h('dt', {}, h('a', { href: '#', class: 'sig ref-link', onclick: (e) => { e.preventDefault(); open({ page: p.name }); } }, docFor.get(p.name)?.sig ?? p.name)),
        h('dd', {}, docFor.get(p.name)?.desc ?? '')])));
    }
    panel.replaceChildren(art);
    runBlocks(blocks, my);
  };

  const keys = h('div', {}, h('h3', {}, 'Keys'), h('dl', {},
    h('dt', {}, 'Shift+Enter'), h('dd', {}, 'Run the cell and go to the next one.'),
    h('dt', {}, 'Ctrl+Enter'), h('dd', {}, 'Run the cell and stay.'),
    h('dt', {}, 'Alt+Enter'), h('dd', {}, 'Run and insert a cell below.'),
    h('dt', {}, 'Tab / Ctrl+Space'), h('dd', {}, 'Complete a name; suggestions also appear as you type.'),
    h('dt', {}, 'F1'), h('dd', {}, 'Open the reference page of the function under the caret.'),
    h('dt', {}, `${MOD_KEY}-click / F12`), h('dd', {}, 'Go to the definition of a name (its reference page for builtins). Hover a name for its documentation.'),
    h('dt', {}, '↑ / ↓ at the edges'), h('dd', {}, 'Move between cells.'),
    h('dt', {}, 'Esc'), h('dd', {}, 'Close a popup, then leave the editor.')));
  filter.addEventListener('input', () => {
    if (view) { history.length = 0; view = null; token++; document.body.classList.remove('help-page'); }
    renderIndex();
  });
  renderIndex();
  // Opens the reference page of a builtin, or searches for `name`.
  return (name) => {
    const d = docFor.get(name);
    if (d) { history.length = 0; view = null; open({ page: d.name }); return; }
    history.length = 0;
    view = null;
    filter.value = name;
    show();
  };
}

function tryExample(sig) {
  const at = state.focused ? indexOf(state.focused) : state.cells.length - 1;
  const target = state.focused && !state.focused.src.trim() && state.focused.type === 'code' ? state.focused : insertCell(at, 'code', '', false);
  target.ta.value = sig;
  target.ta.dispatchEvent(new Event('input'));
  runFrom(target);
  focusCell(target, true);
}

function setTheme(t) {
  document.documentElement.dataset.theme = t;
  localStorage.setItem('cas-theme', t);
}

// ---------------------------------------------------------------------------
// Welcome notebook

const WELCOME = [
  ['text', '# Welcome\nA computer algebra system written in MoonBit, running entirely in your browser. Press **Shift+Enter** to run a cell, and open **Help** for the full list of functions. **Examples** has notebooks that introduce calculus, linear algebra, complex analysis, numerical methods, probability and more, including two on computing $\\pi$: by geometry and by algorithms.'],
  ['code', 'expand((x + y)^4)'],
  ['code', 'factor(x^6 - 1)'],
  ['code', 'f(x) = x^3 sin(x)\ndiff(f(x), x)'],
  ['code', 'integrate(1/(x^3 + 1), x)'],
  ['code', 'integrate(exp(-x^2), x, -oo, oo)'],
  ['code', 'limit((1 + 1/n)^n, n, oo)'],
  ['code', 'series(tan(x), x, 0, 8)'],
  ['code', 'solve(x^3 - 6x^2 + 11x - 6 = 0, x)'],
  ['code', 'sum(1/k^2, k, 1, oo)'],
  ['text', '## Linear algebra\nMatrices are lists of rows. Change `a` below and run it: the cells that depend on it re-run by themselves.'],
  ['code', 'a = 2\nM = [[a, 1], [1, a]]'],
  ['code', 'eigenvals(M)'],
  ['code', 'inv(M)'],
  ['code', 'expm([[0, -1], [1, 0]], t)'],
  ['code', 'jordan([[5, 4, 2, 1], [0, 1, -1, -1], [-1, -1, 3, 0], [1, 1, -1, 2]])'],
  ['text', '## Complex analysis\nArithmetic with `I` stays exact. The residue theorem gives contour integrals, here around the circle |z| = 4. In the domain colouring plot, hue is the argument of f(z) and brightness grows with its modulus: zeros and poles are where all the colours meet.'],
  ['code', '(1 + 2I)/(3 - I)'],
  ['code', 'residues(1/(z^4 + 1), z, 0, 2)'],
  ['code', 'contour_integral(1/sin(z), z, 0, 4)'],
  ['code', 'cplot((z^2 - 1)/(z^2 + I), z, -2, 2)'],
  ['text', '## Primes'],
  ['code', 'primepi(10^10)'],
  ['code', 'factorint(2^64 + 1)'],
  ['code', 'listplot(seq([n, primepi(n) - n/log(n)], n, 10, 2000, 10))'],
  ['text', '## Plots\nDrag to pan, scroll to zoom.'],
  ['code', 'plot([sin(x), x - x^3/6], x, -2pi, 2pi)'],
  ['code', '2^200 + 1/3'],
];

// ---------------------------------------------------------------------------
// Startup

async function init() {
  const pill = $('#status');
  kernel = new Kernel((s) => {
    pill.dataset.state = s;
    pill.textContent = { loading: 'loading', busy: 'running', idle: 'ready', error: 'error' }[s];
    pill.title = kernel?.backend ? `Kernel: ${kernel.backend}` : '';
    pill.dataset.backend = kernel?.backend ?? '';
    $('#stop').disabled = s !== 'busy';
  });

  const theme = localStorage.getItem('cas-theme');
  if (theme) document.documentElement.dataset.theme = theme;

  $('#run-all').onclick = runAll;
  $('#stop').onclick = stop;
  $('#restart').onclick = restart;
  $('#clear').onclick = clearOutputs;
  $('#share').onclick = share;
  $('#download').onclick = download;
  $('#upload').onclick = upload;
  $('#new').onclick = () => {
    const prev = serialize();
    load({ cells: [{ type: 'code', src: '' }] });
    history.replaceState(null, '', location.pathname);
    restart();
    toast('New notebook', 'Undo', () => load(prev));
    focusCell(state.cells[0]);
  };
  $('#theme').onclick = () => {
    const cur = document.documentElement.dataset.theme
      || (matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light');
    setTheme(cur === 'dark' ? 'light' : 'dark');
    redrawPlots();
  };
  $('#help').onclick = () => document.body.classList.toggle('help-open');
  $('#help-close').onclick = () => document.body.classList.remove('help-open');
  $('#auto-deps').checked = localStorage.getItem('cas-auto-deps') !== 'off';
  $('#auto-deps').onchange = (e) => localStorage.setItem('cas-auto-deps', e.target.checked ? 'on' : 'off');
  document.addEventListener('keydown', (e) => {
    if ((e.ctrlKey || e.metaKey) && e.key === 's') { e.preventDefault(); save(); toast('Saved in this browser'); }
    if (e.key === 'Escape' && document.body.classList.contains('help-open')) document.body.classList.remove('help-open');
  });
  showHelp = buildHelp();
  buildExamplesMenu();
  window.addEventListener('hashchange', () => {
    const id = location.hash.match(/^#example=([\w-]+)$/)?.[1];
    if (id) openExample(id);
  });

  let doc = null;
  let example = false;
  const m = location.hash.match(/^#nb=(.+)$/);
  if (m) { try { doc = await unpack(m[1]); } catch { toast('Could not read the shared notebook in the link'); } }
  const ex = location.hash.match(/^#example=([\w-]+)$/);
  if (ex) {
    try { doc = await fetchExample(ex[1]); example = true; } catch { toast(`Could not load the example “${ex[1]}”`); }
  }
  if (!doc) { try { doc = JSON.parse(localStorage.getItem(STORE_KEY)); } catch { doc = null; } }
  if (!doc || !doc.cells || doc.cells.length === 0) doc = { cells: WELCOME.map(([type, src]) => ({ type, src })) };
  load(doc);
  // Text cells start rendered.
  showRendered();
  if (example || new URLSearchParams(location.search).has('run')) runAll();
}

init();
