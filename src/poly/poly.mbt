// Multivariate polynomials over Q in recursive dense form.
//
// A polynomial is either a rational constant or a dense array of
// coefficients in its main variable `v`; the coefficients are polynomials
// that only involve variables with an index strictly greater than `v`.
// Normal form: no trailing zero coefficients and at least degree 1 in `v`.

///|
#derive(Eq, Hash)
pub(all) enum Poly {
  C(@num.Rational)
  P(Int32, Array[Poly])
}

///|
pub let pzero : Poly = C(@num.Rational::zero())

///|
pub let pone : Poly = C(@num.Rational::one())

///|
pub fn Poly::const_int(i : Int32) -> Poly {
  C(@num.Rational::from_int(i))
}

///|
/// The polynomial consisting of variable `v`.
pub fn Poly::variable(v : Int32) -> Poly {
  P(v, [pzero, pone])
}

///|
pub fn Poly::is_zero(self : Poly) -> Bool {
  self is C(r) && r.is_zero()
}

///|
pub fn Poly::is_one(self : Poly) -> Bool {
  self is C(r) && r.is_one()
}

///|
pub fn Poly::is_const(self : Poly) -> Bool {
  self is C(_)
}

///|
/// Main variable index, or a large sentinel for constants.
pub fn Poly::main_var(self : Poly) -> Int32 {
  match self {
    C(_) => 1 << 30
    P(v, _) => v
  }
}

///|
/// Builds a polynomial from coefficients in `v`, normalizing.
pub fn Poly::make(v : Int32, cs : Array[Poly]) -> Poly {
  let mut n = cs.length()
  while n > 0 && cs[n - 1].is_zero() {
    n -= 1
  }
  if n == 0 {
    return pzero
  }
  if n == 1 {
    return cs[0]
  }
  if n < cs.length() {
    P(v, cs[:n].to_owned())
  } else {
    P(v, cs)
  }
}

///|
/// Coefficients with respect to variable `v` (which must not be inner to
/// self's main variable unless self does not depend on it).
fn Poly::coeffs_in(self : Poly, v : Int32) -> Array[Poly] {
  match self {
    P(w, cs) if w == v => cs
    _ => [self]
  }
}

///|
pub fn Poly::add(self : Poly, o : Poly) -> Poly {
  match (self, o) {
    (C(a), C(b)) => C(a + b)
    (P(v, cs), C(_)) => {
      let out = cs.copy()
      out[0] = out[0].add(o)
      Poly::make(v, out)
    }
    (C(_), P(_, _)) => o.add(self)
    (P(v, cs), P(w, ds)) =>
      if v == w {
        let n = Int32::max(cs.length(), ds.length())
        let out = Array::makei(n, i => {
          if i < cs.length() && i < ds.length() {
            cs[i].add(ds[i])
          } else if i < cs.length() {
            cs[i]
          } else {
            ds[i]
          }
        })
        Poly::make(v, out)
      } else if v < w {
        let out = cs.copy()
        out[0] = out[0].add(o)
        Poly::make(v, out)
      } else {
        o.add(self)
      }
  }
}

///|
pub fn Poly::neg(self : Poly) -> Poly {
  match self {
    C(a) => C(a.neg())
    P(v, cs) => P(v, cs.map(c => c.neg()))
  }
}

///|
pub fn Poly::sub(self : Poly, o : Poly) -> Poly {
  self.add(o.neg())
}

///|
pub fn Poly::scale(self : Poly, r : @num.Rational) -> Poly {
  if r.is_zero() {
    return pzero
  }
  if r.is_one() {
    return self
  }
  match self {
    C(a) => C(a * r)
    P(v, cs) => P(v, cs.map(c => c.scale(r)))
  }
}

///|
pub fn Poly::mul(self : Poly, o : Poly) -> Poly {
  match (self, o) {
    (C(a), _) => o.scale(a)
    (_, C(b)) => self.scale(b)
    (P(v, cs), P(w, ds)) =>
      if v == w {
        let out = Array::make(cs.length() + ds.length() - 1, pzero)
        for i, c in cs {
          if c.is_zero() {
            continue
          }
          for j, d in ds {
            if !d.is_zero() {
              out[i + j] = out[i + j].add(c.mul(d))
            }
          }
        }
        Poly::make(v, out)
      } else if v < w {
        Poly::make(v, cs.map(c => c.mul(o)))
      } else {
        Poly::make(w, ds.map(d => self.mul(d)))
      }
  }
}

///|
pub fn Poly::pow(self : Poly, n : Int32) -> Poly {
  let mut result = pone
  let mut base = self
  let mut k = n
  while k > 0 {
    if (k & 1) == 1 {
      result = result.mul(base)
    }
    k = k >> 1
    if k > 0 {
      base = base.mul(base)
    }
  }
  result
}

///|
pub impl Add for Poly with fn add(a, b) {
  Poly::add(a, b)
}

///|
pub impl Sub for Poly with fn sub(a, b) {
  Poly::sub(a, b)
}

///|
pub impl Mul for Poly with fn mul(a, b) {
  Poly::mul(a, b)
}

///|
pub impl Neg for Poly with fn neg(a) {
  Poly::neg(a)
}

///|
/// Degree in the main variable (0 for constants, -1 for zero).
pub fn Poly::deg(self : Poly) -> Int32 {
  match self {
    C(r) => if r.is_zero() { -1 } else { 0 }
    P(_, cs) => cs.length() - 1
  }
}

