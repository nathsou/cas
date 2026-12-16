// Assumptions about symbols and a sign oracle that reasons from them.
//
// An assumption bounds a symbol (x > 0, x <= 1), says it is not zero
// (x != 0), or places it in a set (n in Integers, z in Complex). The sign
// oracle combines these through sums, products, powers and the monotone
// functions, and the conditional rewrites below fire only when it can show
// their condition.

///|
using @expr {type Expr}

///|
/// What is known about one symbol.
pub(all) struct VarInfo {
  mut lo : @num.Rational?
  mut lo_strict : Bool
  mut hi : @num.Rational?
  mut hi_strict : Bool
  mut integer : Bool
  mut nonzero : Bool
  mut complex : Bool
}

///|
fn VarInfo::new() -> VarInfo {
  {
    lo: None,
    lo_strict: false,
    hi: None,
    hi_strict: false,
    integer: false,
    nonzero: false,
    complex: false,
  }
}

///|
fn VarInfo::copy(self : VarInfo) -> VarInfo {
  { ..self, }
}

///|
/// The facts assumed in a cell, and what they say about each symbol.
pub struct Assumptions {
  facts : Array[Expr]
  vars : Map[String, VarInfo]
  // The symbols whose facts were consulted by a rewrite that fired, so
  // that a verdict can say which assumptions it relied on.
  used : Array[String]
}

///|
pub fn Assumptions::new() -> Assumptions {
  { facts: [], vars: Map([]), used: [], }
}

///|
pub fn Assumptions::copy(self : Assumptions) -> Assumptions {
  let vars : Map[String, VarInfo] = Map([])
  for k, v in self.vars {
    vars[k] = v.copy()
  }
  { facts: self.facts.copy(), vars, used: [], }
}

///|
pub fn Assumptions::is_empty(self : Assumptions) -> Bool {
  self.facts.is_empty()
}

///|
/// The facts that mention one of the symbols in `names`.
pub fn Assumptions::facts_about(
  self : Assumptions,
  names : Array[String],
) -> Array[Expr] {
  self.facts.filter(f => {
    @expr.free_symbols(f).iter().any(s => names.contains(s))
  })
}

///|
fn Assumptions::info(self : Assumptions, x : String) -> VarInfo {
  match self.vars.get(x) {
    Some(v) => v
    None => {
      let v = VarInfo::new()
      self.vars[x] = v
      v
    }
  }
}

///|
/// Whether the symbol was assumed complex: sampled from the plane, and
/// left out of the real-only rewrites.
pub fn Assumptions::is_complex(self : Assumptions, x : String) -> Bool {
  match self.vars.get(x) {
    Some(v) => v.complex
    None => false
  }
}

///|
pub fn Assumptions::is_integer_var(self : Assumptions, x : String) -> Bool {
  match self.vars.get(x) {
    Some(v) => v.integer
    None => false
  }
}

///|
/// The bounds of a symbol: (lo, lo strict, hi, hi strict).
pub fn Assumptions::bounds(
  self : Assumptions,
  x : String,
) -> (@num.Rational?, Bool, @num.Rational?, Bool, Bool) {
  match self.vars.get(x) {
    Some(v) => (v.lo, v.lo_strict, v.hi, v.hi_strict, v.nonzero)
    None => (None, false, None, false, false)
  }
}

///|
fn set_lower(v : VarInfo, c : @num.Rational, strict : Bool) -> Unit {
  match v.lo {
    Some(l) if l > c || (l == c && v.lo_strict) => ()
    _ => {
      v.lo = Some(c)
      v.lo_strict = strict
    }
  }
}

///|
fn set_upper(v : VarInfo, c : @num.Rational, strict : Bool) -> Unit {
  match v.hi {
    Some(h) if h < c || (h == c && v.hi_strict) => ()
    _ => {
      v.hi = Some(c)
      v.hi_strict = strict
    }
  }
}

///|
fn flip(op : String) -> String {
  match op {
    "<" => ">"
    "<=" => ">="
    ">" => "<"
    ">=" => "<="
    _ => op
  }
}

