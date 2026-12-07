// Dense univariate polynomials over Z, Z/p (small p) and Z/m (big m),
// used by the factorization algorithms. Index i holds the coefficient of x^i.

///|
type ZPoly = Array[@num.Integer]

///|
type PPoly = Array[Int32]

///|
fn ztrim(a : ZPoly) -> ZPoly {
  let mut n = a.length()
  while n > 0 && a[n - 1].is_zero() {
    n -= 1
  }
  if n == a.length() {
    a
  } else {
    a[:n].to_owned()
  }
}

///|
fn zdeg(a : ZPoly) -> Int32 {
  a.length() - 1
}

///|
fn zadd(a : ZPoly, b : ZPoly) -> ZPoly {
  let n = Int32::max(a.length(), b.length())
  ztrim(
    Array::makei(n, i => {
      let x = if i < a.length() { a[i] } else { @num.Integer::zero() }
      let y = if i < b.length() { b[i] } else { @num.Integer::zero() }
      x + y
    }),
  )
}

///|
fn zsub(a : ZPoly, b : ZPoly) -> ZPoly {
  zadd(a, b.map(c => c.neg()))
}

///|
fn zmul(a : ZPoly, b : ZPoly) -> ZPoly {
  if a.length() == 0 || b.length() == 0 {
    return []
  }
  let out = Array::make(a.length() + b.length() - 1, @num.Integer::zero())
  for i, x in a {
    if x.is_zero() {
      continue
    }
    for j, y in b {
      out[i + j] = out[i + j] + x * y
    }
  }
  ztrim(out)
}

///|
fn zscale(a : ZPoly, c : @num.Integer) -> ZPoly {
  ztrim(a.map(x => x * c))
}

///|
/// Reduces coefficients into [0, m).
fn zmod(a : ZPoly, m : @num.Integer) -> ZPoly {
  ztrim(a.map(x => x.fmod(m)))
}

///|
/// Symmetric representation in (-m/2, m/2].
fn zsym(a : ZPoly, m : @num.Integer) -> ZPoly {
  let half = m.fdiv(@num.Integer::from_int(2))
  ztrim(
    a.map(x => {
      let r = x.fmod(m)
      if r > half {
        r - m
      } else {
        r
      }
    }),
  )
}

///|
/// Division by a monic polynomial modulo m.
fn zdivrem_monic(a : ZPoly, b : ZPoly, m : @num.Integer) -> (ZPoly, ZPoly) {
  let db = zdeg(b)
  let r = zmod(a, m)
  if zdeg(r) < db {
    return ([], r)
  }
  let r = r.copy()
  let q = Array::make(zdeg(r) - db + 1, @num.Integer::zero())
  for i = zdeg(r); i >= db; i = i - 1 {
    let c = r[i].fmod(m)
    if c.is_zero() {
      continue
    }
    q[i - db] = c
    for j in 0..<=db {
      r[i - db + j] = (r[i - db + j] - c * b[j]).fmod(m)
    }
  }
  (ztrim(q), ztrim(r[:db].to_owned().map(x => x.fmod(m))))
}

///|
/// Exact division over Z; None if b does not divide a.
fn zdiv_exact(a : ZPoly, b : ZPoly) -> ZPoly? {
  let db = zdeg(b)
  let lb = b[db]
  if zdeg(a) < db {
    return if a.length() == 0 { Some([]) } else { None }
  }
  let r = a.copy()
  let q = Array::make(zdeg(a) - db + 1, @num.Integer::zero())
  for i = zdeg(a); i >= db; i = i - 1 {
    if r[i].is_zero() {
      continue
    }
    let (c, rem) = r[i].tdivrem(lb)
    if !rem.is_zero() {
      return None
    }
    q[i - db] = c
    for j in 0..<=db {
      r[i - db + j] = r[i - db + j] - c * b[j]
    }
  }
  for i in 0..<db {
    if !r[i].is_zero() {
      return None
    }
  }
  Some(ztrim(q))
}

