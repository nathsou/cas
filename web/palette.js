// The command palette (Ctrl+K / ⌘K): one search over functions, the cells of
// the open notebook, the notebooks of the library and every command.
// `search(query, scope)` returns groups: [{ name, items: [{ label, sub?,
// kbd?, hint?, detail?() -> Node, run() }] }]. Typing ">" searches commands
// only and "#" the cells.

const SCOPES = [
  ['all', 'All'], ['functions', 'Functions'], ['cells', 'Cells'], ['notebooks', 'Notebooks'], ['commands', 'Commands'],
];

export function createPalette(search) {
  const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; };
  const overlay = el('div', 'palette-overlay');
  overlay.hidden = true;
  const dialog = el('div', 'palette');
  dialog.setAttribute('role', 'dialog');
  dialog.setAttribute('aria-modal', 'true');
  dialog.setAttribute('aria-label', 'Command palette');
  const input = el('input', 'palette-input');
  Object.assign(input, { type: 'text', placeholder: 'Search functions, cells, notebooks and commands', spellcheck: false, autocomplete: 'off' });
  input.setAttribute('aria-label', 'Search');
  input.setAttribute('role', 'combobox');
  input.setAttribute('aria-expanded', 'true');
  input.setAttribute('aria-controls', 'palette-list');
  const chips = el('div', 'palette-chips');
  const head = el('div', 'palette-head');
  head.insertAdjacentHTML('afterbegin', '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/></svg>');
  head.append(input, chips);
  const list = el('div', 'palette-list');
  list.id = 'palette-list';
  list.setAttribute('role', 'listbox');
  const detail = el('div', 'palette-detail');
  const body = el('div', 'palette-body');
  body.append(list, detail);
  const foot = el('div', 'palette-foot');
  foot.innerHTML = '<span><kbd>↑</kbd><kbd>↓</kbd> move</span><span><kbd>↵</kbd> choose</span><span><kbd>tab</kbd> next group</span><span><kbd>esc</kbd> close</span><span class="grow">Type <kbd>&gt;</kbd> for commands, <kbd>#</kbd> for cells</span>';
  dialog.append(head, body, foot);
  overlay.append(dialog);
  document.body.append(overlay);

  let scope = 'all', items = [], index = 0, groupsStart = [], returnFocus = null;

  for (const [id, label] of SCOPES) {
    const b = el('button', 'chip', label);
    b.type = 'button';
    b.dataset.scope = id;
    b.onmousedown = (e) => e.preventDefault();
    b.onclick = () => { scope = id; update(); };
    chips.append(b);
  }

  function update() {
    let q = input.value;
    let s = scope;
    if (q.startsWith('>')) { s = 'commands'; q = q.slice(1); }
    else if (q.startsWith('#')) { s = 'cells'; q = q.slice(1); }
    for (const b of chips.children) b.classList.toggle('on', b.dataset.scope === s);
    const groups = search(q.trim(), s).filter((g) => g.items.length);
    list.replaceChildren();
    items = [];
    groupsStart = [];
    for (const g of groups) {
      groupsStart.push(items.length);
      list.append(el('div', 'palette-group', g.name));
      for (const it of g.items) {
        const k = items.length;
        const row = el('div', 'palette-item');
        row.id = `palette-item-${k}`;
        row.setAttribute('role', 'option');
        const label = el('span', 'pi-label');
        if (it.label instanceof Node) label.append(it.label); else label.textContent = it.label;
        row.append(label);
        if (it.sub) row.append(el('span', 'pi-sub', it.sub));
        if (it.hint) row.append(el('span', 'pi-hint', it.hint));
        if (it.kbd) row.append(el('kbd', null, it.kbd));
        row.onmousemove = () => { if (index !== k) { index = k; mark(); } };
        row.onmousedown = (e) => e.preventDefault();
        row.onclick = () => choose(k);
        list.append(row);
        items.push({ ...it, row });
      }
    }
    if (!items.length) list.append(el('div', 'palette-empty', 'Nothing matches.'));
    index = 0;
    mark();
  }

  function mark() {
    items.forEach((it, k) => { it.row.classList.toggle('active', k === index); it.row.setAttribute('aria-selected', String(k === index)); });
    const it = items[index];
    if (it) { it.row.scrollIntoView({ block: 'nearest' }); input.setAttribute('aria-activedescendant', it.row.id); }
    detail.replaceChildren();
    const d = it?.detail?.();
    detail.hidden = !d;
    if (d) detail.append(d);
  }

  function choose(k) {
    const it = items[k];
    if (!it) return;
    close(false);
    it.run();
  }

  function open(prefix = '') {
    returnFocus = document.activeElement;
    overlay.hidden = false;
    input.value = prefix;
    scope = 'all';
    update();
    input.focus();
  }

  function close(restore = true) {
    overlay.hidden = true;
    if (restore && returnFocus?.isConnected) returnFocus.focus();
  }

  input.addEventListener('input', update);
  input.addEventListener('keydown', (e) => {
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      e.preventDefault();
      if (items.length) { index = (index + (e.key === 'ArrowDown' ? 1 : -1) + items.length) % items.length; mark(); }
    } else if (e.key === 'Tab') {
      e.preventDefault();
      if (!groupsStart.length) return;
      const g = groupsStart.findLastIndex((s) => s <= index);
      index = groupsStart[(g + (e.shiftKey ? -1 : 1) + groupsStart.length) % groupsStart.length];
      mark();
    } else if (e.key === 'Enter') { e.preventDefault(); choose(index); }
    else if (e.key === 'Escape') { e.preventDefault(); close(); }
  });
  overlay.addEventListener('mousedown', (e) => { if (e.target === overlay) close(); });

  return { open, close, get isOpen() { return !overlay.hidden; } };
}