///|
/// Adds a fact. Returns an error message when the fact is not of a form
/// the checker can use: a bound on one symbol (x > 0, 1 <= x, x != 0) or
/// membership of a set (n in Integers, x in Reals, z in Complex).
pub fn Assumptions::add(self : Assumptions, fact : Expr) -> String? {
  match fact {
    Rel(op, Sym(x), c) if c.as_rational() is Some(r) =>
      self.add_bound(fact, x, op, r)
    Rel(op, c, Sym(x)) if c.as_rational() is Some(r) =>
      self.add_bound(fact, x, flip(op), r)
    Fn("member", [Sym(x), Sym(set)]) => {
      let v = self.info(x)
      match set {
        "Integers" | "ZZ" | "Z" => v.integer = true
        "Naturals" | "NN" | "N" => {
          v.integer = true
          set_lower(v, @num.Rational::zero(), false)
        }
        "Reals" | "RR" | "R" | "Rationals" | "QQ" => v.complex = false
        "Complex" | "Complexes" | "CC" | "C" => v.complex = true
        _ =>
          return Some(
            "assume: unknown set \{set}; use Integers, Naturals, Reals or Complex",
          )
      }
      self.facts.push(fact)
      None
    }
    _ =>
      Some(
        "assume: cannot use \{@expr.to_text(fact)}; write a bound on one symbol (x > 0, x != 0) or a set (n in Integers)",
      )
  }
}

///|
fn Assumptions::add_bound(
  self : Assumptions,
  fact : Expr,
  x : String,
  op : String,
  r : @num.Rational,
) -> String? {
  let v = self.info(x)
  match op {
    ">" => set_lower(v, r, true)
    ">=" => set_lower(v, r, false)
    "<" => set_upper(v, r, true)
    "<=" => set_upper(v, r, false)
    "=" => {
      set_lower(v, r, false)
      set_upper(v, r, false)
    }
    "!=" if r.is_zero() => v.nonzero = true
    _ => return Some("assume: cannot use \{@expr.to_text(fact)}")
  }
  self.facts.push(fact)
  None
}

///|
/// The sign of a real quantity, as far as it is known.
#derive(Eq, Debug)
pub(all) enum Sign {
  Pos
  Neg
  Zero
  NonNeg
  NonPos
  NonZero
  Unknown
}

///|
fn Sign::nonneg(self : Sign) -> Bool {
  self is (Pos | Zero | NonNeg)
}

///|
fn Sign::nonpos(self : Sign) -> Bool {
  self is (Neg | Zero | NonPos)
}

///|
fn Sign::nonzero(self : Sign) -> Bool {
  self is (Pos | Neg | NonZero)
}

///|
fn sign_of_rational(r : @num.Rational) -> Sign {
  match r.sign() {
    0 => Zero
    s if s > 0 => Pos
    _ => Neg
  }
}

///|
fn sign_mul(a : Sign, b : Sign) -> Sign {
  match (a, b) {
    (Zero, _) | (_, Zero) => Zero
    (Unknown, _) | (_, Unknown) => Unknown
    (NonZero, s) | (s, NonZero) => if s.nonzero() { NonZero } else { Unknown }
    _ => {
      let neg = (a.nonpos() && !a.nonneg()) != (b.nonpos() && !b.nonneg())
      let strict = a.nonzero() && b.nonzero()
      match (neg, strict) {
        (false, true) => Pos
        (true, true) => Neg
        (false, false) => NonNeg
        (true, false) => NonPos
      }
    }
  }
}

///|
fn sign_add(a : Sign, b : Sign) -> Sign {
  match (a, b) {
    (Zero, s) | (s, Zero) => s
    (Pos, Pos) | (Pos, NonNeg) | (NonNeg, Pos) => Pos
    (NonNeg, NonNeg) => NonNeg
    (Neg, Neg) | (Neg, NonPos) | (NonPos, Neg) => Neg
    (NonPos, NonPos) => NonPos
    _ => Unknown
  }
}