///|
fn zcontent(a : ZPoly) -> @num.Integer {
  let mut g = @num.Integer::zero()
  for c in a {
    g = @num.Integer::gcd(g, c)
  }
  g
}

///|
fn zprimitive(a : ZPoly) -> ZPoly {
  let g = zcontent(a)
  if g.is_zero() {
    return a
  }
  let g = if a[zdeg(a)].is_neg() { g.neg() } else { g }
  a.map(c => c.exact_div(g))
}

///|
fn ptrim(a : PPoly) -> PPoly {
  let mut n = a.length()
  while n > 0 && a[n - 1] == 0 {
    n -= 1
  }
  if n == a.length() {
    a
  } else {
    a[:n].to_owned()
  }
}

///|
fn pdeg(a : PPoly) -> Int32 {
  a.length() - 1
}

///|
fn zpoly_to_p(a : ZPoly, p : Int32) -> PPoly {
  ptrim(a.map(c => c.mod_small(p)))
}

///|
fn psub(a : PPoly, b : PPoly, p : Int32) -> PPoly {
  let n = Int32::max(a.length(), b.length())
  ptrim(
    Array::makei(n, i => {
      let x = if i < a.length() { a[i] } else { 0 }
      let y = if i < b.length() { b[i] } else { 0 }
      @num.submod(x, y, p)
    }),
  )
}

///|
fn pmul(a : PPoly, b : PPoly, p : Int32) -> PPoly {
  if a.length() == 0 || b.length() == 0 {
    return []
  }
  let out = Array::make(a.length() + b.length() - 1, 0)
  for i, x in a {
    if x == 0 {
      continue
    }
    for j, y in b {
      out[i + j] = @num.addmod(out[i + j], @num.mulmod(x, y, p), p)
    }
  }
  ptrim(out)
}

///|
fn pscale(a : PPoly, c : Int32, p : Int32) -> PPoly {
  ptrim(a.map(x => @num.mulmod(x, c, p)))
}

///|
fn pdivrem(a : PPoly, b : PPoly, p : Int32) -> (PPoly, PPoly) {
  let db = pdeg(b)
  if pdeg(a) < db {
    return ([], a)
  }
  let inv = @num.invmod(b[db], p)
  let r = a.copy()
  let q = Array::make(pdeg(a) - db + 1, 0)
  for i = pdeg(a); i >= db; i = i - 1 {
    let c = @num.mulmod(r[i], inv, p)
    if c == 0 {
      continue
    }
    q[i - db] = c
    for j in 0..<=db {
      r[i - db + j] = @num.submod(r[i - db + j], @num.mulmod(c, b[j], p), p)
    }
  }
  (ptrim(q), ptrim(r[:db].to_owned()))
}

///|
fn pmonic(a : PPoly, p : Int32) -> PPoly {
  if a.length() == 0 {
    return a
  }
  pscale(a, @num.invmod(a[pdeg(a)], p), p)
}

///|
fn pgcd(a : PPoly, b : PPoly, p : Int32) -> PPoly {
  let mut x = a
  let mut y = b
  while y.length() > 0 {
    let (_, r) = pdivrem(x, y, p)
    x = y
    y = r
  }
  pmonic(x, p)
}

///|
/// Returns (g, s, t) with s a + t b = g monic.
fn pxgcd(a : PPoly, b : PPoly, p : Int32) -> (PPoly, PPoly, PPoly) {
  let mut r0 = a
  let mut r1 = b
  let mut s0 : PPoly = [1]
  let mut s1 : PPoly = []
  let mut t0 : PPoly = []
  let mut t1 : PPoly = [1]
  while r1.length() > 0 {
    let (q, r) = pdivrem(r0, r1, p)
    r0 = r1
    r1 = r
    let s = psub(s0, pmul(q, s1, p), p)
    s0 = s1
    s1 = s
    let t = psub(t0, pmul(q, t1, p), p)
    t0 = t1
    t1 = t
  }
  let inv = @num.invmod(r0[pdeg(r0)], p)
  (pscale(r0, inv, p), pscale(s0, inv, p), pscale(t0, inv, p))
}

