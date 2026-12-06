// The notebook: cells, editor, execution queue, reactive updates, persistence.
// No dependencies: math is rendered with native MathML, the kernel runs in a
// Web Worker so long computations never freeze the page and can be stopped.

import * as K from './kernel.js';
import { Plot, ComplexPlot } from './plot.js';
import { DOCS } from './docs.js';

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
    this.worker = new Worker(new URL('./worker.js', import.meta.url), { type: 'module' });
    this.ready = new Promise((resolve) => { this.markReady = resolve; });
    this.worker.onmessage = (ev) => {
      const { id, res, ready } = ev.data;
      if (ready) { this.markReady(); this.status(); return; }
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

const BUILTINS = new Set(JSON.parse(K.kernel_complete('')));
const CONSTANTS = new Set(['pi', 'E', 'e', 'I', 'oo', 'inf', 'true', 'false']);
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

function mathml(src, inline) {
  try {
    const m = JSON.parse(K.kernel_preview(src));
    if (!m) return `<code>${esc(src)}</code>`;
    return inline ? m.replace('display="block"', 'display="inline"') : m;
  } catch { return `<code>${esc(src)}</code>`; }
}

function inlineMd(s) {
  const parts = [];
  s = s.replace(/\$\$([^$]+)\$\$|\$([^$\n]+)\$|`([^`]+)`/g, (_, block, inl, code) => {
    parts.push(code != null ? `<code>${esc(code)}</code>` : mathml(block ?? inl, block == null));
    return `\u0000${parts.length - 1}\u0000`;
  });
  s = esc(s)
    .replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
    .replace(/(^|[^*])\*([^*]+)\*/g, '$1<em>$2</em>')
    .replace(/\[([^\]]+)\]\((https?:[^)\s]+)\)/g, '<a href="$2" target="_blank" rel="noopener">$1</a>');
  return s.replace(/\u0000(\d+)\u0000/g, (_, i) => parts[+i]);
}

function markdown(src) {
  const lines = src.split('\n');
  let html = '', list = null, para = [];
  const flush = () => {
    if (para.length) { html += `<p>${inlineMd(para.join(' '))}</p>`; para = []; }
    if (list) { html += `</${list}>`; list = null; }
  };
  for (const line of lines) {
    let m;
    if ((m = line.match(/^(#{1,4})\s+(.*)$/))) { flush(); html += `<h${m[1].length + 1}>${inlineMd(m[2])}</h${m[1].length + 1}>`; }
    else if ((m = line.match(/^\s*[-*]\s+(.*)$/)) || (m = line.match(/^\s*\d+[.)]\s+(.*)$/))) {
      const kind = /^\s*\d/.test(line) ? 'ol' : 'ul';
      if (para.length) { html += `<p>${inlineMd(para.join(' '))}</p>`; para = []; }
      if (list !== kind) { if (list) html += `</${list}>`; html += `<${kind}>`; list = kind; }
      html += `<li>${inlineMd(m[1])}</li>`;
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
  };
  ta.addEventListener('input', () => { sync(); closeCompletion(); markStale(cell); });
  ta.addEventListener('keydown', (e) => onKey(e, cell));
  ta.addEventListener('focus', () => { state.focused = cell; cell.el.classList.add('focused'); });
  ta.addEventListener('blur', () => {
    cell.el.classList.remove('focused');
    setTimeout(closeCompletion, 150);
    if (cell.type === 'text' && cell.src.trim()) { cell.editing = false; renderCell(cell); }
  });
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
    if (e.key === 'Enter' || e.key === 'Tab') { e.preventDefault(); acceptCompletion(); return; }
    if (e.key === 'Escape') { e.preventDefault(); closeCompletion(); return; }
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
    const word = ta.value.slice(0, ta.selectionStart).match(/[A-Za-z_][A-Za-z0-9_]*$/);
    if (word && cell.type === 'code') openCompletion(cell, word[0]);
    else insertText(ta, '  ');
    return;
  }
  if (e.key === ' ' && e.ctrlKey) {
    e.preventDefault();
    const word = ta.value.slice(0, ta.selectionStart).match(/[A-Za-z_][A-Za-z0-9_]*$/);
    openCompletion(cell, word ? word[0] : '');
    return;
  }
  if (e.key === 'Escape') { ta.blur(); return; }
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
// Completion popup

let completion = null;
const docFor = new Map();
for (const [, items] of DOCS) for (const [sig, desc] of items) {
  const m = sig.match(/^([A-Za-z_]\w*)\(/);
  if (m && !docFor.has(m[1])) docFor.set(m[1], { sig, desc });
}

async function openCompletion(cell, prefix) {
  const names = await kernel.call('complete', { src: prefix });
  if (!Array.isArray(names) || names.length === 0) return;
  if (names.length === 1) { insertCompletion(cell, prefix, names[0]); return; }
  closeCompletion();
  // Locate the caret through a marker in the highlight overlay.
  cell.hl.innerHTML = highlight(cell.ta.value, cell.ta.selectionStart);
  const mark = $('.caret-mark', cell.hl).getBoundingClientRect();
  cell.hl.innerHTML = highlight(cell.ta.value);
  const list = h('ul', { class: 'completion', role: 'listbox' });
  names.slice(0, 50).forEach((n, k) => {
    const d = docFor.get(n);
    list.append(h('li', { role: 'option', 'data-name': n, class: k === 0 ? 'active' : '', onmousedown: (e) => { e.preventDefault(); completion.index = k; acceptCompletion(); } },
      h('b', {}, n), d ? h('span', {}, d.desc) : null));
  });
  list.style.left = `${mark.left + window.scrollX}px`;
  list.style.top = `${mark.bottom + window.scrollY + 4}px`;
  document.body.append(list);
  completion = { cell, prefix, names: names.slice(0, 50), index: 0, el: list };
}

function moveCompletion(d) {
  const c = completion;
  c.index = (c.index + d + c.names.length) % c.names.length;
  [...c.el.children].forEach((li, k) => li.classList.toggle('active', k === c.index));
  c.el.children[c.index].scrollIntoView({ block: 'nearest' });
}

function acceptCompletion() {
  const c = completion;
  closeCompletion();
  insertCompletion(c.cell, c.prefix, c.names[c.index]);
}

function insertCompletion(cell, prefix, name) {
  const ta = cell.ta;
  const isFn = docFor.has(name) && ta.value[ta.selectionStart] !== '(';
  insertText(ta, name.slice(prefix.length) + (isFn ? '()' : ''), name.length - prefix.length + (isFn ? 1 : 0));
}

function closeCompletion() {
  if (completion) { completion.el.remove(); completion = null; }
}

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
// Toasts, help, theme

function toast(msg, action, fn) {
  const t = h('div', { class: 'toast', role: 'status' }, msg);
  if (action) t.append(h('button', { onclick: () => { fn(); t.remove(); } }, action));
  $('#toasts').append(t);
  setTimeout(() => t.classList.add('fade'), action ? 5000 : 2200);
  setTimeout(() => t.remove(), action ? 5600 : 2800);
}

function buildHelp() {
  const panel = $('#help-body');
  const filter = $('#help-filter');
  const render = () => {
    const q = filter.value.trim().toLowerCase();
    panel.replaceChildren();
    for (const [group, items] of DOCS) {
      const shown = items.filter(([s, d]) => !q || s.toLowerCase().includes(q) || d.toLowerCase().includes(q));
      if (!shown.length) continue;
      panel.append(h('h3', {}, group));
      const dl = h('dl');
      for (const [sig, desc] of shown) {
        dl.append(
          h('dt', {}, h('code', { title: 'Insert into a new cell', onclick: () => tryExample(sig) }, sig)),
          h('dd', {}, desc));
      }
      panel.append(dl);
    }
  };
  filter.addEventListener('input', render);
  render();
  panel.append(h('h3', {}, 'Keys'), h('dl', {},
    h('dt', {}, 'Shift+Enter'), h('dd', {}, 'Run the cell and go to the next one.'),
    h('dt', {}, 'Ctrl+Enter'), h('dd', {}, 'Run the cell and stay.'),
    h('dt', {}, 'Alt+Enter'), h('dd', {}, 'Run and insert a cell below.'),
    h('dt', {}, 'Tab / Ctrl+Space'), h('dd', {}, 'Complete a name.'),
    h('dt', {}, '↑ / ↓ at the edges'), h('dd', {}, 'Move between cells.'),
    h('dt', {}, 'Esc'), h('dd', {}, 'Leave the editor.')));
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
  ['text', '# Welcome\nA computer algebra system written in MoonBit, running entirely in your browser. Press **Shift+Enter** to run a cell, and open **Help** for the full list of functions.'],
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
  buildHelp();

  let doc = null;
  const m = location.hash.match(/^#nb=(.+)$/);
  if (m) { try { doc = await unpack(m[1]); } catch { toast('Could not read the shared notebook in the link'); } }
  if (!doc) { try { doc = JSON.parse(localStorage.getItem(STORE_KEY)); } catch { doc = null; } }
  if (!doc || !doc.cells || doc.cells.length === 0) doc = { cells: WELCOME.map(([type, src]) => ({ type, src })) };
  load(doc);
  // Text cells start rendered.
  for (const c of state.cells) if (c.type === 'text' && c.src.trim()) { c.editing = false; renderCell(c); }
  if (new URLSearchParams(location.search).has('run')) runAll();
}

init();