///|
/// The sign of a symbol from its bounds.
fn Assumptions::sign_of_var(self : Assumptions, x : String) -> Sign {
  guard self.vars.get(x) is Some(v) && !v.complex else { return Unknown }
  let zero = @num.Rational::zero()
  let lower = match v.lo {
    Some(l) if l > zero || (l == zero && v.lo_strict) => Pos
    Some(l) if l == zero => if v.nonzero { Pos } else { NonNeg }
    _ => Unknown
  }
  let upper = match v.hi {
    Some(h) if h < zero || (h == zero && v.hi_strict) => Neg
    Some(h) if h == zero => if v.nonzero { Neg } else { NonPos }
    _ => Unknown
  }
  let s = match (lower, upper) {
    (NonNeg, NonPos) => Zero
    (Unknown, u) => u
    (l, _) => l
  }
  match s {
    Unknown if v.nonzero => NonZero
    _ => s
  }
}

///|
/// The sign of a real expression, from the assumptions. Symbols are real
/// unless assumed complex; a symbol with no bounds has an unknown sign.
pub fn Assumptions::sign_of(self : Assumptions, e : Expr) -> Sign {
  match e {
    Num(r) => sign_of_rational(r)
    Float(d) => if d > 0.0 { Pos } else if d < 0.0 { Neg } else { Zero }
    Const("pi" | "E" | "euler_gamma" | "oo") => Pos
    Sym(x) => {
      let s = self.sign_of_var(x)
      if s != Unknown && !self.used.contains(x) {
        self.used.push(x)
      }
      s
    }
    Add(ts) => {
      let mut s = Zero
      for t in ts {
        s = sign_add(s, self.sign_of(t))
        if s == Unknown {
          break
        }
      }
      s
    }
    Mul(fs) => {
      let mut s = Pos
      for f in fs {
        s = sign_mul(s, self.sign_of(f))
        if s == Unknown {
          break
        }
      }
      s
    }
    Pow(Const("E"), x) => if self.is_real(x) { Pos } else { Unknown }
    Pow(b, Num(q)) if q.is_integer() => {
      let sb = self.sign_of(b)
      let even = q.num().is_even()
      if q.is_zero() {
        Pos
      } else if even {
        if sb.nonzero() || q.is_neg() {
          Pos
        } else if sb == Zero {
          Zero
        } else {
          NonNeg
        }
      } else if q.is_neg() {
        // Where it is defined, 1/b^k has the sign of b.
        match sb {
          NonNeg => Pos
          NonPos => Neg
          _ => sb
        }
      } else {
        sb
      }
    }
    Pow(b, Num(q)) => {
      // A fractional power is real only for b >= 0.
      let sb = self.sign_of(b)
      match sb {
        Pos => Pos
        NonNeg | Zero => if q.is_neg() { Pos } else { NonNeg }
        _ => Unknown
      }
    }
    Pow(b, _) => if self.sign_of(b) == Pos { Pos } else { Unknown }
    Fn("abs", [x]) => if self.sign_of(x).nonzero() { Pos } else { NonNeg }
    Fn("exp" | "cosh", [x]) => if self.is_real(x) { Pos } else { Unknown }
    Fn("sqrt", [x]) => if self.sign_of(x) == Pos { Pos } else { NonNeg }
    Fn("atan" | "sinh" | "tanh" | "asinh" | "erf", [x]) => self.sign_of(x)
    Fn("factorial", [_]) => Pos
    Fn("log", [x]) =>
      if self.sign_of(x) == Pos {
        match self.sign_of(@expr.sub(x, @expr.one)) {
          Pos => Pos
          Neg => Neg
          Zero => Zero
          NonNeg => NonNeg
          NonPos => NonPos
          _ => Unknown
        }
      } else {
        Unknown
      }
    _ => Unknown
  }
}

///|
/// Whether an expression is real for real values of its symbols: it has no
/// imaginary unit and no symbol assumed complex.
pub fn Assumptions::is_real(self : Assumptions, e : Expr) -> Bool {
  !@expr.has(e, @expr.imag) &&
  @expr.free_symbols(e).iter().all(s => !self.is_complex(s))
}