///|
fn pderiv(a : PPoly, p : Int32) -> PPoly {
  if a.length() <= 1 {
    return []
  }
  ptrim(
    Array::makei(a.length() - 1, i => @num.mulmod(a[i + 1], (i + 1) % p, p)),
  )
}

///|
/// a^e mod f.
fn ppowmod(a : PPoly, e : Int32, f : PPoly, p : Int32) -> PPoly {
  let mut result : PPoly = [1]
  let mut base = pdivrem(a, f, p).1
  let mut k = e
  while k > 0 {
    if (k & 1) == 1 {
      result = pdivrem(pmul(result, base, p), f, p).1
    }
    k = k >> 1
    if k > 0 {
      base = pdivrem(pmul(base, base, p), f, p).1
    }
  }
  result
}

///|
/// Deterministic pseudo-random generator for Cantor-Zassenhaus.
priv struct Lcg {
  mut state : Int32
}

///|
fn Lcg::next(self : Lcg, bound : Int32) -> Int32 {
  // Numerical Recipes LCG on 32 bits, reduced through doubles to stay exact.
  self.state = self.state * 1664525 + 1013904223
  let v = (self.state.to_double() + 2147483648.0) % bound.to_double()
  v.to_int()
}

///|
/// Rows x^(i p) mod f for i < deg f: the matrix of a -> a^p modulo f.
fn frobenius_matrix(f : PPoly, p : Int32) -> Array[PPoly] {
  let n = pdeg(f)
  let xp = ppowmod([0, 1], p, f, p)
  let rows : Array[PPoly] = [[1]]
  for i in 1..<n {
    rows.push(pdivrem(pmul(rows[i - 1], xp, p), f, p).1)
  }
  rows
}

///|
/// h^p modulo f, from f's Frobenius matrix: (sum h_i x^i)^p = sum h_i x^(ip)
/// since h_i^p = h_i in Z/p.
fn frobenius(rows : Array[PPoly], h : PPoly, p : Int32) -> PPoly {
  let out = Array::make(rows.length(), 0)
  for i, hi in h {
    if hi == 0 {
      continue
    }
    for j, c in rows[i] {
      out[j] = @num.addmod(out[j], @num.mulmod(hi, c, p), p)
    }
  }
  ptrim(out)
}

///|
/// Distinct-degree factorization of a monic square-free f: returns
/// (product of all irreducible factors of degree d, d).
fn ddf(f : PPoly, p : Int32) -> Array[(PPoly, Int32)] {
  let out : Array[(PPoly, Int32)] = []
  // h = x^(p^d) is computed modulo the original f with its Frobenius
  // matrix (one matrix-vector product per degree, instead of a modular
  // exponentiation), and reduced modulo what is left of f by the gcd.
  let q = frobenius_matrix(f, p)
  let mut f = f
  let x : PPoly = [0, 1]
  let mut h = x
  let mut d = 1
  while pdeg(f) >= 2 * d {
    h = frobenius(q, h, p)
    let g = pgcd(psub(h, x, p), f, p)
    if pdeg(g) > 0 {
      out.push((g, d))
      f = pdivrem(f, g, p).0
    }
    d += 1
  }
  if pdeg(f) > 0 {
    out.push((pmonic(f, p), pdeg(f)))
  }
  out
}

