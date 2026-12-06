// Division, content and greatest common divisors.

///|
/// The positive rational r such that p / r has coprime integer coefficients.
pub fn Poly::content_z(self : Poly) -> @num.Rational {
  let mut g = @num.Integer::zero()
  let mut l = @num.Integer::one()
  fn go(p : Poly) -> Unit {
    match p {
      C(r) =>
        if !r.is_zero() {
          g = @num.Integer::gcd(g, r.num())
          l = @num.Integer::lcm(l, r.den())
        }
      P(_, cs) =>
        for c in cs {
          go(c)
        }
    }
  }

  go(self)
  if g.is_zero() {
    @num.Rational::one()
  } else {
    @num.Rational::new(g, l)
  }
}

///|
/// Integer-primitive form with a positive leading numeric coefficient.
pub fn Poly::primitive_z(self : Poly) -> Poly {
  if self.is_zero() {
    return self
  }
  let c = self.content_z()
  let c = if self.lnum().is_neg() { c.neg() } else { c }
  self.scale(c.inv())
}

///|
/// Exact division; None when b does not divide a.
pub fn Poly::exact_div(a : Poly, b : Poly) -> Poly? {
  if b.is_zero() {
    abort("polynomial division by zero")
  }
  if a.is_zero() {
    return Some(pzero)
  }
  match b {
    C(r) => return Some(a.scale(r.inv()))
    _ => ()
  }
  let v = b.main_var()
  let av = a.main_var()
  if av < v {
    // Divide every coefficient.
    guard a is P(_, cs) else { return None }
    let out : Array[Poly] = []
    for c in cs {
      match c.exact_div(b) {
        Some(q) => out.push(q)
        None => return None
      }
    }
    return Some(Poly::make(av, out))
  }
  if av > v {
    // b involves an outer variable that a does not.
    return None
  }
  // Same main variable: long division.
  let bcs = b.coeffs_in(v)
  let db = bcs.length() - 1
  let lb = bcs[db]
  if a.deg() < db {
    return None
  }
  let mut r = a
  let qcs : Array[Poly] = Array::make(a.deg() - db + 1, pzero)
  while !r.is_zero() {
    let rcs = r.coeffs_in(v)
    let dr = rcs.length() - 1
    if r.main_var() != v || dr < db {
      return None
    }
    let q = match rcs[dr].exact_div(lb) {
      Some(q) => q
      None => return None
    }
    qcs[dr - db] = q
    let shift = Array::make(dr - db + 1, pzero)
    shift[dr - db] = q
    r = r.sub(Poly::make(v, shift).mul(b))
    // Guard against non-termination from a leading term that failed to cancel.
    if !r.is_zero() && r.main_var() == v && r.deg() >= dr {
      return None
    }
  }
  Some(Poly::make(v, qcs))
}

///|
/// Division in the main variable of `b`, whose leading coefficient must be
/// a nonzero constant. Returns (quotient, remainder).
pub fn Poly::divrem(a : Poly, b : Poly) -> (Poly, Poly) {
  match b {
    C(r) => return (a.scale(r.inv()), pzero)
    _ => ()
  }
  let v = b.main_var()
  let bcs = b.coeffs_in(v)
  let db = bcs.length() - 1
  guard bcs[db] is C(lb) else {
    abort("divrem: non-constant leading coefficient")
  }
  let mut r = a
  let mut q = pzero
  for ;; {
    if r.is_zero() || r.main_var() != v {
      break
    }
    let rcs = r.coeffs_in(v)
    let dr = rcs.length() - 1
    if dr < db {
      break
    }
    let c = rcs[dr].scale(lb.inv())
    let shift = Array::make(dr - db + 1, pzero)
    shift[dr - db] = c
    let t = Poly::make(v, shift)
    q = q.add(t)
    r = r.sub(t.mul(b))
  }
  (q, r)
}

///|
/// Pseudo-remainder of a by b in b's main variable.
pub fn Poly::prem(a : Poly, b : Poly) -> Poly {
  let v = b.main_var()
  let db = b.deg()
  let lb = b.lc()
  let mut r = a
  for ;; {
    if r.is_zero() || r.main_var() != v {
      break
    }
    let dr = r.deg()
    if dr < db {
      break
    }
    let lr = r.lc()
    let shift = Array::make(dr - db + 1, pzero)
    shift[dr - db] = lr
    r = r.mul(lb).sub(Poly::make(v, shift).mul(b))
  }
  r
}

///|
/// Gcd of the coefficients in the main variable (a polynomial in inner
/// variables), normalized integer-primitive.
pub fn Poly::content_main(self : Poly) -> Poly {
  match self {
    C(_) => if self.is_zero() { pzero } else { pone }
    P(_, cs) => {
      let mut g = pzero
      for c in cs {
        g = gcd(g, c)
        if g.is_one() {
          break
        }
      }
      g
    }
  }
}

///|
/// Removes content in the main variable and integer content.
pub fn Poly::primitive_main(self : Poly) -> Poly {
  match self {
    C(_) => if self.is_zero() { self } else { pone }
    P(_, _) => {
      let c = self.content_main()
      let q = if c.is_one() { self } else { self.exact_div(c).unwrap() }
      q.primitive_z()
    }
  }
}