///|
/// Whether an expression is an integer for every value allowed by the
/// assumptions.
pub fn Assumptions::is_integer(self : Assumptions, e : Expr) -> Bool {
  match e {
    Num(r) => r.is_integer()
    Sym(x) => {
      let r = self.is_integer_var(x)
      if r && !self.used.contains(x) {
        self.used.push(x)
      }
      r
    }
    Add(ts) | Mul(ts) => ts.iter().all(t => self.is_integer(t))
    Pow(b, Num(q)) => q.is_integer() && !q.is_neg() && self.is_integer(b)
    _ => false
  }
}

///|
/// Runs a rewrite that may consult the assumptions, keeping in `used` only
/// the symbols consulted by rewrites that fired.
fn Assumptions::attempt(
  self : Assumptions,
  t : Expr,
  rule : (Expr) -> Expr?,
) -> Expr? {
  let mark = self.used.length()
  match rule(t) {
    Some(r) => Some(r)
    None => {
      while self.used.length() > mark {
        self.used.pop() |> ignore
      }
      None
    }
  }
}

///|
/// The rewrites that hold only under a condition, applied where the
/// assumptions show the condition:
///
///   (b^p)^q = b^(p q)          b >= 0
///   (b^(2k))^q = |b|^(2k q)    b real
///   |b| = b, |b| = -b          b >= 0, b <= 0
///   (a b)^q = a^q b^q          a, b >= 0
///   log(a b) = log a + log b   a, b > 0
///   log(b^r) = r log b         b > 0
///   log(exp(x)) = x            x real
///   sin(n pi) = 0, cos(n pi) = (-1)^n, (-1)^(2n) = 1   n integer
pub fn Assumptions::rewrite(self : Assumptions, e : Expr) -> Expr {
  @expr.transform(e, fn(t) {
    match self.attempt(t, t => self.rule(t)) {
      Some(r) => r
      None => t
    }
  })
}

///|
fn Assumptions::rule(self : Assumptions, t : Expr) -> Expr? {
  match t {
    Pow(Pow(b, Num(p)), Num(q)) if !q.is_integer() => {
      let even = p.is_integer() && p.num().is_even()
      if self.sign_of(b).nonneg() {
        Some(@expr.pow(b, Num(p * q)))
      } else if even && self.is_real(b) {
        Some(@expr.pow(@expr.abs(b), Num(p * q)))
      } else {
        None
      }
    }
    Fn("abs", [b]) =>
      if self.sign_of(b).nonneg() {
        Some(b)
      } else if self.sign_of(b).nonpos() {
        Some(@expr.neg(b))
      } else {
        None
      }
    Pow(Mul(fs), Num(q)) if !q.is_integer() &&
      fs.iter().all(f => self.sign_of(f).nonneg()) =>
      Some(@expr.mul(fs.map(f => @expr.pow(f, Num(q)))))
    Fn("log", [Mul(fs)]) if fs.iter().all(f => self.sign_of(f) == Pos) =>
      Some(@expr.add(fs.map(f => self.rewrite(@expr.log(f)))))
    Fn("log", [Pow(Const("E"), x)]) if self.is_real(x) => Some(x)
    Fn("log", [Pow(b, r)]) if self.sign_of(b) == Pos && self.is_real(r) =>
      Some(@expr.mul([r, self.rewrite(@expr.log(b))]))
    Fn("sin" | "tan", [arg]) if self.is_integer(@expr.div(arg, @expr.pi)) =>
      Some(@expr.zero)
    Fn("cos", [arg]) if self.is_integer(@expr.div(arg, @expr.pi)) =>
      Some(@expr.pow(@expr.minus_one, @expr.div(arg, @expr.pi)))
    Pow(Num(m), k) if m.is_minus_one() && !(k is Num(_)) =>
      if self.is_integer(@expr.div(k, @expr.two)) {
        Some(@expr.one)
      } else if self.is_integer(@expr.div(@expr.sub(k, @expr.one), @expr.two)) {
        Some(@expr.minus_one)
      } else {
        None
      }
    _ => None
  }
}