///|
/// Equal-degree factorization (Cantor-Zassenhaus, odd p).
fn edf(f : PPoly, d : Int32, p : Int32, rng : Lcg) -> Array[PPoly] {
  let n = pdeg(f)
  if n == d {
    return [f]
  }
  for _attempt in 0..<200 {
    let a = ptrim(Array::makei(n, _ => rng.next(p)))
    if pdeg(a) < 1 {
      continue
    }
    // a^((p^d - 1)/2) = (a * a^p * ... * a^(p^(d-1)))^((p-1)/2)
    let mut norm : PPoly = [1]
    let mut frob = pdivrem(a, f, p).1
    for _ in 0..<d {
      norm = pdivrem(pmul(norm, frob, p), f, p).1
      frob = ppowmod(frob, p, f, p)
    }
    let b = ppowmod(norm, (p - 1) / 2, f, p)
    let g = pgcd(psub(b, [1], p), f, p)
    if pdeg(g) > 0 && pdeg(g) < n {
      let rest = pmonic(pdivrem(f, g, p).0, p)
      let out = edf(g, d, p, rng)
      out.push_iter(edf(rest, d, p, rng).iter())
      return out
    }
  }
  [f]
}

///|
/// Factors a square-free polynomial over Z/p into monic irreducibles.
fn factor_mod_p(f : PPoly, p : Int32) -> Array[PPoly] {
  let f = pmonic(f, p)
  let rng = { state: 12345, }
  let out : Array[PPoly] = []
  for gd in ddf(f, p) {
    let (g, d) = gd
    out.push_iter(edf(g, d, p, rng).iter())
  }
  out
}

///|
fn ppoly_to_z(a : PPoly) -> ZPoly {
  a.map(c => @num.Integer::from_int(c))
}

///|
/// One quadratic Hensel step (von zur Gathen-Gerhard, Algorithm 15.10):
/// from f = g h mod m, s g + t h = 1 mod m (h monic) to the same mod m^2.
fn hensel_step(
  m : @num.Integer,
  f : ZPoly,
  g : ZPoly,
  h : ZPoly,
  s : ZPoly,
  t : ZPoly,
) -> (ZPoly, ZPoly, ZPoly, ZPoly) {
  let m2 = m * m
  let e = zmod(zsub(f, zmul(g, h)), m2)
  let (q, r) = zdivrem_monic(zmul(s, e), h, m2)
  let g2 = zmod(zadd(zadd(g, zmul(t, e)), zmul(q, g)), m2)
  let h2 = zmod(zadd(h, r), m2)
  let b = zmod(zsub(zadd(zmul(s, g2), zmul(t, h2)), [@num.Integer::one()]), m2)
  let (c, d) = zdivrem_monic(zmul(s, b), h2, m2)
  let s2 = zmod(zsub(s, d), m2)
  let t2 = zmod(zsub(zsub(t, zmul(t, b)), zmul(c, g2)), m2)
  (g2, h2, s2, t2)
}

///|
/// Lifts the factorization f = lc(f) * prod(factors) mod p to mod p^k.
/// Returned factors are monic modulo p^k.
fn hensel_lift(
  f : ZPoly,
  factors : Array[PPoly],
  p : Int32,
  k : Int32,
) -> Array[ZPoly] {
  let pk = @num.Integer::from_int(p).pow(k)
  let r = factors.length()
  if r == 1 {
    // f / lc(f) mod p^k
    let lc = f[zdeg(f)]
    let inv = zinvmod(lc, pk)
    return [zmod(zscale(f, inv), pk)]
  }
  let half = r / 2
  let pi = @num.Integer::from_int(p)
  let lc_p = f[zdeg(f)].mod_small(p)
  let mut g_p : PPoly = [lc_p]
  for i in 0..<half {
    g_p = pmul(g_p, factors[i], p)
  }
  let mut h_p : PPoly = [1]
  for i in half..<r {
    h_p = pmul(h_p, factors[i], p)
  }
  let (_, s_p, t_p) = pxgcd(g_p, h_p, p)
  let mut g = ppoly_to_z(g_p)
  let mut h = ppoly_to_z(h_p)
  let mut s = ppoly_to_z(s_p)
  let mut t = ppoly_to_z(t_p)
  let mut m = pi
  let mut e = 1
  while e < k {
    let (g2, h2, s2, t2) = hensel_step(m, f, g, h, s, t)
    g = g2
    h = h2
    s = s2
    t = t2
    m = m * m
    e = e * 2
  }
  let g = zmod(g, pk)
  let h = zmod(h, pk)
  let left = hensel_lift(g, factors[:half].to_owned(), p, k)
  let right = hensel_lift(h, factors[half:].to_owned(), p, k)
  left.push_iter(right.iter())
  left
}

