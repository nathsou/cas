// The notebook app: a library of notebooks open in tabs, each with its own
// kernel; cells, editor, execution queue, reactive updates; docked panes
// (notebooks, outline, workspace, reference), the command palette and the
// library view. No dependencies: math is rendered with native MathML, and each
// kernel runs in a Web Worker so long computations never freeze the page and
// can be stopped.

import { loadKernel } from './load-kernel.js';
import { Plot, ComplexPlot } from './plot.js';
import { LANGUAGE } from './docs.js';
import { Library, timeAgo } from './store.js';
import { createPanes, popMenu, PRESETS } from './panes.js';
import { createPalette } from './palette.js';
import { TOPICS, parseTopic, section, usage, seeAlso } from './reference.js';
import { texToMathML, kernelFormula } from './tex.js';
import { NOTEBOOKS, parseNotebook, notebookTitle } from './notebooks.js';

// The page loads the kernel too, for documentation, previews and dependency
// analysis. ?kernel=js or ?kernel=wasm picks a build.
const KERNEL_PREF = new URLSearchParams(location.search).get('kernel');
const { K } = await loadKernel(KERNEL_PREF);

const $ = (sel, root = document) => root.querySelector(sel);
const h = (tag, attrs = {}, ...kids) => {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
    else if (k === 'class') el.className = v;
    else if (k === 'html') el.innerHTML = v;
    else if (v !== false && v != null) el.setAttribute(k, v === true ? '' : v);
  }
  for (const kid of kids.flat()) if (kid != null && kid !== false) el.append(kid);
  return el;
};
const esc = (s) => s.replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);
const icon = (inner, size = 14, fill = false) => h('span', { class: 'ico', 'aria-hidden': 'true', html: `<svg width="${size}" height="${size}" viewBox="0 0 24 24" ${fill ? 'fill="currentColor"' : 'fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"'}>${inner}</svg>` });
const ICON = {
  play: () => icon('<path d="M6 4l14 8-14 8z"/>', 11, true),
  up: () => icon('<path d="m6 15 6-6 6 6"/>'),
  down: () => icon('<path d="m6 9 6 6 6-6"/>'),
  trash: () => icon('<path d="M5 7h14M10 7V5h4v2M7 7l1 12h8l1-12"/>'),
  swap: () => icon('<path d="M7 7h11l-3-3M17 17H6l3 3"/>'),
  check: () => icon('<path d="m5 12 5 5 9-10"/>', 13),
  plus: () => icon('<path d="M12 5v14M5 12h14"/>'),
  close: () => icon('<path d="M6 6l12 12M18 6 6 18"/>', 12),
  more: () => icon('<circle cx="5" cy="12" r="1.8"/><circle cx="12" cy="12" r="1.8"/><circle cx="19" cy="12" r="1.8"/>', 15, true),
};
const IS_MAC = /Mac|iPhone|iPad/.test(navigator.platform || navigator.userAgent);
const MOD_KEY = IS_MAC ? '⌘' : 'Ctrl';
const modHeld = (e) => (IS_MAC ? e.metaKey : e.ctrlKey);
const plural = (n, w) => `${n} ${w}${n === 1 ? '' : 's'}`;

// ---------------------------------------------------------------------------
// Kernel client: one worker per open notebook.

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
    this.loaded = false;
    this.worker.onmessage = (ev) => {
      const { id, res, ready, backend } = ev.data;
      if (ready) { this.backend = backend; this.loaded = true; this.markReady(); this.status(); return; }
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
  status() { this.onStatus(!this.loaded ? 'loading' : this.busy ? 'busy' : 'idle'); }
  /** Terminates the worker (and with it any running computation). */
  restart(reason = 'Interrupted.') {
    this.worker.terminate();
    this.fail(reason, { interrupted: true });
    this.start();
  }
  dispose() {
    this.worker.terminate();
    this.fail('Notebook closed.', { interrupted: true });
  }
}

// ---------------------------------------------------------------------------
// Notebooks

const lib = new Library(() => { renderTabs(); refreshPanes(); if (libraryShown) renderLibrary(); });
const opened = new Map(); // id -> Notebook, for the notebooks open in tabs
let state = null; // the notebook shown
let libraryShown = false;
let nextCellId = 1;

class Notebook {
  constructor(id) {
    Object.assign(this, { id, cells: [], counter: 0, queue: [], running: null, kernel: null, kstate: 'loading', focused: null, selected: null, scroll: 0 });
    this.load(lib.doc(id));
  }
  get title() { return lib.meta(this.id)?.title ?? 'Untitled'; }
  load(doc) {
    this.cells = (doc.cells || []).map((c) => {
      const cell = newCell(c.type === 'text' ? 'text' : 'code', String(c.src ?? ''));
      cell.editing = cell.type === 'code' || !cell.src.trim();
      cell.nb = this;
      return cell;
    });
    if (this.cells.length === 0) this.cells.push(Object.assign(newCell(), { nb: this }));
    this.counter = 0;
  }
  serialize() { return { version: 1, title: this.title, cells: this.cells.map((c) => ({ type: c.type, src: c.src })) }; }
}

function newCell(type = 'code', src = '') {
  return { id: nextCellId++, type, src, outputs_: [], error: null, count: null, ms: null, status: 'idle', editing: type === 'code' || src === '' };
}

function kernelOf(nb) {
  if (!nb.kernel) nb.kernel = new Kernel((s) => onKernelStatus(nb, s));
  return nb.kernel;
}

function onKernelStatus(nb, s) {
  nb.kstate = s;
  if (nb === state) updatePill();
  renderTabs();
}

function updatePill() {
  const pill = $('#status');
  const s = state ? state.kstate : 'idle';
  const backend = state?.kernel?.backend ?? '';
  pill.dataset.state = s;
  pill.dataset.backend = backend;
  pill.textContent = { loading: 'Loading kernel', busy: 'Running', idle: `Ready · ${backend === 'WebAssembly' ? 'WASM' : 'JS'}`, error: 'Error' }[s];
  pill.title = backend ? `Kernel: ${backend}` : '';
  const busy = s === 'busy';
  $('#stop').disabled = !busy;
  $('#stop').hidden = !busy;
  $('#run-all').hidden = busy;
}

/** Opens a notebook of the library in a tab (if needed) and shows it. */
function openNotebook(id, { show = true } = {}) {
  if (!lib.meta(id)) return null;
  if (!opened.has(id)) opened.set(id, new Notebook(id));
  if (show) activate(id);
  else persistTabs();
  return opened.get(id);
}

function persistTabs() { lib.setOpen([...opened.keys()], state?.id ?? null); }

function activate(id) {
  const nb = opened.get(id);
  if (!nb) return;
  if (state && state !== nb) { state.scroll = scrollY; flushSave(state); }
  closeCompletion(); hideSignature(); hideHover();
  state = nb;
  kernelOf(nb);
  hideLibrary(false);
  layout();
  scrollTo(0, nb.scroll);
  updateTitle();
  updatePill();
  renderTabs();
  persistTabs();
  refreshPanes();
  // Plots drawn while the notebook was hidden may be in the other theme.
  requestAnimationFrame(redrawPlots);
}

function newNotebook(title = lib.freshTitle(), doc = { cells: [{ type: 'code', src: '' }] }, extra) {
  const id = lib.create(title, doc, extra);
  openNotebook(id);
  if (doc.cells.length === 1 && !doc.cells[0].src) focusCell(state.cells[0]);
  return id;
}

function closeTab(id) {
  const nb = opened.get(id);
  if (!nb) return;
  if (nb === state) flushSave(nb);
  nb.kernel?.dispose();
  const order = [...opened.keys()];
  const i = order.indexOf(id);
  opened.delete(id);
  if (nb === state) {
    state = null;
    const next = order[i + 1] ?? order[i - 1];
    if (next) activate(next);
    else { showLibrary(); updatePill(); }
  }
  persistTabs();
  renderTabs();
  refreshPanes();
}

function duplicateNotebook(id) {
  const src = opened.get(id)?.serialize() ?? lib.doc(id);
  newNotebook(lib.freshTitle(`${lib.meta(id).title} copy`), src);
  toast('Notebook duplicated');
}

function deleteNotebook(id) {
  const title = lib.meta(id)?.title;
  if (opened.has(id)) closeTab(id);
  const removed = lib.remove(id);
  refreshPanes();
  if (libraryShown) renderLibrary();
  toast(`Deleted “${title}”`, 'Undo', () => { lib.restore(removed); refreshPanes(); if (libraryShown) renderLibrary(); });
}

function renameNotebook(id, title) {
  lib.rename(id, title.trim() || 'Untitled');
  if (state?.id === id) updateTitle();
  renderTabs();
  refreshPanes();
}

// ---------------------------------------------------------------------------
// Tabs, title and save state

function renderTabs() {
  const list = $('#tab-list');
  list.replaceChildren(...[...opened.values()].map((nb) => {
    const active = nb === state && !libraryShown;
    const tab = h('button', {
      role: 'tab', class: 'tab-btn', 'aria-selected': String(active), title: nb.title,
      onclick: () => activate(nb.id),
      ondblclick: () => { activate(nb.id); const t = $('#nb-title'); t.focus(); t.select(); },
      onauxclick: (e) => { if (e.button === 1) closeTab(nb.id); },
    }, h('span', { class: 'tab-name' }, nb.title), nb.kstate === 'busy' ? h('span', { class: 'tab-busy', title: 'Running' }) : null);
    const close = h('button', { class: 'tab-close icon', 'aria-label': `Close ${nb.title}`, title: 'Close', onclick: () => closeTab(nb.id) }, ICON.close());
    return h('div', { class: `tab${active ? ' active' : ''}` }, tab, close);
  }));
}

function updateTitle() {
  const t = $('#nb-title');
  t.readOnly = !state || libraryShown;
  t.value = libraryShown ? 'All notebooks' : state ? state.title : '';
  t.size = Math.max(8, Math.min(40, t.value.length + 1));
}

