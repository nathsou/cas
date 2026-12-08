// A small LaTeX to MathML converter for the formulas of the reference
// manual ($…$ in web/reference/*.md). It covers the commands the manual
// uses: fractions, roots, scripts, big operators, fences, matrices, named
// functions, Greek letters and the usual relations. Unknown commands are
// shown as their name.

const GREEK = {
  alpha: 'α', beta: 'β', gamma: 'γ', delta: 'δ', epsilon: 'ε', zeta: 'ζ', eta: 'η', theta: 'θ',
  iota: 'ι', kappa: 'κ', lambda: 'λ', mu: 'μ', nu: 'ν', xi: 'ξ', pi: 'π', rho: 'ρ', sigma: 'σ',
  tau: 'τ', phi: 'ϕ', varphi: 'φ', chi: 'χ', psi: 'ψ', omega: 'ω', Gamma: 'Γ', Delta: 'Δ',
  Theta: 'Θ', Lambda: 'Λ', Pi: 'Π', Sigma: 'Σ', Phi: 'Φ', Psi: 'Ψ', Omega: 'Ω',
};
const IDENT = { infty: '∞', partial: '∂', ell: 'ℓ', emptyset: '∅' };
const OPS = {
  pm: '±', mp: '∓', times: '×', cdot: '⋅', div: '÷', le: '≤', leq: '≤', ge: '≥', geq: '≥', ne: '≠', neq: '≠',
  equiv: '≡', approx: '≈', sim: '∼', mid: '∣', in: '∈', notin: '∉', subset: '⊂', setminus: '∖', to: '→',
  mapsto: '↦', rightarrow: '→', Rightarrow: '⇒', iff: '⇔', ldots: '…', dots: '…', cdots: '⋯', ddots: '⋱', vdots: '⋮', nmid: '∤',
  lfloor: '⌊', rfloor: '⌋', lceil: '⌈', rceil: '⌉', langle: '⟨', rangle: '⟩', circ: '∘', cup: '∪', cap: '∩',
  forall: '∀', exists: '∃', neg: '¬', land: '∧', lor: '∨', '{': '{', '}': '}', '|': '‖', '#': '#',
};
const NOT = { equiv: '≢', mid: '∤', in: '∉', '=': '≠', sim: '≁' };
const BIG = { sum: '∑', prod: '∏', int: '∫', oint: '∮', iint: '∬', bigcup: '⋃', bigcap: '⋂' };
const NAMED = new Set([
  'sin', 'cos', 'tan', 'cot', 'sec', 'csc', 'sinh', 'cosh', 'tanh', 'coth', 'arcsin', 'arccos', 'arctan',
  'log', 'ln', 'exp', 'det', 'gcd', 'deg', 'arg', 'lim', 'max', 'min', 'sup', 'inf', 'dim', 'ker', 'Pr',
]);
const BB = { R: 'ℝ', C: 'ℂ', Q: 'ℚ', Z: 'ℤ', N: 'ℕ', P: 'ℙ' };

const esc = (s) => s.replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);
const mo = (s, attrs = '') => `<mo${attrs}>${esc(s)}</mo>`;
const mi = (s, variant) => `<mi${variant ? ` mathvariant="${variant}"` : ''}>${esc(s)}</mi>`;
const row = (xs) => (xs.length === 1 ? xs[0] : `<mrow>${xs.join('')}</mrow>`);

