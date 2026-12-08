// Docked panes in two sidebars. A pane folds to its title; it can be dragged
// by its header to another place in its sidebar or to the other sidebar, or
// moved with its menu. A sidebar folds to a strip of icons, one per pane, and
// can be resized by dragging its inner edge. Focus mode hides both. The layout
// is kept in localStorage: it belongs to the person, not to a notebook.

const KEY = 'cas-layout-v1';
const NARROW = matchMedia('(max-width: 899px)');
const WIDTH = { left: 264, right: 340 };
const DEFAULT = () => ({
  left: ['notebooks', 'outline', 'workspace'], right: ['help'], folded: [],
  open: { left: !NARROW.matches && innerWidth >= 1000, right: !NARROW.matches && innerWidth >= 1240 },
  width: { ...WIDTH }, focus: false,
});
export const PRESETS = {
  study: { label: 'Study', desc: 'Notebooks, outline and workspace left, reference right', left: ['notebooks', 'outline', 'workspace'], right: ['help'], open: { left: true, right: true } },
  reference: { label: 'Reference', desc: 'Reference on the right, nothing on the left', left: ['notebooks', 'outline', 'workspace'], right: ['help'], open: { left: false, right: true } },
  explore: { label: 'Explore', desc: 'Workspace and reference together on the right', left: ['notebooks', 'outline'], right: ['workspace', 'help'], open: { left: false, right: true } },
  focus: { label: 'Focus', desc: 'Only the cells', focus: true },
};

const svg = (inner, size = 16) => `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${inner}</svg>`;
export const ICONS = {
  sidebarLeft: svg('<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M9 4v16"/>', 18),
  sidebarRight: svg('<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M15 4v16"/>', 18),
  chevron: svg('<path d="m9 6 6 6-6 6"/>', 12),
  more: '<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><circle cx="5" cy="12" r="1.8"/><circle cx="12" cy="12" r="1.8"/><circle cx="19" cy="12" r="1.8"/></svg>',
  grip: '<svg width="10" height="14" viewBox="0 0 10 14" fill="currentColor" aria-hidden="true"><circle cx="2.5" cy="2.5" r="1.3"/><circle cx="7.5" cy="2.5" r="1.3"/><circle cx="2.5" cy="7" r="1.3"/><circle cx="7.5" cy="7" r="1.3"/><circle cx="2.5" cy="11.5" r="1.3"/><circle cx="7.5" cy="11.5" r="1.3"/></svg>',
};

function loadLayout(ids) {
  let l;
  try { l = JSON.parse(localStorage.getItem(KEY)); } catch { l = null; }
  const d = DEFAULT();
  if (!l || !Array.isArray(l.left) || !Array.isArray(l.right)) return d;
  l = { ...d, ...l, open: { ...d.open, ...l.open }, width: { ...d.width, ...l.width } };
  // Every known pane exactly once; new panes go to their default side.
  const seen = new Set();
  for (const side of ['left', 'right']) l[side] = l[side].filter((p) => ids.includes(p) && !seen.has(p) && seen.add(p));
  for (const side of ['left', 'right']) for (const p of d[side]) if (!seen.has(p)) { l[side].push(p); seen.add(p); }
  if (NARROW.matches) l.open = { left: false, right: false };
  return l;
}

/**
 * panes: { id: { title, icon, body, actions? } } where body and actions are elements.
 * onChange(layout) runs after every change.
 */