let saveTimer = null;
const saveChip = (text, cls = '') => { const c = $('#save-state'); c.textContent = text; c.className = `chip ${cls}`; };
function save(nb = state) {
  if (!nb) return;
  clearTimeout(saveTimer);
  saveChip('Saving…');
  saveTimer = setTimeout(() => flushSave(nb), 300);
}
function flushSave(nb) {
  clearTimeout(saveTimer);
  const ok = lib.save(nb.id, nb.serialize());
  if (nb === state) saveChip(ok ? 'Saved locally' : 'Not saved: browser storage is full', ok ? '' : 'warn');
  scheduleSidePanes();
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
const KEYWORDS = new Set(['for', 'in', 'else', 'break', 'continue', 'return', 'yield', 'and', 'or', 'not', 'derive', 'goal', 'assume', 'by']);
const TOKEN = /(#[^\n]*)|("(?:[^"\\\n]|\\.)*"?)|(\d+(?:\.(?![A-Za-z_Ͱ-Ͽ.])\d*)?(?:[eE][+-]?\d+)?|\.\d+)|([A-Za-z_Ͱ-Ͽ][A-Za-z0-9_Ͱ-Ͽ]*)|(:=|->|\|>|==|!=|<=|>=|\*\*|\.\.|[-+*/^=<>!'(),;[\]{}.])/g;

/** Highlighted HTML of `src`, with a caret marker and an error mark if given.
 *  `marks` are ranges { from, to, cls } whose text gets the class too. */
function highlight(src, caret = -1, err = -1, marks = []) {
  let out = '', last = 0;
  // Splits text at the edges of the marked ranges.
  const emit = (text, cls) => {
    let start = last;
    const end = last + text.length;
    const cuts = marks.flatMap((m) => [m.from, m.to]).filter((x) => x > start && x < end).sort((a, b) => a - b);
    for (const c of [...cuts, end]) {
      if (c <= start) continue;
      const extra = marks.filter((m) => m.from <= start && start < m.to).map((m) => m.cls).join(' ');
      piece(text.slice(start - (end - text.length), c - (end - text.length)), extra ? `${cls} ${extra}`.trim() : cls);
      start = c;
    }
  };
  const piece = (text, cls) => {
    if (err >= last && err < last + text.length) cls = `${cls} tk-error`.trim();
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
      // A name after a dot is a method call: xs.sort, xs.map(f).
      if (src[m.index - 1] === '.') cls = BUILTINS.has(m[4]) ? 'tk-builtin' : 'tk-fn';
      // Keywords: for, in, else, break…, and if/while not called as functions.
      else if (KEYWORDS.has(m[4]) || ((m[4] === 'if' || m[4] === 'while') && !src.slice(m.index + m[0].length).startsWith('('))) cls = 'tk-keyword';
      else cls = CONSTANTS.has(m[4]) ? 'tk-const' : BUILTINS.has(m[4]) && after ? 'tk-builtin' : after ? 'tk-fn' : 'tk-ident';
    } else if (m[5]) cls = 'tk-op';
    emit(m[0], cls);
  }
  if (last < src.length) emit(src.slice(last), '');
  if (err >= src.length) out += '<span class="tk-error tk-error-end"> </span>';
  if (caret >= src.length) out += '<span class="caret-mark"></span>';
  return out + '\n';
}
const paint = (cell, caret = -1) => { cell.hl.innerHTML = highlight(cell.ta.value, caret, cell.errPos ?? -1, cell.marks ?? []); };

/** Marks the lines of wrong or unchecked derivation steps in the editor. */
function setMarks(cell, outputs = cell.live?.outputs ?? cell.outputs_) {
  const starts = [0];
  for (let i = 0; i < cell.src.length; i++) if (cell.src[i] === '\n') starts.push(i + 1);
  cell.marks = [];
  for (const o of outputs ?? []) {
    if (o.kind !== 'derive') continue;
    for (const s of o.steps) {
      if (s.verdict !== 'wrong' && s.verdict !== 'unknown') continue;
      const a = starts[s.line - 1];
      if (a == null) continue;
      const b = s.line < starts.length ? starts[s.line] - 1 : cell.src.length;
      const text = cell.src.slice(a, b);
      const from = a + (text.length - text.trimStart().length);
      if (from < b) cell.marks.push({ from, to: b, cls: s.verdict === 'wrong' ? 'tk-wrong' : 'tk-unchecked' });
    }
  }
  if (cell.hl) paint(cell);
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

function adder(after) {
  const add = (type, src, label, title, select) => h('button', { title, onclick: () => {
    const c = insertCell(after, type, src);
    if (select) c.ta.setSelectionRange(...select);
  } }, label);
  return h('div', { class: 'adder' },
    h('span', { class: 'adder-line' }),
    add('code', '', '+ Math', 'Add a math cell'),
    add('text', '', '+ Text', 'Add a text cell'),
    add('code', 'plot(sin(x), x, -2pi, 2pi)', '+ Plot', 'Add a plot cell', [5, 11]),
    h('span', { class: 'adder-line' }));
}

function layout() {
  const root = $('#notebook');
  if (!state) { root.replaceChildren(); return; }
  root.replaceChildren(adder(-1));
  state.cells.forEach((c, i) => {
    c.nb = state;
    if (!c.el) buildCell(c);
    root.append(c.el, adder(i));
  });
  save();
  scheduleSidePanes();
}

function buildCell(cell) {
  const code = cell.type === 'code';
  const ta = h('textarea', { spellcheck: code ? 'false' : 'true', autocapitalize: 'off', autocomplete: 'off', rows: 1, 'aria-label': code ? 'Math cell input' : 'Text cell input' });
  ta.value = cell.src;
  const hl = h('pre', { class: 'hl', 'aria-hidden': 'true' });
  const editor = h('div', { class: 'editor' }, hl, ta);
  const preview = h('div', { class: 'preview', 'aria-hidden': 'true' });
  const outputs = h('div', { class: 'outputs', 'aria-live': 'polite' });
  const rendered = h('div', { class: 'rendered', ondblclick: () => editText(cell) });
  const count = h('span', { class: 'count' });
  const foot = h('div', { class: 'cell-foot' });
  const tool = (label, ico, fn) => h('button', { class: 'icon', title: label, 'aria-label': label, onclick: fn }, ico);
  const tools = h('div', { class: 'tools' },
    code ? tool('Run (Shift+Enter)', ICON.play(), () => runFrom(cell)) : null,
    tool('Move up', ICON.up(), () => moveCell(cell, -1)),
    tool('Move down', ICON.down(), () => moveCell(cell, 1)),
    tool(code ? 'Make it a text cell' : 'Make it a math cell', ICON.swap(), () => toggleType(cell)),
    tool('Delete cell', ICON.trash(), () => deleteCell(cell)));
  cell.el = h('section', { class: `cell ${cell.type}`, tabindex: '-1' },
    tools,
    h('div', { class: 'cell-in' }, count, editor),
    preview, rendered, outputs, foot);
  Object.assign(cell, { ta, hl, preview, outputs, rendered, countEl: count, foot });

  const sync = () => {
    cell.src = ta.value;
    cell.errPos = null;
    cell.marks = [];
    scheduleCheck(cell);
    paint(cell);
    schedulePreview(cell);
    save(cell.nb);
    scheduleSidePanes();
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
  ta.addEventListener('focus', () => {
    cell.nb.focused = cell;
    select(null);
    cell.el.classList.add('focused');
    showMathKeys(cell);
  });
  ta.addEventListener('blur', () => {
    cell.el.classList.remove('focused');
    cell.caret = [ta.selectionStart, ta.selectionEnd];
    // Late enough for a click on a suggestion to land; only this cell's list.
    setTimeout(() => { if (completion?.cell === cell && document.activeElement !== ta) closeCompletion(); }, 150);
    hideSignature();
    hideMathKeys();
    if (cell.type === 'text' && cell.src.trim()) { cell.editing = false; renderCell(cell); scheduleSidePanes(); }
  });
  attachEditorNavigation(cell);
  paint(cell);
  renderCell(cell);
}

function renderCell(cell) {
  const el = cell.el;
  el.classList.toggle('editing', cell.type === 'code' || cell.editing);
  el.classList.toggle('error', !!cell.error);
  el.classList.toggle('stale', !!cell.stale);
  el.dataset.status = cell.status;
  if (cell.type === 'text') {
    if (!cell.editing) cell.rendered.innerHTML = markdown(cell.src);
    return;
  }
  cell.countEl.textContent = cell.status === 'running' ? '*' : cell.status === 'queued' ? '·' : cell.count != null ? String(cell.count) : '';
  cell.countEl.title = cell.count != null ? `Run #${cell.count}` : '';
  renderOutputs(cell);
  renderFoot(cell);
}

const fmtMs = (ms) => (ms < 1 ? '<1 ms' : ms < 1000 ? `${Math.round(ms)} ms` : `${(ms / 1000).toFixed(ms < 10000 ? 1 : 0)} s`);

function renderFoot(cell) {
  const foot = cell.foot;
  foot.replaceChildren();
  foot.className = 'cell-foot';
  const small = (label, fn, cls = '') => h('button', { class: `mini ${cls}`, onclick: fn }, label);
  if (cell.status === 'queued') {
    foot.append(h('span', { class: 'muted' }, 'Waiting for the cells before it'));
  } else if (cell.status === 'running') {
    foot.classList.add('running');
    cell.timerEl = h('span', {}, 'Computing');
    foot.append(h('span', { class: 'dot busy' }), cell.timerEl, small('Stop', () => stop(cell.nb), 'danger push'));
    tick();
  } else if (showsLive(cell) && cell.count == null) {
    foot.append(...checkSummary(cell.live.outputs, cell.live.goals), h('span', { class: 'muted' }, 'checked as you type'));
  } else if (cell.stale) {
    foot.classList.add('stale');
    if (showsLive(cell)) foot.append(...checkSummary(cell.live.outputs, cell.live.goals), h('span', { class: 'muted' }, 'checked as you type'));
    else foot.append(h('span', {}, cell.stale === true ? 'Edited since it last ran' : `Out of date: ${cell.stale}`));
    foot.append(
      small(`Run ${IS_MAC ? '⇧↵' : 'Shift+Enter'}`, () => runFrom(cell), 'push'));
  } else if (cell.count != null) {
    const e = cell.error;
    if (e?.interrupted) {
      foot.append(h('span', {}, cell.ms != null ? `Stopped after ${fmtMs(cell.ms)}` : 'Stopped'));
      if (cell.restored) foot.append(h('span', { class: 'ok' }, ICON.check(), cell.restored));
    } else if (e) {
      foot.append(h('span', { class: 'bad' }, e.syntax ? 'Syntax error' : 'Error'), cell.ms != null ? h('span', { class: 'muted' }, fmtMs(cell.ms)) : null);
    } else {
      foot.append(h('span', { class: 'ok' }, ICON.check(), fmtMs(cell.ms ?? 0)), ...checkSummary(cell.outputs_, cell.goals_));
      if (cell.reason) foot.append(h('span', { class: 'reason' }, 'Re-ran because ', h('code', {}, cell.reason), ' changed'));
      if (!cell.outputs_.length && /;\s*(#[^\n]*)?$/.test(cell.src.trim())) foot.append(h('span', { class: 'muted' }, 'Output hidden by the trailing ;'));
    }
  }
  foot.hidden = !foot.childNodes.length;
}

/** Whether the cell shows the result of checking it as it was typed. */
const showsLive = (cell) => !!cell.live && (cell.stale || cell.count == null) && cell.status !== 'running' && cell.status !== 'queued';

/** "3 steps proved · 1 wrong · 1 of 2 goals reached", for a cell with derivations. */
function checkSummary(outputs = [], goals = []) {
  const n = { proved: 0, plausible: 0, wrong: 0, unknown: 0 };
  for (const o of outputs) if (o.kind === 'derive') for (const s of o.steps) n[s.verdict] = (n[s.verdict] ?? 0) + 1;
  const total = n.proved + n.plausible + n.wrong + n.unknown;
  const out = [];
  if (total) {
    const parts = [];
    if (n.proved) parts.push(`${plural(n.proved, 'step')} proved`);
    if (n.plausible) parts.push(`${n.plausible} plausible`);
    if (n.unknown) parts.push(`${n.unknown} unchecked`);
    out.push(h('span', { class: n.wrong ? 'bad' : n.unknown || n.plausible ? 'muted' : 'proof-ok' }, [...parts, n.wrong ? `${n.wrong} wrong` : null].filter(Boolean).join(' · ')));
  }
  if (goals.length) {
    const done = goals.filter((g) => g.status === 'reached').length;
    out.push(h('span', { class: done === goals.length ? 'proof-ok' : 'muted' }, goals.length === 1 ? `goal ${done ? 'reached' : goals[0].status === 'plausible' ? 'reached numerically' : 'open'}` : `${done} of ${goals.length} goals reached`));
  }
  return out;
}

// One timer updates the "Computing · 2.4 s" line of the running cells.
let ticker = null;
function tick() {
  if (ticker) return;
  ticker = setInterval(() => {
    let any = false;
    for (const nb of opened.values()) {
      const c = nb.running;
      if (c?.timerEl) { any = true; c.timerEl.textContent = `Computing · ${fmtMs(performance.now() - c.t0)}`; }
    }
    if (!any) { clearInterval(ticker); ticker = null; }
  }, 100);
}

function renderOutputs(cell) {
  const box = cell.outputs;
  for (const p of cell.plots ?? []) { p.ro?.disconnect(); plots.delete(p); }
  cell.plots = [];
  box.replaceChildren();
  const live = showsLive(cell);
  const outs = live ? cell.live.outputs : cell.outputs_;
  const saved = cell.goals_;
  if (live) cell.goals_ = cell.live.goals ?? [];
  for (const o of outs || []) box.append(renderOutput(o, cell));
  if (live) { cell.goals_ = saved; return; }
  if (cell.error && !cell.error.interrupted) {
    const e = cell.error;
    const where = e.line != null ? (e.col != null ? `line ${e.line}, column ${e.col}: ` : `line ${e.line}: `) : '';
    const msg = h('div', { class: 'out-error' }, h('strong', {}, e.syntax ? 'Syntax error' : 'Error'), ' ', where + e.message);
    if (e.syntax && e.line != null) {
      const line = cell.src.split('\n')[e.line - 1] ?? '';
      msg.append(h('pre', {}, line + '\n' + ' '.repeat(Math.max(0, (e.col ?? 1) - 1)) + '^'));
    }
    box.append(msg);
  } else if (cell.error?.interrupted) {
    box.append(h('div', { class: 'out-error stopped' }, h('strong', {}, 'Stopped'), ' ', cell.error.message));
  }
}

const plots = new Set();
function redrawPlots() {
  for (const p of plots) if (p.root.isConnected) p.draw();
}

function plotOutput(o, cell, Kind, data, resample) {
  const div = h('div', { class: 'out out-plot' });
  queueMicrotask(() => {
    const p = new Kind(div, data, resample);
    plots.add(p);
    cell.plots.push(p);
    const save = () => p.canvas.toBlob((b) => {
      const a = h('a', { href: URL.createObjectURL(b), download: 'plot.png' });
      a.click();
      setTimeout(() => URL.revokeObjectURL(a.href), 1000);
    });
    p.root.append(h('div', { class: 'plot-actions' },
      h('button', { class: 'mini', onclick: () => p.canvas.dispatchEvent(new MouseEvent('dblclick')) }, 'Reset view'),
      h('button', { class: 'mini', onclick: save }, 'PNG')));
  });
  return div;
}

function renderOutput(o, cell) {
  if (o.kind === 'plot') {
    return plotOutput(o, cell, Plot, o.plot, (x0, x1) =>
      kernelOf(cell.nb).call('plot', { fns: o.plot.series.map((s) => s.label), v: o.plot.var, x0, x1 }));
  }
  if (o.kind === 'cplot') {
    return plotOutput(o, cell, ComplexPlot, o.cplot, (v, w, hh) =>
      kernelOf(cell.nb).call('cplot', { fn: o.cplot.fn, v: o.cplot.var, ...v, w, h: hh }));
  }
  if (o.kind === 'string') return h('pre', { class: 'out out-string' }, o.text);
  if (o.kind === 'derive') return deriveOutput(o, cell);
  if (o.kind === 'goal') return goalOutput(o, cell);
  if (o.kind === 'assume') {
    const facts = [];
    o.facts.forEach((f, i) => facts.push(i ? ', ' : '', h('span', { class: 'inline-math', html: f.mathml })));
    return h('div', { class: 'out out-assume' }, h('span', { class: 'd-label' }, 'Assuming'), ...facts);
  }
  const math = h('div', { class: 'math', html: o.mathml });
  const text = h('pre', { class: 'as-text' }, o.text);
  const act = (label, title, fn) => h('button', { class: 'mini', title, onclick: (ev) => { ev.stopPropagation(); fn(); } }, label);
  const copy = (what, val) => act(what === 'text' ? 'Copy text' : 'Copy LaTeX', `Copy as ${what}`,
    () => navigator.clipboard?.writeText(val).then(() => toast(`Copied as ${what}`)));
  const out = h('div', { class: `out out-${o.kind}`, title: 'Click to toggle plain text', onclick: () => out.classList.toggle('show-text') },
    math, text, h('div', { class: 'out-actions' },
      copy('text', o.text), copy('LaTeX', o.latex),
      o.kind === 'value' ? act('N(…)', 'Numeric value in a new cell', () => runBelow(cell, `N(${o.text})`)) : null));
  return out;
}

// Checked derivations: derive, goal and assume outputs.
const REL_SIGN = { '=': '=', '<': '<', '<=': '≤', '>': '>', '>=': '≥', '<=>': '⇔' };
const REL_TEX = { '=': '=', '<': '<', '<=': '\\le', '>': '>', '>=': '\\ge', '<=>': '\\iff' };
const VERDICT = {
  proved: ['✓', 'Proved'],
  plausible: ['≈', 'Plausible: checked numerically, not proved'],
  wrong: ['✗', 'Wrong'],
  unknown: ['?', 'Could not be checked'],
};
const inlineMath = (m) => h('span', { class: 'inline-math', html: m.mathml });

/** Puts `text` on a new line before line `line` (1-based) of the cell, or
 *  after it with `after`, then reruns the cell. */
function insertLine(cell, line, text, after = false) {
  const lines = cell.src.split('\n');
  const at = Math.max(0, Math.min(lines.length, after ? line : line - 1));
  lines.splice(at, 0, text);
  cell.ta.value = lines.join('\n');
  cell.ta.dispatchEvent(new Event('input'));
  runFrom(cell);
}

function deriveOutput(o, cell) {
  const rows = h('div', { class: 'd-rows' });
  const row = (mark, rel, math, meta, cls = '') => rows.append(h('div', { class: `d-row ${cls}` }, mark, h('span', { class: 'd-rel' }, rel), math, meta));
  row(h('span', { class: 'd-mark' }), '', h('div', { class: 'd-math', html: o.start.mathml }), h('span', { class: 'd-meta' }));
  for (const s of o.steps) {
    const [sym, label] = VERDICT[s.verdict] ?? VERDICT.unknown;
    const meta = h('span', { class: 'd-meta' });
    if (s.hint) meta.append(h('span', { class: 'd-by' }, `by ${s.hint}`));
    // The certificate or rule, without what the hint or the facts already say.
    const how = s.how.replace(/^by [^·]*·\s*/, s.hint ? '' : '$&').replace(/^using assumptions$/, s.used.length ? '' : '$&');
    if (how && s.verdict !== 'wrong' && how !== s.hint && how !== `by ${s.hint}`) meta.append(h('span', {}, how));
    if (s.used.length) meta.append(h('span', {}, 'using ', ...s.used.flatMap((u, i) => [i ? ', ' : '', inlineMath(u)])));
    row(h('span', { class: `d-mark v-${s.verdict}`, title: `${label}${s.note ? ` · ${s.note}` : ''}` }, sym),
      REL_SIGN[s.rel] ?? s.rel, h('div', { class: 'd-math', title: s.value && s.value.text !== s.expr.text ? `Value: ${s.value.text}` : '', html: s.expr.mathml }), meta, `v-${s.verdict}`);
    const detail = [];
    if (s.verdict === 'wrong' && s.at.length) {
      detail.push(h('span', {}, 'At ', ...s.at.flatMap((a, i) => [i ? ', ' : '', `${a.name} = `, inlineMath(a.value)])));
      if (s.left && s.right) detail.push(h('span', {}, 'left ', inlineMath(s.left), ', right ', inlineMath(s.right)));
    }
    if (s.reason) detail.push(h('span', {}, s.reason));
    if (s.verdict === 'plausible' && s.points) detail.push(h('span', {}, `Agrees at ${plural(s.points, 'point')}, not proved`));
    for (const c of s.conditions) detail.push(h('span', { class: 'd-cond', title: 'The step holds only where this condition does' }, 'if ', inlineMath(c)));
    for (const f of s.suggest) {
      detail.push(h('button', { class: 'mini', title: `Insert “assume ${f.source}” before the derivation and run again`, onclick: (ev) => { ev.stopPropagation(); insertLine(cell, o.line, `assume ${f.source}`); } },
        'Holds if ', inlineMath(f), ' · assume it'));
    }
    if (detail.length) rows.append(h('div', { class: `d-detail v-${s.verdict}` }, ...detail));
  }
  const tex = `\\begin{aligned}\n  & ${o.start.latex}` + o.steps.map((s) =>
    ` \\\\\n  ${REL_TEX[s.rel] ?? s.rel}\; & ${s.expr.latex}${s.hint ? ` && \\text{by ${s.hint.replace(/[\\{}]/g, '')}}` : ''}`).join('') + '\n\\end{aligned}';
  const copy = (what, val) => h('button', { class: 'mini', title: `Copy as ${what}`, onclick: (ev) => { ev.stopPropagation(); navigator.clipboard?.writeText(val).then(() => toast(`Copied as ${what}`)); } }, what === 'text' ? 'Copy text' : 'Copy LaTeX');
  const head = o.name ? h('div', { class: 'd-head' }, h('code', {}, o.name), o.stored ? ` holds: cite it with by ${o.name}` : ' not stored: a step is not proved') : null;
  return h('div', { class: 'out out-derive' }, head, rows, h('div', { class: 'out-actions' }, copy('text', o.text), copy('LaTeX', tex)));
}

function goalOutput(o, cell) {
  const g = (cell.goals_ ?? []).find((x) => x.line === o.line);
  const status = g?.status ?? o.status;
  const box = h('div', { class: `out out-goal g-${status}` },
    h('span', { class: 'd-label' }, 'Goal'),
    g ? h('div', { class: 'd-math', html: g.target.mathml }) : h('code', {}, o.text),
    h('span', { class: `g-status` }, { reached: 'reached', plausible: 'reached numerically', open: 'open' }[status] ?? status));
  if (g?.note) box.append(h('span', { class: 'd-meta' }, g.note));
  if (g && status === 'open' && g.gap) {
    box.append(h('span', { class: 'd-meta' }, 'gap ', inlineMath(g.gap)));
    // The derivation that works toward this goal: close it after its last step.
    const d = (cell.outputs_ ?? []).find((x) => x.kind === 'derive' && x.goal === o.goal);
    if (d && g.close_text != null) {
      const last = d.steps.length ? d.steps[d.steps.length - 1].line : d.line;
      const rel = d.backward ? null : '=';
      if (rel) box.append(h('button', { class: 'mini', title: `Add “= ${g.close_text}” as the last step`, onclick: () => insertLine(cell, last, `  = ${g.close_text}`, true) }, 'Close with = ', inlineMath(g.close)));
    }
  }
  return box;
}

/** Inserts a math cell after `cell` with `src` and runs it. */
function runBelow(cell, src) {
  const c = insertCell(indexOf(cell), 'code', src, false);
  runFrom(c);
  focusCell(c, true);
}

// Derivations are checked while they are typed, when the kernel is free:
// only the derive, goal and assume statements run, and nothing is assigned.
const checkTimers = new Map();
function scheduleCheck(cell) {
  if (cell.type !== 'code') return;
  clearTimeout(checkTimers.get(cell.id));
  if (!/\bderive\b/.test(cell.src)) {
    if (cell.live) { cell.live = null; if (cell.el) renderCell(cell); }
    return;
  }
  checkTimers.set(cell.id, setTimeout(async () => {
    const nb = cell.nb;
    const k = kernelOf(nb);
    if (k.busy || !k.loaded || nb.running || nb.queue.length) return;
    const src = cell.src;
    const res = await k.call('check', { src });
    if (cell.src !== src || cell.status === 'running' || cell.status === 'queued') return;
    cell.live = res.error ? null : res;
    setMarks(cell);
    if (cell.el) renderCell(cell);
    if (nb === state) scheduleSidePanes();
  }, 300));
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
// Cell operations (on the notebook shown)

function indexOf(cell) { return cell.nb.cells.indexOf(cell); }

function insertCell(afterIndex, type = 'code', src = '', focus = true) {
  const c = newCell(type, src);
  c.nb = state;
  state.cells.splice(afterIndex + 1, 0, c);
  layout();
  if (focus) focusCell(c);
  return c;
}

function deleteCell(cell) {
  const nb = cell.nb;
  const i = indexOf(cell);
  nb.cells.splice(i, 1);
  if (nb.cells.length === 0) nb.cells.push(Object.assign(newCell(), { nb }));
  layout();
  focusCell(nb.cells[Math.min(i, nb.cells.length - 1)]);
  toast('Cell deleted', 'Undo', () => { nb.cells.splice(i, 0, cell); if (nb === state) { layout(); focusCell(cell); } else save(nb); });
}

function moveCell(cell, d) {
  const cells = cell.nb.cells;
  const i = indexOf(cell), j = i + d;
  if (j < 0 || j >= cells.length) return;
  [cells[i], cells[j]] = [cells[j], cells[i]];
  layout();
  cell.ta.focus();
  cell.el.scrollIntoView({ block: 'nearest' });
}

function toggleType(cell) {
  const i = indexOf(cell);
  const c = newCell(cell.type === 'code' ? 'text' : 'code', cell.src);
  c.editing = true;
  c.nb = cell.nb;
  cell.nb.cells[i] = c;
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

function flash(cell) {
  cell.el.classList.remove('flash');
  void cell.el.offsetWidth; // restart the animation
  cell.el.classList.add('flash');
}

function markStale(cell) {
  if (cell.type === 'code' && cell.count != null && !cell.stale && cell.status !== 'running') { cell.stale = true; renderCell(cell); }
}

// Cell mode: after Escape the cell stays selected, and single keys act on it.
function select(cell) {
  if (state?.selected) state.selected.el?.classList.remove('selected');
  if (!state) return;
  state.selected = cell;
  if (cell) {
    cell.el.classList.add('selected');
    cell.el.focus({ preventScroll: true });
    cell.el.scrollIntoView({ block: 'nearest' });
  }
}

function onCellModeKey(e) {
  const cell = state?.selected;
  if (!cell || document.activeElement !== cell.el || e.ctrlKey || e.metaKey || e.altKey) return false;
  const i = indexOf(cell);
  const cells = state.cells;
  const key = e.key;
  if (key === 'Enter' && e.shiftKey) { runFrom(cell); select(cells[i + 1] ?? cell); }
  else if (key === 'Enter') focusCell(cell, true);
  else if (key === 'j' || key === 'ArrowDown') select(cells[Math.min(i + 1, cells.length - 1)]);
  else if (key === 'k' || key === 'ArrowUp') select(cells[Math.max(i - 1, 0)]);
  else if (key === 'a' || key === 'b') { const c = insertCell(key === 'a' ? i - 1 : i, 'code', '', false); select(c); }
  else if ((key === 'm' && cell.type === 'text') || (key === 't' && cell.type === 'code')) {
    toggleType(cell);
    select(cells[i]);
  } else if (key === 'Escape') select(null);
  else return false;
  e.preventDefault();
  return true;
}

// ---------------------------------------------------------------------------
// Execution

/** Runs cells one after the other through the notebook's worker. */
function enqueue(nb, cells) {
  for (const c of cells) {
    if (c.type !== 'code' || nb.queue.includes(c) || nb.running === c) continue;
    c.status = 'queued';
    if (c.el) renderCell(c);
    nb.queue.push(c);
  }
  pump(nb);
}

async function pump(nb) {
  if (nb.running) return;
  const cell = nb.queue.shift();
  if (!cell) return;
  nb.running = cell;
  cell.status = 'running';
  cell.stale = false;
  cell.t0 = performance.now();
  if (cell.el) renderCell(cell);
  const res = await kernelOf(nb).call('eval', { src: cell.src });
  nb.running = null;
  cell.timerEl = null;
  cell.count = ++nb.counter;
  cell.ms = res.ms ?? performance.now() - cell.t0;
  cell.outputs_ = res.outputs || [];
  cell.goals_ = res.goals || [];
  cell.live = null;
  setMarks(cell);
  cell.error = res.error ? { ...res.error, interrupted: !!res.interrupted } : null;
  if (!res.interrupted) cell.restored = null;
  cell.errPos = null;
  if (cell.error?.syntax && cell.error.line != null) {
    const lines = cell.src.split('\n');
    cell.errPos = lines.slice(0, cell.error.line - 1).reduce((n, l) => n + l.length + 1, 0) + Math.max(0, (cell.error.col ?? 1) - 1);
    if (cell.ta) paint(cell);
  }
  cell.status = res.ok ? 'done' : 'error';
  if (cell.el) renderCell(cell);
  if (res.interrupted) {
    for (const c of nb.queue) { c.status = 'idle'; c.reason = null; if (c.el) renderCell(c); }
    nb.queue = [];
    return;
  }
  if (nb === state) scheduleSidePanes();
  pump(nb);
}

/** Runs a cell, then every later cell that (transitively) reads what it
 *  defines. With reactive updates off, those cells are marked out of date. */
function runFrom(cell) {
  if (cell.type === 'text') { cell.editing = false; renderCell(cell); scheduleSidePanes(); return; }
  const nb = cell.nb;
  cell.reason = null;
  const batch = [cell];
  const reactive = $('#auto-deps').checked;
  const changed = new Set(analyze(cell.src).defs);
  for (const c of nb.cells.slice(indexOf(cell) + 1)) {
    if (c.type !== 'code' || c.count == null || changed.size === 0) continue;
    const a = analyze(c.src);
    const hit = a.uses.filter((u) => changed.has(u));
    if (!hit.length) continue;
    if (reactive) { c.reason = hit.join(', '); batch.push(c); }
    else { c.stale = `${hit.join(', ')} changed`; if (c.el) renderCell(c); }
    a.defs.forEach((d) => changed.add(d));
  }
  enqueue(nb, batch);
}

function analyze(src) {
  try { return JSON.parse(K.kernel_analyze(src)); } catch { return { defs: [], uses: [] }; }
}

async function runAll(nb = state) {
  if (!nb) return;
  await kernelOf(nb).call('reset');
  nb.counter = 0;
  for (const c of nb.cells) c.reason = null;
  enqueue(nb, nb.cells.filter((c) => c.type === 'code' && c.src.trim()));
}

/** Stops the computation by restarting the worker, then restores the state
 *  of the cells that had already run. */
async function stop(nb = state) {
  if (!nb?.kernel?.busy) return;
  const cell = nb.running;
  const before = cell ? nb.cells.slice(0, indexOf(cell)).filter((c) => c.type === 'code' && c.count != null && !c.error) : [];
  if (cell && before.length) {
    // Shown under the stopped cell once pump() renders it.
    const names = [...new Set(before.flatMap((c) => analyze(c.src).defs))];
    const shown = names.length > 4 ? `${names.slice(0, 4).join(', ')}…` : names.join(', ');
    cell.restored = `Kernel restarted · ${plural(before.length, 'cell')} replayed${names.length ? ` · ${shown} restored` : ''}`;
  }
  nb.kernel.restart('Interrupted.');
  if (before.length) {
    // Posted together so the worker replays them before anything run later.
    await Promise.all(before.map((c) => nb.kernel.call('eval', { src: c.src })));
  } else toast('Kernel restarted');
}

async function restart(nb = state) {
  if (!nb) return;
  if (nb.kernel?.busy) nb.kernel.restart('Kernel restarted.');
  else await kernelOf(nb).call('reset');
  nb.counter = 0;
  for (const c of nb.cells) if (c.type === 'code' && c.count != null) { c.count = null; c.status = 'idle'; c.stale = 'the kernel was restarted'; if (c.el) renderCell(c); }
  toast('Kernel restarted: all variables cleared');
  scheduleSidePanes();
}

function clearOutputs(nb = state) {
  if (!nb) return;
  for (const c of nb.cells) {
    Object.assign(c, { outputs_: [], error: null, count: null, status: 'idle', stale: false, reason: null, errPos: null, live: null, marks: [], goals_: [] });
    if (c.el) { if (c.type === 'code') paint(c); renderCell(c); }
  }
}

// ---------------------------------------------------------------------------
// Keyboard in the editor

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
  const cells = cell.nb.cells;
  const i = indexOf(cell);
  if (e.key === 'Enter' && (e.shiftKey || e.ctrlKey || e.metaKey || e.altKey)) {
    e.preventDefault();
    runFrom(cell);
    if (e.ctrlKey || e.metaKey) return;
    if (e.altKey || i === cells.length - 1) insertCell(i, 'code');
    else focusCell(cells[i + 1]);
    return;
  }
  if (cell.type === 'code' && editIndentation(e, ta)) return;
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
    e.preventDefault();
    ta.blur();
    select(cell);
    return;
  }
  if (e.key === 'ArrowUp' && lineInfo(ta).first && ta.selectionStart === ta.selectionEnd && i > 0) {
    e.preventDefault(); focusCell(cells[i - 1], true); return;
  }
  if (e.key === 'ArrowDown' && lineInfo(ta).last && ta.selectionStart === ta.selectionEnd && i < cells.length - 1) {
    e.preventDefault(); focusCell(cells[i + 1]); return;
  }
  // Auto-close brackets when the next character is not a word character.
  const pairs = { '(': ')', '[': ']' };
  if (pairs[e.key] && cell.type === 'code' && !/\w/.test(ta.value[ta.selectionEnd] ?? '')) {
    e.preventDefault();
    const sel = ta.value.slice(ta.selectionStart, ta.selectionEnd);
    insertText(ta, e.key + sel + pairs[e.key], 1 + sel.length);
    return;
  }
  if ((e.key === ')' || e.key === ']' || e.key === '}') && ta.value[ta.selectionStart] === e.key && ta.selectionStart === ta.selectionEnd) {
    e.preventDefault();
    ta.setSelectionRange(ta.selectionStart + 1, ta.selectionStart + 1);
  }
}

// --- Indentation in code cells ----------------------------------------------
const INDENT = '  ';
const OPENERS = { ')': '(', ']': '[', '}': '{' };

/** Replaces the selection with `text` as typing would, so that undo works. */
function typeText(ta, text, caretOffset = text.length) {
  const s = ta.selectionStart;
  const ok = text === '' ? document.execCommand('delete') : document.execCommand('insertText', false, text);
  if (!ok) {
    ta.setRangeText(text, s, ta.selectionEnd, 'end');
    ta.dispatchEvent(new Event('input'));
  }
  ta.setSelectionRange(s + caretOffset, s + caretOffset);
}

/** The position of the bracket that the closing one typed at `pos` closes, or -1. */
function matchingOpen(v, pos, closer) {
  const opener = OPENERS[closer];
  let depth = 0;
  for (let i = pos - 1; i >= 0; i--) {
    if (v[i] === closer) depth++;
    else if (v[i] === opener && depth-- === 0) return i;
  }
  return -1;
}

const indentOf = (v, pos) => {
  const start = v.lastIndexOf('\n', pos - 1) + 1;
  return { start, indent: v.slice(start).match(/^[ \t]*/)[0] };
};

/**
 * Enter keeps the indentation of the line, one level more after an opening
 * bracket; a closing bracket typed on an empty line lines up with its
 * opening one; Shift+Tab and Tab on several lines shift them; Backspace in
 * the indentation removes one level. True when the key was handled.
 */
function editIndentation(e, ta) {
  const v = ta.value, s = ta.selectionStart, end = ta.selectionEnd;
  const plain = !e.shiftKey && !e.ctrlKey && !e.metaKey && !e.altKey;
  if (e.key === 'Enter' && plain) {
    e.preventDefault();
    const { start, indent: full } = indentOf(v, s);
    const indent = full.slice(0, s - start);
    const before = v.slice(start, s).replace(/#.*$/, '').trimEnd();
    const opens = /[{([]$/.test(before);
    const inner = indent + (opens ? INDENT : '');
    // Between brackets, { | }: the closing one goes on a line of its own.
    if (opens && /^[})\]]/.test(v.slice(end))) typeText(ta, '\n' + inner + '\n' + indent, 1 + inner.length);
    else typeText(ta, '\n' + inner);
    return true;
  }
  if (OPENERS[e.key] && plain && s === end) {
    const { start } = indentOf(v, s);
    if (!/^[ \t]*$/.test(v.slice(start, s))) return false;
    const open = matchingOpen(v, s, e.key);
    if (open < 0) return false;
    e.preventDefault();
    const target = indentOf(v, open).indent;
    ta.setSelectionRange(start, s);
    // The closing bracket may already be there, inserted with its opener.
    if (v[s] === e.key) { typeText(ta, target); ta.setSelectionRange(start + target.length + 1, start + target.length + 1); }
    else typeText(ta, target + e.key);
    return true;
  }
  if (e.key === 'Tab' && (e.shiftKey || v.slice(s, end).includes('\n'))) {
    e.preventDefault();
    const from = v.lastIndexOf('\n', s - 1) + 1;
    const to = end > s && v[end - 1] === '\n' ? end - 1 : (v.indexOf('\n', end) + 1 || v.length + 1) - 1;
    const lines = v.slice(from, to).split('\n');
    const shifted = lines.map((l) => (e.shiftKey ? l.replace(/^ {1,2}|^\t/, '') : l.trim() ? INDENT + l : l));
    const text = shifted.join('\n');
    ta.setSelectionRange(from, to);
    typeText(ta, text);
    if (s === end) {
      const moved = Math.max(from, s + shifted[0].length - lines[0].length);
      ta.setSelectionRange(moved, moved);
    } else ta.setSelectionRange(from, from + text.length);
    return true;
  }
  if (e.key === 'Backspace' && plain && s === end) {
    const { start } = indentOf(v, s);
    const lead = v.slice(start, s);
    if (!lead || !/^ +$/.test(lead)) return false;
    e.preventDefault();
    const k = lead.length % INDENT.length || INDENT.length;
    ta.setSelectionRange(s - k, s);
    typeText(ta, '');
    return true;
  }
  return false;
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

function wordBefore(ta) {
  const m = ta.value.slice(0, ta.selectionStart).match(/[A-Za-z_Ͱ-Ͽ][A-Za-z0-9_Ͱ-Ͽ]*$/);
  return m ? m[0] : '';
}

// Top-level definitions in the notebook's math cells, in notebook order:
// `f(x) = ...`, `f(x) := ...`, `x = ...`, and lambdas `g = (a, b) -> ...`.
const DEF_RE = /^([ \t]*)([A-Za-z_Ͱ-Ͽ][\wͰ-Ͽ]*)[ \t]*(?:\(([^()]*)\))?[ \t]*:?=(?!=)[ \t]*(.*)$/gm;

function definitionSites(nb = state) {
  const out = [];
  if (!nb) return out;
  for (const cell of nb.cells) {
    if (cell.type !== 'code') continue;
    for (const m of cell.src.matchAll(DEF_RE)) {
      const name = m[2];
      let params = m[3] != null ? m[3].split(',').map((p) => p.trim()).filter(Boolean) : null;
      const lambda = params == null && m[4].match(/^(?:\(([^()]*)\)|([A-Za-z_Ͱ-Ͽ][\wͰ-Ͽ]*))\s*->/);
      if (lambda) params = (lambda[1] ?? lambda[2]).split(',').map((p) => p.trim()).filter(Boolean);
      out.push({ name, params, cell, index: m.index + m[1].length, line: m[0].trim(), rhs: m[4].trim() });
    }
  }
  return out;
}

// Names defined in the notebook: functions with their parameters, variables.
// The last definition wins, as when the notebook runs top to bottom.
function userDefinitions() {
  const out = new Map();
  for (const site of definitionSites()) {
    const { name, params, line } = site;
    out.set(name, params
      ? { name, sig: `${name}(${params.join(', ')})`, params, desc: 'Defined in this notebook.', source: line, user: true, fn: true, site }
      : { name, sig: name, params: [], desc: 'Variable defined in this notebook.', source: line, user: true, fn: false, site });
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
  paint(cell, cell.ta.selectionStart);
  const r = $('.caret-mark', cell.hl).getBoundingClientRect();
  paint(cell);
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
  const word = wordAtCaret(ta);
  followCaret(docFor.has(word) && !user ? docFor.get(word) : d && !user?.fn ? d : null, d && !user?.fn ? call.arg : -1);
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
  const sites = definitionSites(from.nb).filter((d) => d.name === name);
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
    kids.push(h('div', { class: 'hint' }, `${MOD_KEY}-click or F1 to open it in the reference`));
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

// Go to where `name` is defined: its cell in the notebook, or its reference entry.
function goToDefinition(name, from) {
  hideHover();
  const res = resolveName(name, from);
  if (!res) { toast(`No definition of ${name}`); return; }
  if (res.kind === 'builtin') { showHelp(res.doc.name); return; }
  const { cell, index } = res.site;
  focusCell(cell);
  cell.ta.setSelectionRange(index, index + name.length);
  cell.el.scrollIntoView({ block: 'center', behavior: 'smooth' });
  flash(cell);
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
// Files and sharing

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

// A short fingerprint of a shared link, so opening it twice opens one notebook.
const fingerprint = (s) => { let x = 2166136261; for (let i = 0; i < s.length; i++) x = Math.imul(x ^ s.charCodeAt(i), 16777619); return (x >>> 0).toString(36) + s.length.toString(36); };

const docOf = (id) => opened.get(id)?.serialize() ?? { title: lib.meta(id)?.title, ...lib.doc(id) };

async function shareLink(id = state?.id) {
  if (!id) return null;
  return `${location.origin}${location.pathname}#nb=${await pack(docOf(id))}`;
}

async function share(id = state?.id) {
  const url = await shareLink(id);
  if (!url) return;
  if (id === state?.id) history.replaceState(null, '', url);
  try { await navigator.clipboard.writeText(url); toast('Link copied to the clipboard'); }
  catch { toast(id === state?.id ? 'Link is in the address bar' : 'Could not copy the link'); }
}

/** Opens the notebook of a share link (one already imported is reused). */
async function openShared(packed) {
  const fp = fingerprint(packed);
  const known = lib.index.notebooks.find((n) => n.shared === fp);
  if (known) { openNotebook(known.id); return true; }
  let doc;
  try { doc = await unpack(packed); } catch { toast('Could not read the shared notebook in the link'); return false; }
  if (!doc?.cells) return false;
  newNotebook(lib.freshTitle(String(doc.title || 'Shared notebook')), doc, { shared: fp });
  return true;
}

const slug = (s) => s.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'notebook';

function download(id = state?.id) {
  if (!id) return;
  const doc = docOf(id);
  const blob = new Blob([JSON.stringify(doc, null, 2)], { type: 'application/json' });
  const a = h('a', { href: URL.createObjectURL(blob), download: `${slug(doc.title || 'notebook')}.casnb.json` });
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}

function upload() {
  const input = h('input', { type: 'file', accept: '.json,.casnb,application/json,text/plain' });
  input.onchange = async () => {
    const f = input.files[0];
    if (!f) return;
    const text = await f.text();
    let doc;
    try { doc = JSON.parse(text); } catch { doc = { cells: text.split(/\n\s*\n/).map((src) => ({ type: 'code', src })) }; }
    const base = String(doc.title || f.name.replace(/\.casnb\.json$|\.json$|\.casnb$/i, '') || 'Opened notebook');
    newNotebook(lib.freshTitle(base), { cells: doc.cells || [] });
    toast(`Opened ${f.name}`);
  };
  input.click();
}

// ---------------------------------------------------------------------------
// Toasts and theme

function toast(msg, action, fn) {
  const t = h('div', { class: 'toast', role: 'status' }, msg);
  if (action) t.append(h('button', { onclick: () => { fn(); t.remove(); } }, action));
  $('#toasts').append(t);
  setTimeout(() => t.classList.add('fade'), action ? 5000 : 2200);
  setTimeout(() => t.remove(), action ? 5600 : 2800);
}

function setTheme(t) {
  document.documentElement.dataset.theme = t;
  localStorage.setItem('cas-theme', t);
  redrawPlots();
}
const isDark = () => (document.documentElement.dataset.theme || (matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light')) === 'dark';

// ---------------------------------------------------------------------------
// Panes: notebooks, outline, workspace, reference

const nbPane = h('div', { class: 'nb-list' });
const outlinePane = h('div', { class: 'outline' });
const workspacePane = h('div', { class: 'ws-list' });
const helpFilter = h('input', { id: 'help-filter', type: 'search', placeholder: 'Search functions…', 'aria-label': 'Search functions', autocomplete: 'off' });
const helpFollow = h('div', { class: 'help-follow', hidden: true });
const helpBody = h('div', { id: 'help-body' });
const helpPane = h('div', { id: 'help-panel', class: 'help' },
  helpFollow,
  h('div', { class: 'help-head' }, helpFilter),
  h('p', { class: 'help-note' }, 'Click a function for its reference page, and an example to run it in a new cell. F1 in the editor opens the page of the function under the caret.'),
  helpBody);
const wsCount = h('span', { class: 'pane-count' });
const svgIcon = (inner) => `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${inner}</svg>`;

let panes = null;
panes = createPanes({
  notebooks: {
    title: 'Notebooks', body: nbPane,
    icon: svgIcon('<path d="M5 5a2 2 0 0 1 2-2h12v15H7a2 2 0 0 0-2 2z"/><path d="M5 20a2 2 0 0 0 2 1h12v-3"/>'),
    actions: h('button', { class: 'icon pane-action', 'aria-label': 'New notebook', title: 'New notebook', onclick: () => newNotebook() }, ICON.plus()),
  },
  outline: { title: 'Outline', body: outlinePane, icon: svgIcon('<path d="M4 6h16M9 12h11M9 18h11"/>') },
  workspace: {
    title: 'Workspace', body: workspacePane, actions: wsCount,
    icon: svgIcon('<path d="M8 4c-2 0-3 1-3 3v2c0 1.5-1 3-2 3 1 0 2 1.5 2 3v2c0 2 1 3 3 3M16 4c2 0 3 1 3 3v2c0 1.5 1 3 2 3-1 0-2 1.5-2 3v2c0 2-1 3-3 3"/>'),
  },
  help: {
    title: 'Reference', body: helpPane,
    icon: svgIcon('<circle cx="12" cy="12" r="9"/><path d="M9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.6.3-1 .9-1 1.6V14M12 17.5v.01"/>'),
    actions: h('button', { id: 'help-close', class: 'icon pane-action', 'aria-label': 'Close the reference', title: 'Close', onclick: () => panes.fold('help', true) }, ICON.close()),
  },
}, () => {
  document.body.classList.toggle('help-open', panes?.isVisible('help') ?? false);
  measureTop();
});
document.body.classList.toggle('help-open', panes.isVisible('help'));

let paneTimer = null;
function scheduleSidePanes() {
  clearTimeout(paneTimer);
  paneTimer = setTimeout(refreshPanes, 200);
}

function refreshPanes() {
  renderNotebooksPane();
  renderOutline();
  renderWorkspace();
}

function renderNotebooksPane() {
  const all = lib.all;
  const shown = all.slice(0, 12);
  nbPane.replaceChildren(...shown.map((m) => h('button', {
    class: `nb-item${m.id === state?.id && !libraryShown ? ' active' : ''}`, title: m.title, onclick: () => openNotebook(m.id),
  }, h('span', { class: 'nb-name' }, m.title), opened.has(m.id) ? h('span', { class: 'nb-open', title: 'Open in a tab' }) : null, h('span', { class: 'nb-when' }, timeAgo(m.updated)))),
  h('button', { class: 'link-btn', onclick: showLibrary }, all.length > shown.length ? `All ${all.length} notebooks →` : 'All notebooks →'));
}

function headings(nb = state) {
  const out = [];
  for (const cell of nb?.cells ?? []) {
    if (cell.type !== 'text') continue;
    for (const m of cell.src.matchAll(/^(#{1,4})\s+(.+)$/gm)) out.push({ level: m[1].length, text: m[2].replace(/[*`$]/g, ''), cell });
  }
  return out;
}

/** The goals stated in math cells, with their status from the last run. */
function goalList(nb = state) {
  const out = [];
  for (const cell of nb?.cells ?? []) {
    if (cell.type !== 'code') continue;
    const goals = showsLive(cell) ? cell.live.goals ?? [] : cell.count != null && !cell.stale ? cell.goals_ ?? [] : [];
    const lines = cell.src.split('\n');
    lines.forEach((l, i) => {
      const m = l.match(/^\s*goal\b\s*(.*)$/);
      if (!m) return;
      const g = goals.find((x) => x.line === i + 1);
      out.push({ text: m[1].replace(/\s*#.*$/, ''), status: g?.status ?? 'unchecked', cell });
    });
  }
  return out;
}

function renderOutline() {
  const hs = headings();
  const goals = goalList();
  if (!hs.length && !goals.length) { outlinePane.replaceChildren(h('p', { class: 'pane-empty' }, 'Headings in text cells (# Title) and goals appear here.')); return; }
  const min = Math.min(...hs.map((x) => x.level));
  const go = (cell) => () => { cell.el.scrollIntoView({ block: 'start', behavior: 'smooth' }); flash(cell); };
  outlinePane.replaceChildren(...hs.map((x) => h('button', {
    class: 'outline-item', style: `padding-left: ${10 + (x.level - min) * 14}px`, onclick: go(x.cell),
  }, x.text)));
  if (goals.length) {
    const label = { reached: 'Reached', plausible: 'Reached numerically', open: 'Open', unchecked: 'Not checked yet' };
    outlinePane.append(h('div', { class: 'outline-sub' }, 'Goals'), ...goals.map((g) => h('button', {
      class: `outline-goal g-${g.status}`, title: label[g.status] ?? g.status, onclick: go(g.cell),
    }, h('span', { class: 'g-dot' }), h('code', {}, g.text))));
  }
  markOutline();
}

// Marks the heading of the section in view.
function markOutline() {
  const items = [...outlinePane.querySelectorAll('.outline-item')];
  if (!items.length) return;
  const hs = headings();
  let k = 0;
  const top = parseFloat(getComputedStyle(document.body).getPropertyValue('--top')) || 0;
  hs.forEach((x, i) => { if (x.cell.el && x.cell.el.getBoundingClientRect().top < top + 80) k = i; });
  items.forEach((b, i) => b.classList.toggle('current', i === k));
}
window.addEventListener('scroll', () => requestAnimationFrame(markOutline), { passive: true });

function renderWorkspace() {
  const defs = [...userDefinitions().values()];
  wsCount.textContent = defs.length ? plural(defs.length, 'name') : '';
  if (!defs.length) { workspacePane.replaceChildren(h('p', { class: 'pane-empty' }, 'Variables and functions you define appear here.')); return; }
  workspacePane.replaceChildren(...defs.map((d) => {
    const cellNo = indexOf(d.site.cell) + 1;
    const ran = d.site.cell.count != null && !d.site.cell.error;
    return h('button', { class: 'ws-item', title: `${d.source}\nClick to go to the definition`, onclick: () => goToDefinition(d.name, state.cells[state.cells.length - 1]) },
      h('span', { class: 'ws-top' }, h('code', { class: 'ws-name' }, d.sig), h('span', { class: 'ws-kind' }, `${d.fn ? 'function' : 'value'} · cell ${cellNo}`)),
      h('code', { class: `ws-src${ran ? '' : ' not-run'}` }, d.site.rhs.length > 60 ? d.site.rhs.slice(0, 58) + '…' : d.site.rhs));
  }));
}

// The reference: every function, the language, the argument types and keys.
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
    helpFilter.value = '';
    show();
  };
  const back = () => { view = history.length ? history.pop() : null; show(); };
  const home = () => { history.length = 0; view = null; show(); };
  const show = () => {
    token++;
    helpPane.classList.toggle('ref-page', view != null);
    // The top of the pane comes into view, as on a new page.
    const sc = helpPane.closest('.panes');
    if (sc) { const dy = helpPane.getBoundingClientRect().top - sc.getBoundingClientRect().top; if (dy < 0) sc.scrollTop += dy; }
    if (view) renderView(view, token); else renderIndex();
  };
  const openGroup = async (g) => {
    const ref = await loadReference();
    const hit = ref.pages.get(g.items[0].name);
    if (hit) open({ topic: hit.topic.file });
  };

  const example = (src) => h('code', { class: 'example', title: 'Run in a new cell', onclick: () => tryExample(src) }, src);
  const keys = h('div', {}, h('h3', {}, 'Keys'), h('dl', {}, KEYS.flatMap(([k, d]) => [h('dt', {}, k), h('dd', {}, d)])));
  const renderIndex = () => {
    const q = helpFilter.value.trim().toLowerCase();
    const hit = (...texts) => !q || texts.some((t) => t.toLowerCase().includes(q));
    helpBody.replaceChildren();
    const lang = LANGUAGE.filter(([src, desc]) => hit(src, desc));
    if (lang.length) {
      helpBody.append(h('h3', {}, 'Language'));
      helpBody.append(h('dl', {}, lang.flatMap(([src, desc]) => [h('dt', {}, example(src)), h('dd', {}, desc)])));
    }
    const types = [...TYPE_DOCS].filter(([t, desc]) => hit(t, desc) || (q && 'argument types'.includes(q)));
    if (types.length) {
      helpBody.append(h('h3', {}, 'Argument types'));
      helpBody.append(h('dl', { class: 'types' }, types.flatMap(([t, desc]) => [h('dt', {}, h('span', { class: 'sig' }, t)), h('dd', {}, desc)])));
    }
    // An exact name match comes first.
    const exact = q && docFor.get(helpFilter.value.trim());
    for (const g of groups) {
      const shown = g.items.filter((d) => hit(d.name, d.desc, d.group, ...d.aliases));
      if (!shown.length) continue;
      helpBody.append(h('h3', {}, h('a', { href: '#', class: 'ref-link', title: `Overview of ${g.name}`, onclick: (e) => { e.preventDefault(); openGroup(g); } }, g.name)));
      const dl = h('dl');
      for (const d of shown) {
        const dt = h('dt', { id: `doc-${d.name}`, class: d === exact ? 'exact' : '' },
          h('a', { href: '#', class: 'sig ref-link', title: 'Open the reference page', onclick: (e) => { e.preventDefault(); open({ page: d.name }); } }, d.sig));
        if (d.aliases.length) dt.append(h('span', { class: 'aliases' }, ` also ${d.aliases.join(', ')}`));
        dl.append(dt, h('dd', {}, d.desc, d.example ? h('div', {}, example(d.example)) : null));
      }
      helpBody.append(dl);
    }
    if (exact) $(`#doc-${CSS.escape(exact.name)}`, helpBody)?.scrollIntoView({ block: 'nearest' });
    if (!helpBody.children.length) helpBody.append(h('p', { class: 'help-note' }, 'No function matches.'));
    else if (!q) helpBody.append(keys);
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
    helpBody.replaceChildren(h('p', { class: 'help-note' }, 'Loading the reference…'));
    let ref;
    try { ref = await loadReference(); } catch (e) {
      helpBody.replaceChildren(nav(), h('p', { class: 'help-note' }, `The reference could not be loaded: ${e.message}`));
      return;
    }
    if (my !== token) return;
    const art = h('article', { class: 'ref' }, nav());
    const blocks = [];
    if (v.page) {
      const hit = ref.pages.get(v.page);
      if (!hit) { art.append(h('p', { class: 'help-note' }, `No reference page for ${v.page}.`)); helpBody.replaceChildren(art); return; }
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
    helpBody.replaceChildren(art);
    runBlocks(blocks, my);
  };

  helpFilter.addEventListener('input', () => {
    if (view) { history.length = 0; view = null; token++; helpPane.classList.remove('ref-page'); }
    renderIndex();
  });
  helpFilter.addEventListener('keydown', (e) => { if (e.key === 'Escape' && helpFilter.value) { e.stopPropagation(); helpFilter.value = ''; renderIndex(); } });
  renderIndex();
  // Opens the reference page of a builtin, or searches for `name`.
  return (name) => {
    const d = name && docFor.get(name);
    history.length = 0;
    view = null;
    panes.show('help');
    if (d) { open({ page: d.name }); return; }
    helpFilter.value = name ?? '';
    show();
  };
}

// While the reference is open, it shows the builtin under the caret.
let followed = null;
function followCaret(d, arg = -1) {
  if (!document.body.classList.contains('help-open')) return;
  const key = d ? `${d.name}:${arg}` : null;
  if (key === followed) return;
  followed = key;
  helpFollow.hidden = !d;
  if (!d) return;
  const types = d.types ?? [];
  const params = d.params.map((p, k) => h('div', { class: `fp${k === arg || (d.params.at(-1) === '...' && k === d.params.length - 2 && arg >= k) ? ' on' : ''}` },
    h('code', {}, p), h('span', {}, types[k] ?? '')));
  helpFollow.replaceChildren(
    h('div', { class: 'follow-label' }, 'At the caret'),
    h('a', { href: '#', class: 'sig ref-link', title: 'Open the reference page', onclick: (e) => { e.preventDefault(); showHelp(d.name); } }, d.sig),
    h('div', { class: 'follow-desc' }, d.desc),
    params.length ? h('div', { class: 'follow-params' }, params) : null,
    d.example ? h('button', { class: 'follow-example', title: 'Run in a new cell', onclick: () => tryExample(d.example) }, h('code', {}, d.example), h('span', {}, 'Run below')) : null);
}

function tryExample(src) {
  if (!state) return;
  const f = state.focused && state.cells.includes(state.focused) ? state.focused : null;
  const at = f ? indexOf(f) : state.cells.length - 1;
  const target = f && !f.src.trim() && f.type === 'code' ? f : insertCell(at, 'code', '', false);
  target.ta.value = src;
  target.ta.dispatchEvent(new Event('input'));
  runFrom(target);
  focusCell(target, true);
}

const KEYS = [
  ['Shift+Enter', 'Run the cell and go to the next one.'],
  [`${MOD_KEY}+Enter`, 'Run the cell and stay.'],
  ['Alt+Enter', 'Run and insert a cell below.'],
  [`${MOD_KEY}+K`, 'Search functions, cells, notebooks and commands.'],
  ['Tab / Ctrl+Space', 'Complete a name; suggestions also appear as you type.'],
  ['F1', 'Show the documentation of the function under the caret.'],
  [`${MOD_KEY}-click / F12`, 'Go to the definition of a name (the reference for builtins).'],
  ['↑ / ↓ at the edges', 'Move between cells.'],
  ['Esc', 'Leave the editor; the cell stays selected.'],
  ['j / k', 'With a cell selected: select the next or previous cell.'],
  ['a / b', 'With a cell selected: add a cell above or below.'],
  ['m / t', 'With a cell selected: make it a math or a text cell.'],
  ['Enter', 'With a cell selected: edit it.'],
  [`${MOD_KEY}+B / ${MOD_KEY}+Alt+B`, 'Show or hide the left or right sidebar.'],
  [`${MOD_KEY}+\\`, 'Focus mode: hide both sidebars.'],
  ['Alt+N', 'New notebook.'],
];

// ---------------------------------------------------------------------------
// Library view

function showLibrary() {
  if (state) { state.scroll = scrollY; flushSave(state); }
  closeCompletion(); hideSignature(); hideHover();
  libraryShown = true;
  $('#notebook').hidden = true;
  $('#library').hidden = false;
  document.body.classList.add('library-mode');
  renderLibrary();
  updateTitle();
  renderTabs();
  renderNotebooksPane();
  scrollTo(0, 0);
}

function hideLibrary(render = true) {
  if (!libraryShown) return;
  libraryShown = false;
  $('#library').hidden = true;
  $('#notebook').hidden = false;
  document.body.classList.remove('library-mode');
  if (render) { updateTitle(); renderTabs(); renderNotebooksPane(); }
}

let libFilter = '';
function renderLibrary() {
  const root = $('#library');
  const filter = h('input', { type: 'search', class: 'lib-filter', placeholder: 'Filter by name or content', 'aria-label': 'Filter notebooks', value: libFilter });
  const grid = h('div', { class: 'lib-grid' });
  const fill = () => {
    const q = libFilter.trim().toLowerCase();
    const list = lib.all.filter((m) => !q || [m.title, m.preview ?? '', m.blurb ?? ''].some((t) => t.toLowerCase().includes(q)));
    grid.replaceChildren(...list.map(card), h('button', { class: 'lib-card lib-blank', onclick: () => newNotebook() }, ICON.plus(), h('span', {}, 'Blank notebook'), h('kbd', {}, 'Alt N')));
  };
  filter.addEventListener('input', () => { libFilter = filter.value; fill(); });
  fill();
  root.replaceChildren(
    h('div', { class: 'lib-head' },
      h('h1', { id: 'library-title' }, 'Notebooks'),
      filter,
      h('button', { class: 'btn', onclick: upload }, 'Open .json'),
      h('button', { class: 'btn', onclick: pasteLink }, 'Paste share link'),
      h('button', { class: 'btn primary', onclick: () => newNotebook() }, '+ New notebook')),
    h('p', { class: 'lib-note' }, `${plural(lib.index.notebooks.length, 'notebook')}, stored in this browser. Download one as a file to keep it elsewhere.`),
    grid,
    h('h2', {}, 'Start from an example'),
    h('div', { class: 'lib-examples' }, EXAMPLES.map((ex) => h('button', { class: 'lib-example', 'data-id': ex.id, onclick: () => openExample(ex.id) }, h('b', {}, ex.title), h('span', {}, ex.summary)))));
}

function card(m) {
  let preview = null;
  if (m.preview) {
    try { const ml = JSON.parse(K.kernel_preview(m.preview)); if (ml) preview = h('div', { class: 'lib-math', html: ml }); } catch { /* not an expression */ }
    if (!preview) preview = h('code', { class: 'lib-code' }, m.preview);
  } else preview = h('div', { class: 'lib-blurb' }, m.blurb || 'Empty notebook');
  const title = h('span', { class: 'lib-title' }, m.title);
  const menuBtn = h('button', { class: 'icon lib-menu', 'aria-label': `Actions for ${m.title}`, 'aria-haspopup': 'menu', onclick: (e) => {
    e.stopPropagation();
    popMenu(menuBtn, [
      { label: 'Open', run: () => openNotebook(m.id) },
      { label: 'Rename', run: () => renameInCard(m, title) },
      { label: 'Duplicate', run: () => { duplicateNotebook(m.id); } },
      { label: 'Download .json', run: () => download(m.id) },
      { label: 'Copy share link', run: () => share(m.id) },
      '-',
      { label: 'Delete', danger: true, run: () => deleteNotebook(m.id) },
    ]);
  } }, ICON.more());
  return h('div', { class: `lib-card${opened.has(m.id) ? ' is-open' : ''}` },
    h('button', { class: 'lib-open', onclick: () => openNotebook(m.id), 'aria-label': `Open ${m.title}` }, h('div', { class: 'lib-preview' }, preview)),
    h('div', { class: 'lib-info' },
      h('div', { class: 'lib-row' }, title, opened.has(m.id) ? h('span', { class: 'badge' }, 'open') : null, menuBtn),
      h('div', { class: 'lib-meta' }, `${plural(m.ncells ?? 0, 'cell')} · edited ${timeAgo(m.updated)}`)));
}

function renameInCard(m, titleEl) {
  const input = h('input', { class: 'lib-rename', value: m.title, 'aria-label': 'Notebook title' });
  titleEl.replaceWith(input);
  input.focus();
  input.select();
  let done = false;
  const commit = (ok) => { if (done) return; done = true; if (ok) renameNotebook(m.id, input.value); renderLibrary(); };
  input.addEventListener('keydown', (e) => { if (e.key === 'Enter') commit(true); if (e.key === 'Escape') commit(false); });
  input.addEventListener('blur', () => commit(true));
}

async function pasteLink() {
  let text = '';
  try { text = await navigator.clipboard.readText(); } catch { /* not allowed */ }
  if (!/#nb=/.test(text)) text = prompt('Paste a share link') ?? '';
  const m = text.match(/#nb=([A-Za-z0-9_-]+)/);
  if (m) await openShared(m[1]);
  else if (text) toast('That is not a notebook link');
}

// ---------------------------------------------------------------------------
// Command palette

function commands() {
  const nbCmd = (c) => ({ ...c, disabled: !state || c.disabled });
  const list = [
    nbCmd({ label: 'Run all cells', run: () => runAll() }),
    nbCmd({ label: 'Stop the computation', run: () => stop(), disabled: !state?.kernel?.busy }),
    nbCmd({ label: 'Restart the kernel and clear variables', run: () => restart() }),
    nbCmd({ label: 'Clear all outputs', run: () => clearOutputs() }),
    { label: 'New notebook', kbd: 'Alt+N', run: () => newNotebook() },
    { label: 'Open a notebook file…', run: upload },
    nbCmd({ label: 'Save the notebook as a file', run: () => download() }),
    nbCmd({ label: 'Copy share link', run: () => share() }),
    nbCmd({ label: 'Rename the notebook', run: () => { const t = $('#nb-title'); t.focus(); t.select(); } }),
    nbCmd({ label: 'Duplicate the notebook', run: () => duplicateNotebook(state.id) }),
    nbCmd({ label: 'Close the notebook', run: () => closeTab(state.id) }),
    { label: 'Show all notebooks', run: showLibrary },
    { label: 'Paste a share link', run: pasteLink },
    nbCmd({ label: 'Add a math cell at the end', run: () => insertCell(state.cells.length - 1, 'code') }),
    nbCmd({ label: 'Add a text cell at the end', run: () => insertCell(state.cells.length - 1, 'text') }),
    { label: 'Toggle the left sidebar', kbd: `${MOD_KEY}+B`, run: () => panes.toggle('left') },
    { label: 'Toggle the right sidebar', kbd: `${MOD_KEY}+Alt+B`, run: () => panes.toggle('right') },
    { label: 'Focus mode', kbd: `${MOD_KEY}+\\`, run: () => panes.toggleFocus() },
    ...Object.entries(PRESETS).map(([k, p]) => ({ label: `Layout: ${p.label}`, sub: p.desc, run: () => panes.preset(k) })),
    { label: 'Layout: reset', run: () => panes.reset() },
    { label: 'Show the notebooks pane', run: () => panes.show('notebooks') },
    { label: 'Show the outline', run: () => panes.show('outline') },
    { label: 'Show the workspace', run: () => panes.show('workspace') },
    { label: 'Show the reference', kbd: 'F1', run: () => showHelp('') },
    { label: `Reactive updates: turn ${$('#auto-deps').checked ? 'off' : 'on'}`, run: () => { const c = $('#auto-deps'); c.checked = !c.checked; c.dispatchEvent(new Event('change')); } },
    { label: `Theme: ${isDark() ? 'light' : 'dark'}`, run: () => setTheme(isDark() ? 'light' : 'dark') },
  ];
  return list.filter((c) => !c.disabled);
}

function fnLabel(c) {
  const params = c.fn && c.params?.length ? `(${c.params.join(', ')})` : c.fn ? '()' : '';
  return h('span', {}, h('b', { class: 'mono' }, c.name), h('span', { class: 'mono muted' }, params));
}

function insertFunction(c) {
  if (!state) return;
  const f = state.focused && state.cells.includes(state.focused) && state.focused.type === 'code' ? state.focused : null;
  const target = f ?? insertCell(state.cells.length - 1, 'code', '', false);
  target.ta.focus();
  if (target.caret) target.ta.setSelectionRange(...target.caret);
  const isFn = c.fn && target.ta.value[target.ta.selectionStart] !== '(';
  insertText(target.ta, c.name + (isFn ? '()' : ''), c.name.length + (isFn ? 1 : 0));
  updateSignature(target);
}

function paletteSearch(q, scope) {
  const groups = [];
  const lq = q.toLowerCase();
  const want = (s) => scope === 'all' || scope === s;
  if (want('functions') && (q || scope === 'functions')) {
    const list = (q ? candidates(q) : [...docFor.values()].filter((d, i, a) => a.indexOf(d) === i).map((d) => ({ ...d, fn: d.group !== 'Constants' })))
      .slice(0, scope === 'functions' ? 80 : 6);
    groups.push({ name: 'Functions', items: list.map((c) => ({
      label: fnLabel(c), sub: c.user ? 'yours' : c.alias ? `→ ${c.alias}` : c.group, hint: state ? 'insert' : '',
      detail: () => h('div', {}, ...docDetail(c),
        c.example ? h('button', { class: 'mini', onclick: () => { palette.close(false); tryExample(c.example); } }, 'Run the example') : null,
        h('p', { class: 'muted' }, '↵ inserts it at the caret')),
      run: () => insertFunction(c),
    })) });
  }
  if (want('cells') && state) {
    const hits = state.cells.map((c, i) => ({ c, i })).filter(({ c }) => c.src.trim() && (!lq || c.src.toLowerCase().includes(lq)));
    groups.push({ name: 'In this notebook', items: hits.slice(0, scope === 'cells' ? 50 : 5).map(({ c, i }) => {
      const line = c.src.split('\n').find((l) => !lq || l.toLowerCase().includes(lq)) ?? c.src;
      return { label: h('span', { class: c.type === 'code' ? 'mono' : '' }, line.trim().slice(0, 90)), sub: `${c.type === 'code' ? 'math' : 'text'} cell ${i + 1}`, hint: 'jump',
        run: () => { c.el.scrollIntoView({ block: 'center' }); flash(c); if (c.type === 'code') focusCell(c, true); } };
    }) });
  }
  if (want('notebooks')) {
    const list = lib.all.filter((m) => !lq || m.title.toLowerCase().includes(lq));
    groups.push({ name: 'Notebooks', items: list.slice(0, scope === 'notebooks' ? 50 : q ? 5 : 4).map((m) => ({
      label: m.title, sub: `edited ${timeAgo(m.updated)}`, hint: m.id === state?.id ? 'current' : opened.has(m.id) ? 'open' : '',
      run: () => openNotebook(m.id) })) });
    if (q || scope === 'notebooks') {
      const exs = EXAMPLES.filter((x) => !lq || x.title.toLowerCase().includes(lq) || x.summary.toLowerCase().includes(lq));
      groups.push({ name: 'Examples', items: exs.slice(0, scope === 'notebooks' ? 20 : 4).map((x) => ({
        label: x.title, sub: x.summary, hint: 'open', run: () => openExample(x.id) })) });
    }
  }
  if (want('commands')) {
    const list = commands().filter((c) => !lq || c.label.toLowerCase().includes(lq) || c.sub?.toLowerCase().includes(lq));
    groups.push({ name: 'Commands', items: list.slice(0, scope === 'commands' || !q ? 40 : 8) });
  }
  return groups;
}

const palette = createPalette(paletteSearch);

// ---------------------------------------------------------------------------
// Header menus

function moreMenu() {
  popMenu($('#more-btn'), [
    { id: 'new', label: 'New notebook', kbd: 'Alt+N', run: () => newNotebook() },
    { id: 'upload', label: 'Open a file…', run: upload },
    { id: 'download', label: 'Save as a file', run: () => download(), disabled: !state },
    { label: 'Share link', run: () => share(), disabled: !state },
    { label: 'All notebooks', run: showLibrary },
    '-',
    { id: 'restart', label: 'Restart kernel', desc: 'Clears every variable', run: () => restart(), disabled: !state },
    { id: 'clear', label: 'Clear outputs', run: () => clearOutputs(), disabled: !state },
    '-',
    { id: 'theme', label: isDark() ? 'Light theme' : 'Dark theme', run: () => setTheme(isDark() ? 'light' : 'dark') },
    { id: 'help', label: 'Reference and shortcuts', kbd: 'F1', run: () => showHelp('') },
  ]);
}

function layoutMenu() {
  const L = panes.layout;
  popMenu($('#layout-btn'), [
    ...Object.entries(PRESETS).map(([k, p]) => ({ label: p.label, desc: p.desc, run: () => panes.preset(k),
      checked: k === 'focus' ? L.focus : !L.focus && L.open.left === p.open.left && L.open.right === p.open.right && String(L.left) === String(p.left) && String(L.right) === String(p.right) })),
    '-',
    { label: 'Left sidebar', kbd: `${MOD_KEY}+B`, run: () => panes.toggle('left'), checked: L.open.left && !L.focus },
    { label: 'Right sidebar', kbd: `${MOD_KEY}+Alt+B`, run: () => panes.toggle('right'), checked: L.open.right && !L.focus },
    { label: 'Reset layout', run: () => panes.reset() },
  ]);
}

// ---------------------------------------------------------------------------
// Math keys for touch screens, above the on-screen keyboard

const COARSE = matchMedia('(pointer: coarse)');
const MATH_KEYS = [['^', '^'], ['(', '()', 1], [')', ')'], ['[ ]', '[]', 1], ['x', 'x'], ['π', 'pi'], ['√', 'sqrt()', 5], ['∞', 'oo'], [',', ', '], ['=', ' = ']];
let mathKeysCell = null;
function buildMathKeys() {
  const bar = $('#mathkeys');
  const keys = h('div', { class: 'mk-keys' }, MATH_KEYS.map(([label, text, caret]) => h('button', {
    class: 'mk', onpointerdown: (e) => e.preventDefault(),
    onclick: () => { if (mathKeysCell) insertText(mathKeysCell.ta, text, caret ?? text.length); },
  }, label)));
  const run = h('button', { class: 'mk run', onpointerdown: (e) => e.preventDefault(), onclick: () => { if (mathKeysCell) runFrom(mathKeysCell); } }, 'Run cell');
  bar.append(keys, run);
}
function showMathKeys(cell) {
  if (!COARSE.matches || cell.type !== 'code') return;
  mathKeysCell = cell;
  $('#mathkeys').hidden = false;
  document.body.classList.add('mathkeys-on');
}
function hideMathKeys() {
  setTimeout(() => {
    if (document.activeElement?.tagName === 'TEXTAREA') return;
    mathKeysCell = null;
    $('#mathkeys').hidden = true;
    document.body.classList.remove('mathkeys-on');
  }, 100);
}

// ---------------------------------------------------------------------------
// Welcome notebook and examples

const WELCOME = [
  ['text', '# Welcome\nA computer algebra system written in MoonBit, running entirely in your browser. Press **Shift+Enter** to run a cell. Press **Ctrl+K** (⌘K on a Mac) to search functions and commands, and open the **Reference** pane for every function. **All notebooks** has example notebooks that introduce calculus, linear algebra, complex analysis, numerical methods, probability and more, including two on computing $\\pi$: by geometry and by algorithms.'],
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

// The examples: the tour above, then the notebooks of web/notebooks/.
const EXAMPLES = [
  { id: 'welcome', title: 'Welcome tour', summary: 'Algebra, calculus, matrices, complex analysis, primes and plots, a few cells each.' },
  ...NOTEBOOKS,
];

async function fetchExample(id) {
  if (id === 'welcome') return { cells: WELCOME.map(([type, src]) => ({ type, src })) };
  const r = await fetch(new URL(`./notebooks/${id}.md`, import.meta.url));
  if (!r.ok) throw new Error(`${r.status}`);
  return { cells: parseNotebook(await r.text()) };
}

/** Opens an example as a notebook of its own and runs it. One opened before
 *  is reused, with your changes; Duplicate makes a fresh copy. */
async function openExample(id) {
  const known = lib.index.notebooks.find((n) => n.example === id);
  if (known) { openNotebook(known.id); clearHash(); return true; }
  const title = id === 'welcome' ? 'Welcome tour' : notebookTitle(id);
  let doc;
  try { doc = await fetchExample(id); } catch { toast(`Could not load the example “${title}”`); return false; }
  newNotebook(lib.freshTitle(title), doc, { example: id });
  clearHash();
  scrollTo(0, 0);
  runAll();
  return true;
}

const clearHash = () => { if (location.hash) history.replaceState(null, '', location.pathname + location.search); };

// ---------------------------------------------------------------------------
// Startup

let showHelp = () => {};

function measureTop() {
  document.body.style.setProperty('--top', `${$('#top').offsetHeight}px`);
}

async function init() {
  const theme = localStorage.getItem('cas-theme');
  if (theme) document.documentElement.dataset.theme = theme;
  $('#palette-kbd').textContent = IS_MAC ? '⌘K' : 'Ctrl K';
  new ResizeObserver(measureTop).observe($('#top'));
  measureTop();

  $('#run-all').onclick = () => runAll();
  $('#stop').onclick = () => stop();
  $('#share').onclick = () => share();
  $('#more-btn').onclick = moreMenu;
  $('#layout-btn').onclick = layoutMenu;
  $('#palette-open').onclick = () => palette.open();
  $('#tab-new').onclick = () => newNotebook();
  $('#library-open').onclick = showLibrary;
  const title = $('#nb-title');
  title.addEventListener('input', () => {
    title.size = Math.max(8, Math.min(40, title.value.length + 1));
    if (state && !libraryShown) { lib.rename(state.id, title.value.trim() || 'Untitled'); renderTabs(); scheduleSidePanes(); }
  });
  title.addEventListener('keydown', (e) => { if (e.key === 'Enter' || e.key === 'Escape') { e.preventDefault(); title.blur(); } });
  title.addEventListener('blur', () => { if (state && !libraryShown && !title.value.trim()) { title.value = 'Untitled'; renameNotebook(state.id, 'Untitled'); } });
  $('#auto-deps').checked = localStorage.getItem('cas-auto-deps') !== 'off';
  $('#auto-deps').onchange = (e) => localStorage.setItem('cas-auto-deps', e.target.checked ? 'on' : 'off');
  buildMathKeys();

  document.addEventListener('keydown', (e) => {
    if (palette.isOpen) return;
    const mod = e.ctrlKey || e.metaKey;
    if (mod && !e.altKey && e.code === 'KeyK') { e.preventDefault(); palette.open(); return; }
    if (mod && e.code === 'KeyS') { e.preventDefault(); if (state) { flushSave(state); toast('Saved in this browser'); } return; }
    if (mod && e.code === 'KeyB') { e.preventDefault(); panes.toggle(e.altKey ? 'right' : 'left'); return; }
    if (mod && e.code === 'Backslash') { e.preventDefault(); panes.toggleFocus(); return; }
    if (e.altKey && !mod && e.code === 'KeyN') { e.preventDefault(); newNotebook(); return; }
    onCellModeKey(e);
  });
  document.addEventListener('focusin', (e) => { if (state?.selected && e.target !== state.selected.el) select(null); });
  showHelp = buildHelp();
  window.addEventListener('hashchange', () => {
    const id = location.hash.match(/^#example=([\w-]+)$/)?.[1];
    if (id) openExample(id);
    const nb = location.hash.match(/^#nb=(.+)$/)?.[1];
    if (nb) openShared(nb);
  });

  // A shared link or an example link opens its notebook; otherwise the tabs
  // of last time.
  const m = location.hash.match(/^#nb=(.+)$/);
  const ex = location.hash.match(/^#example=([\w-]+)$/);
  let shown = false;
  const { open: openIds, active } = lib.index;
  for (const id of openIds) openNotebook(id, { show: false });
  if (m) shown = await openShared(m[1]);
  else if (ex) shown = await openExample(ex[1]);
  if (!shown) {
    const id = active ?? openIds[0] ?? lib.all[0]?.id;
    if (id) openNotebook(id);
    else newNotebook('Welcome', { cells: WELCOME.map(([type, src]) => ({ type, src })) });
  }
  if (new URLSearchParams(location.search).has('run')) runAll();
}

init();