///|
/// Degree in variable `v`.
pub fn Poly::degree_in(self : Poly, v : Int32) -> Int32 {
  match self {
    C(r) => if r.is_zero() { -1 } else { 0 }
    P(w, cs) =>
      if w == v {
        cs.length() - 1
      } else if w > v {
        0
      } else {
        let mut d = 0
        for c in cs {
          d = Int32::max(d, c.degree_in(v))
        }
        d
      }
  }
}

///|
/// Leading coefficient in the main variable.
pub fn Poly::lc(self : Poly) -> Poly {
  match self {
    C(_) => self
    P(_, cs) => cs[cs.length() - 1]
  }
}

///|
/// Leading numeric coefficient (recursively).
pub fn Poly::lnum(self : Poly) -> @num.Rational {
  match self {
    C(r) => r
    P(_, cs) => cs[cs.length() - 1].lnum()
  }
}

///|
/// Trailing (constant) coefficient in the main variable.
pub fn Poly::tc(self : Poly) -> Poly {
  match self {
    C(_) => self
    P(_, cs) => cs[0]
  }
}

///|
/// Derivative with respect to variable `v`.
pub fn Poly::diff(self : Poly, v : Int32) -> Poly {
  match self {
    C(_) => pzero
    P(w, cs) =>
      if w == v {
        Poly::make(
          v,
          Array::makei(cs.length() - 1, i => {
            cs[i + 1].scale(@num.Rational::from_int(i + 1))
          }),
        )
      } else if w > v {
        pzero
      } else {
        Poly::make(w, cs.map(c => c.diff(v)))
      }
  }
}

///|
/// Substitutes the constant `x` for variable `v`.
pub fn Poly::eval_var(self : Poly, v : Int32, x : @num.Rational) -> Poly {
  match self {
    C(_) => self
    P(w, cs) =>
      if w == v {
        // Horner
        let mut acc = pzero
        for i = cs.length() - 1; i >= 0; i = i - 1 {
          acc = acc.scale(x).add(cs[i])
        }
        acc
      } else if w > v {
        self
      } else {
        Poly::make(w, cs.map(c => c.eval_var(v, x)))
      }
  }
}

///|
/// Substitutes polynomial `q` for variable `v`.
pub fn Poly::compose_var(self : Poly, v : Int32, q : Poly) -> Poly {
  match self {
    C(_) => self
    P(w, cs) =>
      if w == v {
        let mut acc = pzero
        for i = cs.length() - 1; i >= 0; i = i - 1 {
          acc = acc.mul(q).add(cs[i])
        }
        acc
      } else if w > v {
        self
      } else {
        // Coefficients may now mix variables; rebuild via arithmetic.
        let mut acc = pzero
        let x = Poly::variable(w)
        for i = cs.length() - 1; i >= 0; i = i - 1 {
          acc = acc.mul(x).add(cs[i].compose_var(v, q))
        }
        acc
      }
  }
}

///|
/// All variables occurring in the polynomial.
pub fn Poly::vars(self : Poly) -> Array[Int32] {
  let out : Array[Int32] = []
  fn go(p : Poly) -> Unit {
    match p {
      C(_) => ()
      P(v, cs) => {
        if !out.contains(v) {
          out.push(v)
        }
        for c in cs {
          go(c)
        }
      }
    }
  }

  go(self)
  out.sort()
  out
}

///|
/// Number of nonzero terms.
pub fn Poly::nterms(self : Poly) -> Int32 {
  match self {
    C(r) => if r.is_zero() { 0 } else { 1 }
    P(_, cs) => {
      let mut n = 0
      for c in cs {
        n += c.nterms()
      }
      n
    }
  }
}

///|
/// Visits every term as (exponent vector over `nvars`, coefficient).
pub fn Poly::each_term(
  self : Poly,
  nvars : Int32,
  f : (Array[Int32], @num.Rational) -> Unit,
) -> Unit {
  let exps = Array::make(nvars, 0)
  fn go(p : Poly) -> Unit {
    match p {
      C(r) => if !r.is_zero() { f(exps.copy(), r) }
      P(v, cs) =>
        for i, c in cs {
          exps[v] = i
          go(c)
          exps[v] = 0
        }
    }
  }

  go(self)
}

///|
/// Builds a monomial c * prod x_i^e_i.
pub fn Poly::monomial(exps : Array[Int32], c : @num.Rational) -> Poly {
  let mut p = C(c)
  for v = exps.length() - 1; v >= 0; v = v - 1 {
    if exps[v] > 0 {
      let cs = Array::make(exps[v] + 1, pzero)
      cs[exps[v]] = p
      p = P(v, cs)
    }
  }
  p
}

///|
/// Remaps variable indices through `perm` (old index -> new index).
pub fn Poly::permute(self : Poly, perm : Array[Int32]) -> Poly {
  let nvars = perm.length()
  let mut acc = pzero
  self.each_term(nvars, (exps, c) => {
    let ne = Array::make(nvars, 0)
    for i, e in exps {
      ne[perm[i]] = e
    }
    acc = acc.add(Poly::monomial(ne, c))
  })
  acc
}

///|
pub fn Poly::to_string(self : Poly) -> String {
  match self {
    C(r) => r.to_string()
    P(v, cs) => {
      let parts : Array[String] = []
      for i = cs.length() - 1; i >= 0; i = i - 1 {
        if !cs[i].is_zero() {
          parts.push("(\{cs[i].to_string()})*x\{v}^\{i}")
        }
      }
      parts.join(" + ")
    }
  }
}

///|
pub impl Show for Poly with fn output(self, logger) {
  logger.write_string(self.to_string())
}