export function createPanes(panes, onChange) {
  const ids = Object.keys(panes);
  const L = loadLayout(ids);
  const sides = {};
  const els = {};
  let drag = null;

  const persist = () => { try { localStorage.setItem(KEY, JSON.stringify(L)); } catch { /* ignore */ } };
  const sideOf = (id) => (L.left.includes(id) ? 'left' : 'right');
  const el = (tag, cls, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; return e; };

  // One element per pane, moved between the sidebars.
  for (const id of ids) {
    const p = panes[id];
    const section = el('section', 'pane');
    section.dataset.pane = id;
    section.setAttribute('aria-label', p.title);
    const head = el('div', 'pane-head');
    head.draggable = true;
    const grip = el('span', 'grip', ICONS.grip);
    grip.title = 'Drag to move this pane';
    const toggle = el('button', 'pane-toggle', `<span class="chev">${ICONS.chevron}</span><span class="pane-title"></span>`);
    toggle.querySelector('.pane-title').textContent = p.title;
    toggle.onclick = () => fold(id);
    const menu = el('button', 'pane-menu icon', ICONS.more);
    menu.setAttribute('aria-label', `${p.title} pane options`);
    menu.setAttribute('aria-haspopup', 'menu');
    menu.onclick = (e) => { e.stopPropagation(); paneMenu(id, menu); };
    head.append(grip, toggle, ...(p.actions ? [p.actions] : []), menu);
    const body = el('div', 'pane-body');
    body.append(p.body);
    section.append(head, body);
    els[id] = { section, toggle };

    head.addEventListener('dragstart', (e) => {
      if (e.target.closest('input, textarea')) { e.preventDefault(); return; }
      drag = id;
      e.dataTransfer.effectAllowed = 'move';
      e.dataTransfer.setData('text/x-cas-pane', id);
      requestAnimationFrame(() => { section.classList.add('dragging'); document.body.classList.add('pane-dragging'); });
    });
    head.addEventListener('dragend', endDrag);
  }

  for (const side of ['left', 'right']) {
    const aside = document.getElementById(`sidebar-${side}`);
    const list = aside.querySelector('.panes');
    const strip = document.getElementById(`strip-${side}`);
    const line = el('div', 'drop-line');
    const dock = el('div', `dock-target ${side}`, `<span>Dock ${side}</span>`);
    document.body.append(dock);
    sides[side] = { aside, list, strip, line, dock };
    aside.querySelector('.sidebar-collapse').onclick = () => setOpen(side, false);

    // Reorder within a sidebar, or bring a pane over from the other one.
    list.addEventListener('dragover', (e) => {
      if (!drag) return;
      e.preventDefault();
      const at = dropIndex(side, e.clientY);
      const kids = [...list.querySelectorAll(':scope > .pane:not(.dragging)')];
      if (kids[at]) list.insertBefore(line, kids[at]); else list.append(line);
    });
    list.addEventListener('dragleave', (e) => { if (!list.contains(e.relatedTarget)) line.remove(); });
    list.addEventListener('drop', (e) => {
      if (!drag) return;
      e.preventDefault();
      move(drag, side, dropIndex(side, e.clientY));
    });
    for (const t of ['dragover', 'drop']) dock.addEventListener(t, (e) => {
      if (!drag) return;
      e.preventDefault();
      dock.classList.add('over');
      if (t === 'drop') { move(drag, side, L[side].length); setOpen(side, true); }
    });
    dock.addEventListener('dragleave', () => dock.classList.remove('over'));

    // Resize by dragging the inner edge; double-click resets the width.
    const grip = aside.querySelector('.resizer');
    grip.addEventListener('pointerdown', (e) => {
      e.preventDefault();
      grip.setPointerCapture(e.pointerId);
      const r = aside.getBoundingClientRect();
      const onMove = (ev) => {
        const w = side === 'left' ? ev.clientX - r.left : r.right - ev.clientX;
        L.width[side] = Math.round(Math.max(200, Math.min(560, w)));
        aside.style.setProperty('--w', `${L.width[side]}px`);
      };
      const onUp = () => { grip.removeEventListener('pointermove', onMove); persist(); onChange(L); };
      grip.addEventListener('pointermove', onMove);
      grip.addEventListener('pointerup', onUp, { once: true });
    });
    grip.addEventListener('dblclick', () => { L.width[side] = WIDTH[side]; render(); });
  }

  const scrim = el('div', 'scrim');
  scrim.onclick = () => { L.open.left = L.open.right = false; render(); };
  document.body.append(scrim);

  function dropIndex(side, y) {
    const kids = [...sides[side].list.querySelectorAll(':scope > .pane:not(.dragging)')];
    const k = kids.findIndex((c) => { const r = c.getBoundingClientRect(); return y < r.top + r.height / 2; });
    return k < 0 ? kids.length : k;
  }

  function endDrag() {
    drag = null;
    document.body.classList.remove('pane-dragging');
    for (const s of Object.values(sides)) { s.line.remove(); s.dock.classList.remove('over'); }
    for (const { section } of Object.values(els)) section.classList.remove('dragging');
  }

  function move(id, side, index) {
    const from = sideOf(id);
    const arr = L[from];
    const old = arr.indexOf(id);
    arr.splice(old, 1);
    if (from === side && old < index) index--;
    L[side].splice(Math.max(0, Math.min(index, L[side].length)), 0, id);
    endDrag();
    render();
  }

  function fold(id, folded = !L.folded.includes(id)) {
    L.folded = L.folded.filter((p) => p !== id);
    if (folded) L.folded.push(id);
    render();
  }

  function setOpen(side, open) {
    L.open[side] = open;
    if (open) L.focus = false;
    // On a narrow screen a sidebar is a drawer, and one at a time is enough.
    if (open && NARROW.matches) L.open[side === 'left' ? 'right' : 'left'] = false;
    render();
  }

  function paneMenu(id, anchor) {
    const side = sideOf(id), i = L[side].indexOf(id), other = side === 'left' ? 'right' : 'left';
    popMenu(anchor, [
      { label: L.folded.includes(id) ? 'Expand' : 'Collapse', run: () => fold(id) },
      { label: 'Move up', disabled: i === 0, run: () => move(id, side, i - 1) },
      { label: 'Move down', disabled: i === L[side].length - 1, run: () => move(id, side, i + 2) },
      { label: `Move to the ${other} sidebar`, run: () => { move(id, other, L[other].length); setOpen(other, true); } },
    ]);
  }

  function render() {
    document.body.classList.toggle('focus-mode', L.focus);
    for (const side of ['left', 'right']) {
      const s = sides[side];
      const has = L[side].length > 0;
      const open = has && L.open[side] && !L.focus;
      document.body.classList.toggle(`${side}-open`, open);
      document.body.classList.toggle(`${side}-empty`, !has);
      s.aside.hidden = !open;
      s.aside.style.setProperty('--w', `${L.width[side]}px`);
      s.list.replaceChildren(...L[side].map((id) => els[id].section));
      // The strip: a button to open the sidebar, then one per pane.
      s.strip.hidden = open || !has || L.focus;
      const openBtn = el('button', 'icon strip-open', side === 'left' ? ICONS.sidebarLeft : ICONS.sidebarRight);
      openBtn.setAttribute('aria-label', `Show the ${side} sidebar`);
      openBtn.title = `Show the ${side} sidebar (${side === 'left' ? 'Ctrl+B' : 'Ctrl+Alt+B'})`;
      openBtn.onclick = () => setOpen(side, true);
      s.strip.replaceChildren(openBtn, el('span', 'strip-sep'), ...L[side].map((id) => {
        const b = el('button', 'icon', panes[id].icon);
        b.setAttribute('aria-label', panes[id].title);
        b.title = panes[id].title;
        b.onclick = () => show(id);
        return b;
      }));
    }
    for (const id of ids) {
      const f = L.folded.includes(id);
      els[id].section.classList.toggle('folded', f);
      els[id].toggle.setAttribute('aria-expanded', String(!f));
    }
    scrim.classList.toggle('on', NARROW.matches && (document.body.classList.contains('left-open') || document.body.classList.contains('right-open')));
    persist();
    onChange(L);
  }

  /** Opens the pane: its sidebar, unfolded, scrolled into view. */
  function show(id) {
    L.folded = L.folded.filter((p) => p !== id);
    setOpen(sideOf(id), true);
    els[id].section.scrollIntoView({ block: 'nearest' });
  }

  NARROW.addEventListener('change', () => { if (NARROW.matches) { L.open.left = L.open.right = false; } render(); });
  render();

  return {
    layout: L,
    show,
    fold,
    isVisible: (id) => !L.focus && L.open[sideOf(id)] && !L.folded.includes(id),
    toggle: (side) => setOpen(side, !(L.open[side] && !L.focus)),
    toggleFocus: () => { L.focus = !L.focus; render(); },
    preset(name) {
      const p = PRESETS[name];
      if (p.focus) { L.focus = true; render(); return; }
      L.left = [...p.left]; L.right = [...p.right];
      L.open = { ...p.open };
      if (NARROW.matches) L.open.left = false;
      L.focus = false;
      L.folded = [];
      render();
    },
    reset() { Object.assign(L, DEFAULT()); render(); },
  };
}