class Parser {
  constructor(src) { this.s = src; this.i = 0; }
  peek() { return this.s[this.i]; }
  skipSpace() { while (this.i < this.s.length && /\s/.test(this.s[this.i])) this.i++; }
  command() {
    // After a backslash: a run of letters, or one symbol.
    const m = /^[a-zA-Z]+/.exec(this.s.slice(this.i));
    const name = m ? m[0] : this.s[this.i];
    this.i += name.length;
    return name;
  }
  // A {group} or a single token, as raw text (for \operatorname, \text …).
  rawArg() {
    this.skipSpace();
    if (this.peek() !== '{') return this.s[this.i++] ?? '';
    let depth = 0;
    const start = ++this.i;
    while (this.i < this.s.length) {
      const c = this.s[this.i++];
      if (c === '{') depth++;
      else if (c === '}') { if (depth-- === 0) break; }
    }
    return this.s.slice(start, this.i - 1);
  }
  // A {group} or a single atom, as MathML.
  arg() {
    this.skipSpace();
    if (this.peek() === '{') { this.i++; const r = this.list('}'); this.i++; return row(r); }
    // A digit argument is one digit: \frac13 is 1/3.
    if (/[0-9]/.test(this.peek() ?? '')) return `<mn>${this.s[this.i++]}</mn>`;
    return this.atom() ?? '<mrow></mrow>';
  }
  // Atoms with their scripts, up to a closing character or command.
  list(close) {
    const out = [];
    for (;;) {
      this.skipSpace();
      if (this.i >= this.s.length) break;
      const c = this.peek();
      if (c === close || c === '&') break;
      if (c === '\\' && /^\\(right|end)\b|^\\\\/.test(this.s.slice(this.i))) break;
      const a = this.atom();
      if (a != null) out.push(this.scripts(a));
    }
    return out;
  }
  scripts(base) {
    let sub = null, sup = null;
    // Primes follow the base: the prime characters are already raised.
    let primes = '';
    while (this.peek() === "'") { this.i++; primes += '′'; }
    if (primes) base = `<mrow>${base}<mo lspace="0" rspace="0">${primes}</mo></mrow>`;
    for (;;) {
      this.skipSpace();
      const c = this.peek();
      if (c === '_' && sub == null) { this.i++; sub = this.arg(); }
      else if (c === '^' && sup == null) { this.i++; sup = this.arg(); }
      else break;
    }
    const under = /data-limits/.test(base);
    if (sub != null && sup != null) return under ? `<munderover>${base}${sub}${sup}</munderover>` : `<msubsup>${base}${sub}${sup}</msubsup>`;
    if (sub != null) return under ? `<munder>${base}${sub}</munder>` : `<msub>${base}${sub}</msub>`;
    if (sup != null) return `<msup>${base}${sup}</msup>`;
    return base;
  }
  atom() {
    const c = this.s[this.i++];
    if (c === '{') { const r = this.list('}'); this.i++; return row(r); }
    if (/[0-9.]/.test(c)) {
      let n = c;
      while (/[0-9.]/.test(this.peek() ?? '') && !(this.peek() === '.' && !/[0-9]/.test(this.s[this.i + 1] ?? ''))) n += this.s[this.i++];
      return n === '.' ? mo('.') : `<mn>${n}</mn>`;
    }
    if (/[a-zA-Z]/.test(c)) return mi(c);
    if (c === '\\') return this.cmd(this.command());
    if (c === '-') return mo('−');
    if (c === '~') return '<mspace width=".25em"></mspace>';
    if (c === '|') return mo(c, ' stretchy="false" lspace="0" rspace="0"');
    return mo(c, c === '(' || c === ')' || c === '[' || c === ']' ? ' stretchy="false"' : '');
  }
  cmd(name) {
    if (name in GREEK) return mi(GREEK[name], /^[A-Z]/.test(name) ? 'normal' : undefined);
    if (name in IDENT) return mi(IDENT[name]);
    if (name in OPS) return mo(OPS[name], /floor|ceil|angle/.test(name) ? ' stretchy="false"' : '');
    if (name in BIG) return `<mo largeop="true" movablelimits="false">${BIG[name]}</mo>`;
    if (NAMED.has(name)) {
      const t = mi(name, 'normal');
      if (name === 'lim' || name === 'max' || name === 'min') return t.replace('<mi', '<mi data-limits=""');
      // \sin^2 x: the name alone is the base of the script.
      if (/^\s*[_^]/.test(this.s.slice(this.i))) return t;
      // \cos x: browsers add no space after the function name by themselves.
      const bare = /^\s*[a-zA-Z0-9\\]/.test(this.s.slice(this.i)) && !/^\s*\\left/.test(this.s.slice(this.i));
      return t + mo('⁡') + (bare ? '<mspace width=".17em"></mspace>' : '');
    }
    switch (name) {
      case ',': return '<mspace width=".17em"></mspace>';
      case ' ': case ';': return '<mspace width=".25em"></mspace>';
      case 'quad': return '<mspace width="1em"></mspace>';
      case 'qquad': return '<mspace width="2em"></mspace>';
      case '\\': return '';
      case 'not': {
        this.skipSpace();
        const next = this.peek() === '\\' ? (this.i++, this.command()) : this.s[this.i++];
        return mo(NOT[next] ?? next);
      }
      case 'frac': case 'tfrac': { const a = this.arg(); const b = this.arg(); return `<mfrac>${a}${b}</mfrac>`; }
      case 'dfrac': case 'cfrac': {
        // Full-size parts, so that continued fractions stay legible.
        const d = (x) => `<mstyle displaystyle="true" scriptlevel="0">${x}</mstyle>`;
        const a = this.arg(); const b = this.arg();
        return `<mfrac>${d(a)}${d(b)}</mfrac>`;
      }
      case 'binom': { const a = this.arg(); const b = this.arg(); return `<mrow>${mo('(')}<mfrac linethickness="0">${a}${b}</mfrac>${mo(')')}</mrow>`; }
      case 'sqrt': {
        this.skipSpace();
        if (this.peek() === '[') {
          this.i++;
          const idx = row(this.list(']')); this.i++;
          return `<mroot>${this.arg()}${idx}</mroot>`;
        }
        return `<msqrt>${this.arg()}</msqrt>`;
      }
      case 'operatorname': case 'mathrm': return mi(this.rawArg(), 'normal') + (name === 'operatorname' ? mo('⁡') : '');
      case 'mathsf': return mi(this.rawArg(), 'sans-serif');
      case 'mathit': return mi(this.rawArg(), 'italic');
      case 'mathbf': return mi(this.rawArg(), 'bold');
      case 'mathbb': { const t = this.rawArg(); return mi([...t].map((ch) => BB[ch] ?? ch).join('')); }
      case 'text': return `<mtext>${esc(this.rawArg())}</mtext>`;
      case 'bar': case 'overline': return `<mover accent="true">${this.arg()}${mo('¯')}</mover>`;
      case 'hat': return `<mover accent="true">${this.arg()}${mo('^')}</mover>`;
      case 'pmod': return `<mspace width=".5em"></mspace>${mo('(')}${mi('mod', 'normal')}<mspace width=".3em"></mspace>${this.arg()}${mo(')')}`;
      case 'bmod': return mo('mod', ' lspace=".3em" rspace=".3em"');
      case 'left': case 'right': case 'big': case 'Big': case 'bigl': case 'bigr': {
        this.skipSpace();
        let d = this.s[this.i++];
        if (d === '\\') d = this.command();
        const sym = d === '.' ? '' : OPS[d] ?? d;
        if (name !== 'left') return sym ? mo(sym) : '';
        const body = this.list(null);
        let close = '';
        if (this.s.startsWith('\\right', this.i)) { this.i += 6; close = this.cmd('right'); }
        return `<mrow>${sym ? mo(sym) : ''}${body.join('')}${close}</mrow>`;
      }
      case 'begin': {
        const env = this.rawArg();
        const rows = [[]];
        for (;;) {
          const cell = this.list(null);
          rows[rows.length - 1].push(row(cell));
          if (this.peek() === '&') { this.i++; continue; }
          if (this.s.startsWith('\\\\', this.i)) { this.i += 2; rows.push([]); continue; }
          if (this.s.startsWith('\\end', this.i)) { this.i += 4; this.rawArg(); }
          break;
        }
        const table = `<mtable>${rows.map((r) => `<mtr>${r.map((x) => `<mtd>${x}</mtd>`).join('')}</mtr>`).join('')}</mtable>`;
        // Matrix fences are drawn by the style sheet (no math font needed).
        if (/^[pbv]matrix$/.test(env)) return `<mrow class="${env}">${table}</mrow>`;
        return `<mrow>${env === 'cases' ? mo('{') : ''}${table}</mrow>`;
      }
      default: return mi(name, 'normal');
    }
  }
}

/** Whether a formula of a text cell is better drawn by the kernel: it is
 *  in the input language, with a named function call (sqrt(x)), a division
 *  or a product to typeset, and has nothing of LaTeX. Plain formulas such as
 *  x + h or f'(x) are drawn as written. */
export const kernelFormula = (src) => !/[\\_{}']/.test(src) && /[a-zA-Z]{2,}\(|[/*]/.test(src);

/** MathML for the LaTeX formula `src`; `display` for a block formula. */
export function texToMathML(src, display = false) {
  try {
    const body = row(new Parser(src).list(null));
    return `<math${display ? ' display="block"' : ''}>${body.replace(/ data-limits=""/g, '')}</math>`;
  } catch {
    return `<code>${esc(src)}</code>`;
  }
}