///|
/// Modular inverse of a modulo m (gcd(a, m) = 1).
fn zinvmod(a : @num.Integer, m : @num.Integer) -> @num.Integer {
  let (_, s, _) = @num.Integer::xgcd(a.fmod(m), m)
  s.fmod(m)
}

///|
/// Factors a square-free primitive integer polynomial of degree >= 1 with
/// positive leading coefficient into irreducibles over Z.
fn zassenhaus(f : ZPoly) -> Array[ZPoly] {
  let n = zdeg(f)
  if n <= 1 {
    return [f]
  }
  let lc = f[n]
  // Choose a good prime: the one with the fewest modular factors.
  let mut best_p = 0
  let mut best : Array[PPoly] = []
  let mut tries = 0
  for p in @num.small_prime_list() {
    if p < 3 {
      continue
    }
    if lc.mod_small(p) == 0 {
      continue
    }
    let fp = zpoly_to_p(f, p)
    if pdeg(pgcd(fp, pderiv(fp, p), p)) > 0 {
      continue
    }
    let fs = factor_mod_p(fp, p)
    if best_p == 0 || fs.length() < best.length() {
      best_p = p
      best = fs
    }
    tries += 1
    if fs.length() == 1 || tries >= 5 {
      break
    }
  }
  if best.length() <= 1 {
    return [f]
  }
  // Coefficient bound for factors (Mignotte): sqrt(n+1) * 2^n * |f|_inf * lc.
  let mut maxc = @num.Integer::zero()
  for c in f {
    if c.abs() > maxc {
      maxc = c.abs()
    }
  }
  let bound = @num.Integer::from_int(2).pow(n) *
    (@num.Integer::isqrt(@num.Integer::from_int(n + 1)) + @num.Integer::one()) *
    maxc *
    lc.abs() *
    @num.Integer::from_int(2)
  let pi = @num.Integer::from_int(best_p)
  let mut k = 1
  let mut pk = pi
  while pk <= bound {
    pk = pk * pi
    k += 1
  }
  let lifted = hensel_lift(f, best, best_p, k)
  // Recombination by subsets of increasing size.
  let out : Array[ZPoly] = []
  let mut remaining = lifted
  let mut g = f
  let mut s = 1
  while 2 * s <= remaining.length() {
    let mut found = false
    let combos = subsets(remaining.length(), s)
    for combo in combos {
      let glc = g[zdeg(g)]
      let mut cand : ZPoly = [glc]
      for i in combo {
        cand = zmod(zmul(cand, remaining[i]), pk)
      }
      let cand = zprimitive(zsym(cand, pk))
      match zdiv_exact(g, cand) {
        Some(q) => {
          out.push(cand)
          g = q
          let kept : Array[ZPoly] = []
          for i, u in remaining {
            if !combo.contains(i) {
              kept.push(u)
            }
          }
          remaining = kept
          found = true
          break
        }
        None => ()
      }
    }
    if !found {
      s += 1
    }
    if combos.length() > 50000 {
      break
    }
  }
  if zdeg(g) > 0 {
    out.push(zprimitive(g))
  }
  out
}

///|
/// All k-element subsets of {0..n-1}, in lexicographic order.
fn subsets(n : Int32, k : Int32) -> Array[Array[Int32]] {
  let out : Array[Array[Int32]] = []
  let cur : Array[Int32] = []
  fn go(start : Int32) -> Unit {
    if out.length() > 50000 {
      return
    }
    if cur.length() == k {
      out.push(cur.copy())
      return
    }
    for i in start..<n {
      cur.push(i)
      go(i + 1)
      cur.pop() |> ignore
    }
  }

  go(0)
  out
}