///|
/// Greatest common divisor over Q, normalized to be integer-primitive with a
/// positive leading coefficient (constants give 1).
pub fn gcd(a : Poly, b : Poly) -> Poly {
  if a.is_zero() {
    return b.primitive_z()
  }
  if b.is_zero() {
    return a.primitive_z()
  }
  match (a, b) {
    (C(_), _) | (_, C(_)) => return pone
    _ => ()
  }
  if a == b {
    return a.primitive_z()
  }
  let va = a.main_var()
  let vb = b.main_var()
  if va < vb {
    // b does not involve a's main variable.
    return gcd(a.content_main(), b)
  }
  if vb < va {
    return gcd(a, b.content_main())
  }
  // Same main variable: content * primitive PRS.
  let ca = a.content_main()
  let cb = b.content_main()
  let c = gcd(ca, cb)
  let mut p = if ca.is_one() {
    a.primitive_z()
  } else {
    a.exact_div(ca).unwrap().primitive_z()
  }
  let mut q = if cb.is_one() {
    b.primitive_z()
  } else {
    b.exact_div(cb).unwrap().primitive_z()
  }
  if p.deg() < q.deg() {
    let t = p
    p = q
    q = t
  }
  // Heuristic shortcut: one divides the other.
  match p.exact_div(q) {
    Some(_) => return c.mul(q).primitive_z()
    None => ()
  }
  while !q.is_zero() && q.main_var() == p.main_var() {
    let r = p.prem(q)
    p = q
    q = if r.is_zero() { r } else { r.primitive_main() }
  }
  let g = if q.is_zero() { p } else { pone }
  c.mul(g.primitive_main()).primitive_z()
}

///|
pub fn lcm(a : Poly, b : Poly) -> Poly {
  if a.is_zero() || b.is_zero() {
    return pzero
  }
  let g = gcd(a, b)
  a.exact_div(g).unwrap().mul(b).primitive_z()
}

///|
/// Extended Euclid for univariate polynomials over Q (main variable v):
/// returns (g, s, t) with s*a + t*b = g, g monic.
pub fn xgcd(a : Poly, b : Poly) -> (Poly, Poly, Poly) {
  let mut r0 = a
  let mut r1 = b
  let mut s0 = pone
  let mut s1 = pzero
  let mut t0 = pzero
  let mut t1 = pone
  while !r1.is_zero() {
    let (q, r) = r0.divrem(r1)
    r0 = r1
    r1 = r
    let s = s0.sub(q.mul(s1))
    s0 = s1
    s1 = s
    let t = t0.sub(q.mul(t1))
    t0 = t1
    t1 = t
  }
  let l = r0.lnum()
  if l.is_zero() {
    return (r0, s0, t0)
  }
  let inv = l.inv()
  (r0.scale(inv), s0.scale(inv), t0.scale(inv))
}

///|
/// Makes a univariate polynomial monic.
pub fn Poly::monic(self : Poly) -> Poly {
  let l = self.lnum()
  if l.is_zero() {
    self
  } else {
    self.scale(l.inv())
  }
}

///|
/// Resultant of a and b with respect to variable v (both treated as
/// polynomials in v), via the Sylvester determinant computed by fraction-free
/// elimination.
pub fn resultant(a : Poly, b : Poly, v : Int32) -> Poly {
  let ac = coeffs_wrt(a, v)
  let bc = coeffs_wrt(b, v)
  let m = ac.length() - 1
  let n = bc.length() - 1
  if m < 0 || n < 0 {
    return pzero
  }
  if m == 0 {
    return ac[0].pow(n)
  }
  if n == 0 {
    return bc[0].pow(m)
  }
  let size = m + n
  let mat : Array[Array[Poly]] = Array::makei(size, _ => {
    Array::make(size, pzero)
  })
  for i in 0..<n {
    for j in 0..<=m {
      mat[i][i + j] = ac[m - j]
    }
  }
  for i in 0..<m {
    for j in 0..<=n {
      mat[n + i][i + j] = bc[n - j]
    }
  }
  bareiss_det(mat)
}

///|
/// Coefficients of p as a polynomial in variable v (v need not be the main
/// variable), lowest degree first.
pub fn coeffs_wrt(p : Poly, v : Int32) -> Array[Poly] {
  let d = p.degree_in(v)
  if d < 0 {
    return []
  }
  let out = Array::make(d + 1, pzero)
  let nv = Int32::max(v + 1, max_var(p) + 1)
  p.each_term(nv, (exps, c) => {
    let k = exps[v]
    exps[v] = 0
    out[k] = out[k].add(Poly::monomial(exps, c))
  })
  out
}

///|
fn max_var(p : Poly) -> Int32 {
  let vs = p.vars()
  if vs.length() == 0 {
    -1
  } else {
    vs[vs.length() - 1]
  }
}

///|
/// Fraction-free determinant (Bareiss) of a matrix of polynomials.
pub fn bareiss_det(m : Array[Array[Poly]]) -> Poly {
  let n = m.length()
  if n == 0 {
    return pone
  }
  let a = m.map(r => r.copy())
  let mut sign = 1
  let mut prev = pone
  for k in 0..<(n - 1) {
    if a[k][k].is_zero() {
      let mut swap = -1
      for i in (k + 1)..<n {
        if !a[i][k].is_zero() {
          swap = i
          break
        }
      }
      if swap < 0 {
        return pzero
      }
      let t = a[k]
      a[k] = a[swap]
      a[swap] = t
      sign = -sign
    }
    for i in (k + 1)..<n {
      for j in (k + 1)..<n {
        let num = a[i][j].mul(a[k][k]).sub(a[i][k].mul(a[k][j]))
        a[i][j] = num.exact_div(prev).unwrap()
      }
      a[i][k] = pzero
    }
    prev = a[k][k]
  }
  let d = a[n - 1][n - 1]
  if sign < 0 {
    d.neg()
  } else {
    d
  }
}