// A small popup menu under an anchor; Escape or a click elsewhere closes it.
let openMenu = null;
export function popMenu(anchor, items, { align = 'right' } = {}) {
  closeMenu();
  const menu = document.createElement('div');
  menu.className = 'menu';
  menu.setAttribute('role', 'menu');
  for (const it of items) {
    if (it === '-') { menu.append(Object.assign(document.createElement('div'), { className: 'menu-sep' })); continue; }
    const b = document.createElement('button');
    b.setAttribute('role', it.checked != null ? 'menuitemradio' : 'menuitem');
    if (it.checked != null) b.setAttribute('aria-checked', String(it.checked));
    if (it.id) b.id = it.id;
    b.className = it.danger ? 'danger' : '';
    b.disabled = !!it.disabled;
    const label = document.createElement('span');
    label.className = 'menu-label';
    label.textContent = it.label;
    b.append(label);
    if (it.desc) { const d = document.createElement('span'); d.className = 'menu-desc'; d.textContent = it.desc; label.append(d); }
    if (it.kbd) { const k = document.createElement('kbd'); k.textContent = it.kbd; b.append(k); }
    if (it.checked) b.insertAdjacentHTML('beforeend', '<svg class="check" width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" aria-hidden="true"><path d="m5 12 5 5 9-10"/></svg>');
    b.onclick = () => { closeMenu(); it.run(); };
    menu.append(b);
  }
  document.body.append(menu);
  const r = anchor.getBoundingClientRect();
  const left = align === 'right' ? r.right - menu.offsetWidth : r.left;
  menu.style.left = `${Math.max(8, Math.min(left, innerWidth - menu.offsetWidth - 8)) + scrollX}px`;
  menu.style.top = `${r.bottom + 6 + scrollY}px`;
  anchor.setAttribute('aria-expanded', 'true');
  openMenu = { menu, anchor };
  menu.querySelector('button:not(:disabled)')?.focus();
  menu.addEventListener('keydown', (e) => {
    const bs = [...menu.querySelectorAll('button:not(:disabled)')];
    const i = bs.indexOf(document.activeElement);
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); bs[(i + (e.key === 'ArrowDown' ? 1 : -1) + bs.length) % bs.length].focus(); }
    if (e.key === 'Escape') { e.preventDefault(); closeMenu(); anchor.focus(); }
    if (e.key === 'Tab') closeMenu();
  });
}
export function closeMenu() {
  if (!openMenu) return;
  openMenu.anchor.setAttribute('aria-expanded', 'false');
  openMenu.menu.remove();
  openMenu = null;
}
document.addEventListener('pointerdown', (e) => { if (openMenu && !openMenu.menu.contains(e.target) && !openMenu.anchor.contains(e.target)) closeMenu(); });
window.addEventListener('resize', closeMenu);
