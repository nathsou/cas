// The notebook library in localStorage: an index of every notebook (title,
// dates, a preview line), the tabs that are open, and one entry per notebook
// with its cells. A notebook saved by an older version (one notebook only)
// becomes the first entry of the library.

const INDEX_KEY = 'cas-library-v2';
const DOC_KEY = (id) => `cas-nb-${id}`;
const LEGACY_KEY = 'cas-notebook-v1';

const read = (key) => { try { return JSON.parse(localStorage.getItem(key)); } catch { return null; } };
const write = (key, value) => { try { localStorage.setItem(key, JSON.stringify(value)); return true; } catch { return false; } };

export const newId = () => Date.now().toString(36) + Math.random().toString(36).slice(2, 7);

/** A short description of a notebook for its library card. */
export function summarize(doc) {
  const cells = doc.cells || [];
  const code = cells.find((c) => c.type === 'code' && c.src.trim() && !c.src.trim().startsWith('#'));
  const text = cells.find((c) => c.type === 'text' && c.src.trim());
  return {
    ncells: cells.length,
    preview: code ? code.src.trim().split('\n').find((l) => l.trim() && !l.trim().startsWith('#')) ?? '' : '',
    blurb: text ? text.src.replace(/^#+\s*/gm, '').replace(/[*`$]/g, '').split('\n').find((l) => l.trim()) ?? '' : '',
  };
}

export class Library {
  constructor(onExternalChange = () => {}) {
    this.index = read(INDEX_KEY);
    if (!this.index || !Array.isArray(this.index.notebooks)) {
      this.index = { notebooks: [], open: [], active: null };
      const legacy = read(LEGACY_KEY);
      if (legacy && Array.isArray(legacy.cells) && legacy.cells.length) {
        const id = this.create('My notebook', legacy);
        this.index.open = [id];
        this.index.active = id;
      }
      this.flush();
    }
    // Drop tabs whose notebook is gone.
    this.index.open = this.index.open.filter((id) => this.meta(id));
    if (!this.index.open.includes(this.index.active)) this.index.active = this.index.open[0] ?? null;
    // Another browser tab of the notebook changed the library.
    addEventListener('storage', (e) => {
      if (e.key !== INDEX_KEY) return;
      const fresh = read(INDEX_KEY);
      if (fresh?.notebooks) { this.index = { ...fresh, open: this.index.open, active: this.index.active }; onExternalChange(); }
    });
  }
  /** Applies a change to the index as stored now, so that two browser tabs
   *  of the notebook do not undo each other's changes. */
  update(fn) {
    const stored = read(INDEX_KEY);
    if (stored?.notebooks) this.index = { ...stored, open: this.index.open, active: this.index.active };
    fn(this.index);
    this.flush();
  }
  get all() { return [...this.index.notebooks].sort((a, b) => b.updated - a.updated); }
  meta(id) { return this.index.notebooks.find((n) => n.id === id); }
  doc(id) { return read(DOC_KEY(id)) || { cells: [] }; }
  flush() { write(INDEX_KEY, this.index); }

  create(title, doc = { cells: [] }, extra = {}) {
    const id = newId();
    const now = Date.now();
    write(DOC_KEY(id), { cells: doc.cells || [] });
    this.update((ix) => ix.notebooks.push({ id, title, created: now, updated: now, ...summarize(doc), ...extra }));
    return id;
  }
  /** Saves a notebook's cells; returns false when storage is full. */
  save(id, doc) {
    if (!this.meta(id)) return false;
    const ok = write(DOC_KEY(id), { cells: doc.cells });
    this.update(() => { const m = this.meta(id); if (m) Object.assign(m, summarize(doc), { updated: Date.now() }); });
    return ok;
  }
  rename(id, title) {
    this.update(() => { const m = this.meta(id); if (m) m.title = title; });
  }
  remove(id) {
    const m = this.meta(id);
    if (!m) return null;
    const doc = this.doc(id);
    this.update((ix) => {
      ix.notebooks = ix.notebooks.filter((n) => n.id !== id);
      ix.open = ix.open.filter((x) => x !== id);
      if (ix.active === id) ix.active = ix.open[0] ?? null;
    });
    try { localStorage.removeItem(DOC_KEY(id)); } catch { /* ignore */ }
    return { meta: m, doc };
  }
  /** Puts back a notebook returned by remove() (for Undo). */
  restore({ meta, doc }) {
    write(DOC_KEY(meta.id), doc);
    this.update((ix) => { if (!ix.notebooks.some((n) => n.id === meta.id)) ix.notebooks.push(meta); });
  }
  setOpen(open, active) {
    this.update((ix) => { ix.open = open; ix.active = active; });
  }
  /** "Untitled", "Untitled 2", … : the first title no notebook uses. */
  freshTitle(base = 'Untitled') {
    const used = new Set(this.index.notebooks.map((n) => n.title));
    if (!used.has(base)) return base;
    let k = 2;
    while (used.has(`${base} ${k}`)) k++;
    return `${base} ${k}`;
  }
}

export function timeAgo(t) {
  const s = (Date.now() - t) / 1000;
  if (s < 45) return 'just now';
  if (s < 3600) return `${Math.round(s / 60)} min ago`;
  if (s < 86400) return `${Math.round(s / 3600)} h ago`;
  const d = new Date(t);
  if (s < 6 * 86400) return d.toLocaleDateString(undefined, { weekday: 'long' });
  return d.toLocaleDateString(undefined, { month: 'short', day: 'numeric', year: s > 300 * 86400 ? 'numeric' : undefined });
}
