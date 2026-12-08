// Special functions in decimal arithmetic: Euler's constant, Bernoulli
// numbers, gamma, digamma and polygamma, zeta, Lambert W, the error,
// exponential, sine and cosine integrals, complete elliptic integrals and
// Bessel functions. Each takes a working precision p in significant digits
// and adds the guard digits its own cancellation needs; N verifies the
// result by computing at two precisions.

///|
/// The special functions computed here, with their numbers of arguments.
pub let special_functions : Map[String, Int] = {
  "erfc": 1,
  "zeta": 1,
  "digamma": 1,
  "polygamma": 2,
  "beta": 2,
  "lambertw": 1,
  "Si": 1,
  "Ci": 1,
  "Ei": 1,
  "li": 1,
  "elliptic_k": 1,
  "elliptic_e": 1,
  "besselj": 2,
  "bessely": 2,
  "besseli": 2,
  "besselk": 2,
}

///|
let bernoulli_cache : Array[@num.Rational] = []

///|
/// The Bernoulli number B_n, with B_1 = -1/2.
pub fn bernoulli_number(n : Int) -> @num.Rational {
  if n == 1 {
    return @num.Rational::frac(-1, 2)
  }
  if n > 1 && n % 2 == 1 {
    return @num.Rational::zero()
  }
  // Even indices only: B_m = -1/(m + 1) sum_(k < m) C(m + 1, k) B_k.
  while bernoulli_cache.length() <= n / 2 {
    let m = 2 * bernoulli_cache.length()
    if m == 0 {
      bernoulli_cache.push(@num.Rational::one())
      continue
    }
    // k = 0, k = 1 and the even k from 2 to m - 2.
    let mut s = @num.Rational::one() +
      @num.Rational::from_int(m + 1) * @num.Rational::frac(-1, 2)
    let mut c = @num.Integer::from_int(m + 1) // C(m + 1, 1)
    for k in 2..<m {
      // c = C(m + 1, k)
      c = (c * @num.Integer::from_int(m + 2 - k)).exact_div(
        @num.Integer::from_int(k),
      )
      if k % 2 == 0 {
        s = s + @num.Rational::from_integer(c) * bernoulli_cache[k / 2]
      }
    }
    bernoulli_cache.push((s / @num.Rational::from_int(m + 1)).neg())
  }
  bernoulli_cache[n / 2]
}

///|
let euler_cache : Ref[(Int, BF)] = { val: (0, BF::zero()) }

///|
/// Euler's constant γ, by the Brent–McMillan algorithm B1.
fn bf_euler_gamma(p : Int) -> BF raise BigFloatError {
  if euler_cache.val.0 >= p {
    return euler_cache.val.1.norm(p)
  }
  let n = (p.to_double() * 2.302585093 / 4.0).ceil().to_int() + 2
  let kmax = (n.to_double() * 4.9711).ceil().to_int() + 2
  // U and V grow to about e^(2n) = 10^(p/2).
  let w = p + p / 2 + 20
  let n2 = BF::int(n * n)
  let mut a = bf_log(BF::int(n), w).neg()
  let mut b = BF::int(1)
  let mut u = a
  let mut v = b
  for k in 1..=kmax {
    b = bf_div_int(bf_div_int(bf_mul(b, n2, w), k, w), k, w)
    a = bf_div_int(bf_add(bf_div_int(bf_mul(a, n2, w), k, w), b, w), k, w)
    u = bf_add(u, a, w)
    v = bf_add(v, b, w)
  }
  let g = bf_div(u, v, p + 5)
  euler_cache.val = (p + 5, g)
  g.norm(p)
}

///|
/// x as an Int, if it is an integer of moderate size.
fn BF::as_int(self : BF) -> Int? {
  if self.is_zero() {
    return Some(0)
  }
  if self.mag() > 9 {
    return None
  }
  if self.e >= 0 {
    return (self.m * pow10(self.e)).to_int()
  }
  let (q, r) = self.m.tdivrem(pow10(-self.e))
  if r.is_zero() {
    q.to_int()
  } else {
    None
  }
}

///|
fn bf_from_rat(r : @num.Rational, p : Int) -> BF raise BigFloatError {
  bf_from_rational(r, p)
}

///|
/// x^y for x > 0.
fn bf_pow(x : BF, y : BF, p : Int) -> BF raise BigFloatError {
  match y.as_int() {
    Some(n) => bf_pow_int(x, n, p)
    None => {
      if x.sign() <= 0 {
        raise BigFloatError("a negative number to a fractional power is not real")
      }
      let w = p + 5 + Int::max(0, ndigits(iint(Int::max(1, y.mag())))) + 3
      bf_exp(bf_mul(y, bf_log(x, w), w), p)
    }
  }
}

///|
/// The shift N that makes x + N at least z: asymptotic series converge to
/// p digits from there.
fn shift_for(x : BF, z : Int) -> Int {
  let xv = x.to_double()
  if xv >= z.to_double() {
    0
  } else {
    (z.to_double() - xv).ceil().to_int()
  }
}

///|
/// x < 1/2, exactly: the reflection formulas map 1/2 to itself.
fn below_half(x : BF) -> Bool {
  bf_sub(bf_mul(x, BF::int(2), ndigits(x.m) + 2), BF::int(1), ndigits(x.m) + 4).sign() < 0
}

///|
/// Γ(x) for real x: reflection below 1/2, then Stirling's series after
/// shifting the argument up.
fn bf_gamma(x : BF, p : Int) -> BF raise BigFloatError {
  let w = p + 15
  match x.as_int() {
    Some(n) if n <= 0 => raise BigFloatError("gamma has a pole at \{n}")
    Some(n) if n <= 3000 => {
      let mut f = @num.Integer::one()
      for i in 2..<n {
        f = f * iint(i)
      }
      return bf_from_integer(f, p)
    }
    _ => ()
  }
  if below_half(x) {
    // Γ(x) = π / (sin(πx) Γ(1 - x))
    let pi = bf_pi(w)
    let s = bf_sincos(bf_mul(pi, x, w), w).0
    let g = bf_gamma(bf_sub(BF::int(1), x, w), w)
    return bf_div(pi, bf_mul(s, g, w), p)
  }
  let n = shift_for(x, p / 2 + 15)
  let z = bf_add(x, BF::int(n), w)
  let lg = bf_lgamma_stirling(z, w)
  let mut prod = BF::int(1)
  for k in 0..<n {
    prod = bf_mul(prod, bf_add(x, BF::int(k), w), w)
  }
  bf_div(bf_exp(lg, w), prod, p)
}

///|
/// log Γ(z) for large z, by Stirling's series.
fn bf_lgamma_stirling(z : BF, w : Int) -> BF raise BigFloatError {
  let half = bf_div_int(BF::int(1), 2, w)
  let lz = bf_log(z, w)
  let mut s = bf_sub(bf_mul(bf_sub(z, half, w), lz, w), z, w)
  s = bf_add(s, bf_mul(half, bf_log(bf_mul(BF::int(2), bf_pi(w), w), w), w), w)
  let z2 = bf_mul(z, z, w)
  let mut zp = z // z^(2k - 1)
  for k in 1..=2000 {
    let b = bf_from_rat(bernoulli_number(2 * k), w)
    let t = bf_div(b, bf_mul(BF::int(2 * k * (2 * k - 1)), zp, w), w)
    s = bf_add(s, t, w)
    if t.is_zero() || t.mag() < s.mag() - w - 2 {
      break
    }
    zp = bf_mul(zp, z2, w)
  }
  s
}

///|
/// ψ(x) = Γ'(x)/Γ(x).
fn bf_digamma(x : BF, p : Int) -> BF raise BigFloatError {
  match x.as_int() {
    Some(n) if n <= 0 => raise BigFloatError("digamma has a pole at \{n}")
    _ => ()
  }
  let w = p + 15
  let n = shift_for(x, p / 2 + 15)
  let z = bf_add(x, BF::int(n), w)
  // ψ(z) ~ log z - 1/(2z) - sum B_2k / (2k z^2k)
  let mut s = bf_sub(bf_log(z, w), bf_div(BF::int(1), bf_mul(BF::int(2), z, w), w), w)
  let z2 = bf_mul(z, z, w)
  let mut zp = z2
  for k in 1..=2000 {
    let b = bf_from_rat(bernoulli_number(2 * k), w)
    let t = bf_div(b, bf_mul(BF::int(2 * k), zp, w), w)
    s = bf_sub(s, t, w)
    if t.is_zero() || t.mag() < s.mag() - w - 2 {
      break
    }
    zp = bf_mul(zp, z2, w)
  }
  // ψ(x) = ψ(x + N) - sum 1/(x + k)
  for k in 0..<n {
    s = bf_sub(s, bf_div(BF::int(1), bf_add(x, BF::int(k), w), w), w)
  }
  s.norm(p)
}

///|
/// The n-th derivative of ψ, n >= 1.
fn bf_polygamma(n : Int, x : BF, p : Int) -> BF raise BigFloatError {
  match x.as_int() {
    Some(k) if k <= 0 => raise BigFloatError("polygamma has a pole at \{k}")
    _ => ()
  }
  let w = p + 15
  let shift = shift_for(x, p / 2 + 15 + n)
  let z = bf_add(x, BF::int(shift), w)
  let mut fact = @num.Integer::one() // n!
  for i in 2..=n {
    fact = fact * iint(i)
  }
  let nf = bf_from_integer(fact, w)
  // (n - 1)!/z^n + n!/(2 z^(n + 1)) + sum B_2k (2k + n - 1)!/((2k)! z^(2k + n))
  let zn = bf_pow_int(z, n, w)
  let mut s = bf_div(bf_div_int(nf, n, w), zn, w)
  let zn1 = bf_mul(zn, z, w)
  s = bf_add(s, bf_div(nf, bf_mul(BF::int(2), zn1, w), w), w)
  let z2 = bf_mul(z, z, w)
  let mut zp = bf_mul(zn, z2, w) // z^(2k + n)
  for k in 1..=2000 {
    // (2k + n - 1)!/(2k)!
    let mut c = @num.Integer::one()
    for j in (2 * k + 1)..<(2 * k + n) {
      c = c * iint(j)
    }
    let b = bf_from_rat(bernoulli_number(2 * k), w)
    let t = bf_div(bf_mul(b, bf_from_integer(c, w), w), zp, w)
    s = bf_add(s, t, w)
    if t.is_zero() || t.mag() < s.mag() - w - 2 {
      break
    }
    zp = bf_mul(zp, z2, w)
  }
  if n % 2 == 0 {
    s = s.neg()
  }
  // ψ⁽ⁿ⁾(x) = ψ⁽ⁿ⁾(x + N) - (-1)^n n! sum 1/(x + k)^(n + 1)
  let mut corr = BF::zero()
  for k in 0..<shift {
    corr = bf_add(
      corr,
      bf_div(BF::int(1), bf_pow_int(bf_add(x, BF::int(k), w), n + 1, w), w),
      w,
    )
  }
  corr = bf_mul(corr, nf, w)
  if n % 2 == 0 {
    s = bf_sub(s, corr, w)
  } else {
    s = bf_add(s, corr, w)
  }
  s.norm(p)
}

///|
/// ζ(s) for real s ≠ 1: Borwein's alternating series for s >= 1/2, the
/// functional equation below.
fn bf_zeta(s : BF, p : Int) -> BF raise BigFloatError {
  let w = p + 15
  match s.as_int() {
    Some(1) => raise BigFloatError("zeta has a pole at 1")
    Some(0) => return bf_div_int(BF::int(-1), 2, p)
    Some(k) if k < 0 && k % 2 == 0 => return BF::zero()
    _ => ()
  }
  if below_half(s) {
    // ζ(s) = 2^s π^(s - 1) sin(πs/2) Γ(1 - s) ζ(1 - s)
    let one_s = bf_sub(BF::int(1), s, w)
    let pi = bf_pi(w)
    let a = bf_pow(BF::int(2), s, w)
    let b = bf_pow(pi, bf_sub(s, BF::int(1), w), w)
    let c = bf_sincos(bf_div_int(bf_mul(pi, s, w), 2, w), w).0
    let d = bf_gamma(one_s, w)
    let e = bf_zeta(one_s, w)
    return bf_mul(bf_mul(bf_mul(a, b, w), c, w), bf_mul(d, e, w), p)
  }
  // 1 - 2^(1 - s), small near s = 1: more digits.
  let f = bf_sub(BF::int(1), bf_pow(BF::int(2), bf_sub(BF::int(1), s, w + 10), w + 10), w + 10)
  let extra = if f.mag() < 0 { -f.mag() } else { 0 }
  let w = w + extra
  let n = (1.31 * p.to_double()).ceil().to_int() + 8
  // d_k = n sum_(i <= k) (n + i - 1)! 4^i / ((n - i)! (2i)!)
  let ds : Array[@num.Rational] = []
  let mut term = @num.Rational::one()
  let mut acc = @num.Rational::one()
  ds.push(acc)
  for i in 1..=n {
    term = term *
      @num.Rational::new(
        iint(2) * iint(n + i - 1) * iint(n - i + 1),
        iint(i) * iint(2 * i - 1),
      )
    acc = acc + term
    ds.push(acc)
  }
  let dn = ds[n]
  let si = s.as_int()
  let mut sum = BF::zero()
  for k in 0..<n {
    let num = bf_from_rat(ds[k] - dn, w)
    let kp = match si {
      Some(m) => bf_pow_int(BF::int(k + 1), m, w)
      None => bf_exp(bf_mul(s, bf_log(BF::int(k + 1), w), w), w)
    }
    let t = bf_div(num, kp, w)
    sum = if k % 2 == 0 { bf_add(sum, t, w) } else { bf_sub(sum, t, w) }
  }
  let f = bf_sub(BF::int(1), bf_pow(BF::int(2), bf_sub(BF::int(1), s, w), w), w)
  bf_div(sum, bf_mul(bf_from_rat(dn, w), f, w), p).neg()
}

///|
/// The principal branch W₀ of the Lambert W function: w e^w = x, w >= -1.
fn bf_lambertw(x : BF, p : Int) -> BF raise BigFloatError {
  if x.is_zero() {
    return BF::zero()
  }
  let w = p + 10
  let em1 = bf_exp(BF::int(-1), w + 5)
  let d = bf_add(x, em1, w + 5)
  if d.sign() < 0 {
    raise BigFloatError("lambertw is not real below -1/e")
  }
  if d.is_zero() || d.mag() < -(w + 3) {
    return BF::int(-1)
  }
  // A start: a double estimate, or log x - log log x for huge x.
  let xv = x.to_double()
  let mut y = if xv.is_inf() || x.mag() > 300 {
    let lx = bf_log(x, w)
    bf_sub(lx, bf_log(lx, w), w)
  } else {
    let mut g = if xv < 1.0 {
      // Near the branch point, from the expansion in sqrt(2(1 + e x)).
      let q = (2.0 * (1.0 + 2.718281828459045 * xv)).sqrt()
      if xv < 0.0 { -1.0 + q - q * q / 3.0 } else { xv / (1.0 + xv) }
    } else {
      let l = @math.ln(xv + 1.0)
      l - @math.ln(l + 1.0) * 0.5
    }
    for _ in 0..<40 {
      let eg = @math.exp(g)
      let fv = g * eg - xv
      let step = fv / (eg * (g + 1.0) - (g + 2.0) * fv / (2.0 * g + 2.0))
      if step.is_nan() || step.is_inf() {
        break
      }
      g = g - step
      if step.abs() < 1.0e-15 * (1.0 + g.abs()) {
        break
      }
    }
    bf_from_double(g, 17)
  }
  // Newton's method at full precision.
  for _ in 0..<200 {
    let ey = bf_exp(y, w)
    let fy = bf_sub(bf_mul(y, ey, w), x, w)
    let dy = bf_mul(ey, bf_add(y, BF::int(1), w), w)
    if dy.is_zero() {
      break
    }
    let step = bf_div(fy, dy, w)
    y = bf_sub(y, step, w)
    if step.is_zero() || step.mag() < y.mag() - w + 2 || step.mag() < -w {
      break
    }
  }
  y.norm(p)
}

///|
/// Sums the terms t_0, t_1, … of a series given by t_k = t_(k-1) * r(k),
/// until they are negligible past the k where they stop growing.
fn bf_series(
  t0 : BF,
  ratio : (Int) -> BF raise BigFloatError,
  from : Int,
  peak : Int,
  w : Int,
) -> BF raise BigFloatError {
  let mut t = t0
  let mut s = t0
  let mut k = from
  while k < 1000000 {
    t = bf_mul(t, ratio(k), w)
    s = bf_add(s, t, w)
    if k > peak && (t.is_zero() || t.mag() < s.mag() - w - 2) {
      break
    }
    k += 1
  }
  s
}

///|
/// Digits lost to cancellation in a series whose terms reach e^a.
fn guard_digits(a : Double) -> Int {
  if a.is_nan() || a <= 0.0 {
    0
  } else {
    (a * 0.4343).ceil().to_int() + 2
  }
}

///|
/// erf(x) = 2/√π e^(-x²) sum (2x²)^k x / (1·3·…·(2k + 1)), a series of
/// positive terms.
fn bf_erf(x : BF, p : Int) -> BF raise BigFloatError {
  if x.is_zero() {
    return BF::zero()
  }
  let w = p + 10
  let x2 = bf_mul(x, x, w)
  let peak = x2.to_double().ceil().to_int()
  let s = bf_series(BF::int(1), k => bf_div_int(bf_mul(BF::int(2), x2, w), 2 * k + 1, w), 1, peak, w)
  let c = bf_div(
    bf_mul(BF::int(2), bf_exp(x2.neg(), w), w),
    bf_sqrt(bf_pi(w), w),
    w,
  )
  bf_mul(bf_mul(c, x, w), s, p)
}

///|
/// erfc(x) = 1 - erf(x): the series with enough digits, or Laplace's
/// continued fraction for large x.
fn bf_erfc(x : BF, p : Int) -> BF raise BigFloatError {
  if x.sign() < 0 {
    return bf_sub(BF::int(2), bf_erfc(x.neg(), p + 5), p)
  }
  let xv = x.to_double()
  if xv > 3.0 && xv * xv > p.to_double() * 0.6 {
    // erfc(x) = e^(-x²)/√π / (x + (1/2)/(x + 1/(x + (3/2)/(x + …))))
    let w = p + 10
    let mut depth = 32
    let mut prev = BF::zero()
    while depth < 100000 {
      let mut k = x
      for jj in 0..<depth {
        let j = depth - jj
        k = bf_add(x, bf_div(bf_div_int(BF::int(j), 2, w), k, w), w)
      }
      let v = bf_div(
        bf_exp(bf_mul(x, x, w).neg(), w),
        bf_mul(bf_sqrt(bf_pi(w), w), k, w),
        w,
      )
      let diff = bf_sub(v, prev, w)
      if !prev.is_zero() && (diff.is_zero() || diff.mag() < v.mag() - p - 3) {
        return v.norm(p)
      }
      prev = v
      depth *= 2
    }
    return prev.norm(p)
  }
  let w = p + guard_digits(xv * xv) + 5
  bf_sub(BF::int(1), bf_erf(x, w), p)
}

///|
/// Si(x) = sum (-1)^k x^(2k+1) / ((2k + 1)(2k + 1)!)
fn bf_si(x : BF, p : Int) -> BF raise BigFloatError {
  if x.is_zero() {
    return BF::zero()
  }
  let w = p + guard_digits(x.abs().to_double()) + 5
  let x2 = bf_mul(x, x, w).neg()
  let peak = x.abs().to_double().ceil().to_int()
  // u_k = (-1)^k x^(2k+1)/(2k+1)!, and the sum of u_k/(2k + 1).
  let mut u = x
  let mut s = x
  let mut k = 1
  while k < 1000000 {
    u = bf_div_int(bf_div_int(bf_mul(u, x2, w), 2 * k, w), 2 * k + 1, w)
    let t = bf_div_int(u, 2 * k + 1, w)
    s = bf_add(s, t, w)
    if k > peak && (t.is_zero() || t.mag() < s.mag() - w - 2) {
      break
    }
    k += 1
  }
  s.norm(p)
}

///|
/// Ci(x) = γ + log x + sum (-1)^k x^(2k) / (2k (2k)!), for x > 0.
fn bf_ci(x : BF, p : Int) -> BF raise BigFloatError {
  if x.sign() <= 0 {
    raise BigFloatError("Ci is real only for x > 0")
  }
  let w = p + guard_digits(x.to_double()) + 5
  let x2 = bf_mul(x, x, w).neg()
  let peak = x.to_double().ceil().to_int()
  let mut u = BF::int(1)
  let mut s = bf_add(bf_euler_gamma(w), bf_log(x, w), w)
  let mut k = 1
  while k < 1000000 {
    u = bf_div_int(bf_div_int(bf_mul(u, x2, w), 2 * k - 1, w), 2 * k, w)
    let t = bf_div_int(u, 2 * k, w)
    s = bf_add(s, t, w)
    if k > peak && (t.is_zero() || t.mag() < s.mag() - w - 2) {
      break
    }
    k += 1
  }
  s.norm(p)
}

///|
/// Ei(x) = γ + log|x| + sum x^k / (k k!), for x ≠ 0.
fn bf_ei(x : BF, p : Int) -> BF raise BigFloatError {
  if x.is_zero() {
    raise BigFloatError("Ei has a singularity at 0")
  }
  let xv = x.to_double()
  let w = p + (if xv < 0.0 { 2 * guard_digits(-xv) } else { 0 }) + 5
  let peak = xv.abs().ceil().to_int()
  let mut u = BF::int(1)
  let mut s = bf_add(bf_euler_gamma(w), bf_log(x.abs(), w), w)
  let mut k = 1
  while k < 1000000 {
    u = bf_div_int(bf_mul(u, x, w), k, w)
    let t = bf_div_int(u, k, w)
    s = bf_add(s, t, w)
    if k > peak && (t.is_zero() || t.mag() < s.mag() - w - 2) {
      break
    }
    k += 1
  }
  s.norm(p)
}

///|
/// The arithmetic-geometric mean, with the sum used by E(m).
fn bf_agm(a0 : BF, b0 : BF, p : Int) -> (BF, BF) raise BigFloatError {
  let w = p + 10
  let mut a = a0
  let mut b = b0
  let mut s = BF::zero() // sum 2^(n-1) c_n² for n >= 1
  let mut pow2 = BF::int(1)
  for _ in 0..<200 {
    let c = bf_div_int(bf_sub(a, b, w), 2, w)
    if c.is_zero() || c.mag() < a.mag() - w {
      break
    }
    s = bf_add(s, bf_mul(pow2, bf_mul(c, c, w), w), w)
    pow2 = bf_mul(pow2, BF::int(2), w)
    let an = bf_div_int(bf_add(a, b, w), 2, w)
    b = bf_sqrt(bf_mul(a, b, w), w)
    a = an
  }
  (a, s)
}

///|
/// K(m) = π / (2 agm(1, √(1 - m))), and E(m) = K(m) (1 - m/2 - sum).
fn bf_elliptic(m : BF, second : Bool, p : Int) -> BF raise BigFloatError {
  let w = p + 10
  let one_m = bf_sub(BF::int(1), m, w)
  if one_m.sign() < 0 {
    raise BigFloatError("the complete elliptic integrals are real only for m <= 1")
  }
  if one_m.is_zero() {
    if second {
      return BF::int(1)
    }
    raise BigFloatError("elliptic_k has a singularity at 1")
  }
  let (a, s) = bf_agm(BF::int(1), bf_sqrt(one_m, w), w)
  let k = bf_div(bf_pi(w), bf_mul(BF::int(2), a, w), w)
  if !second {
    return k.norm(p)
  }
  let f = bf_sub(bf_sub(BF::int(1), bf_div_int(m, 2, w), w), s, w)
  bf_mul(k, f, p)
}

///|
/// The series sum_k sign^k (x/2)^(2k+ν) / (k! Γ(k + ν + 1)) of J (sign -1)
/// and I (sign +1).
fn bessel_series(nu : BF, x : BF, sign : Int, p : Int) -> BF raise BigFloatError {
  let xv = x.abs().to_double()
  let w = p + (if sign < 0 { guard_digits(xv) } else { 0 }) + 10
  let h = bf_div_int(x, 2, w)
  let q = bf_mul(h, h, w)
  let q = if sign < 0 { q.neg() } else { q }
  // The first term with k + ν + 1 > 0 (for 1/Γ is 0 at the poles).
  let mut k0 = 0
  match nu.as_int() {
    Some(n) if n < 0 => k0 = -n
    _ => ()
  }
  let a = bf_add(nu, BF::int(2 * k0), w)
  let hp = match a.as_int() {
    Some(n) => bf_pow_int(h, n, w)
    None => bf_pow(h, a, w)
  }
  let mut kf = @num.Integer::one()
  for i in 2..=k0 {
    kf = kf * iint(i)
  }
  let g = bf_gamma(bf_add(nu, BF::int(k0 + 1), w), w)
  let mut t0 = bf_div(hp, bf_mul(bf_from_integer(kf, w), g, w), w)
  if sign < 0 && k0 % 2 == 1 {
    t0 = t0.neg()
  }
  let peak = (xv / 2.0).ceil().to_int() + k0
  let s = bf_series(
    t0,
    k => bf_div(q, bf_mul(BF::int(k), bf_add(nu, BF::int(k), w), w), w),
    k0 + 1,
    peak,
    w,
  )
  s.norm(p)
}

///|
/// The sums in Y_n (sign -1) and K_n (sign +1) for an integer n >= 0:
/// sum_(k < n) (n - k - 1)!/k! (x/2)^(2k - n), alternating for K, and
/// sum_k (ψ(k + 1) + ψ(n + k + 1)) (sign x²/4)^k / (k! (n + k)!) (x/2)^n.
fn bessel_integer_sums(
  n : Int,
  x : BF,
  sign : Int,
  w : Int,
) -> (BF, BF) raise BigFloatError {
  let h = bf_div_int(x, 2, w)
  let q = bf_mul(h, h, w)
  let sq = if sign < 0 { q.neg() } else { q }
  let mut finite = BF::zero()
  if n > 0 {
    // k = 0: (n - 1)! (x/2)^(-n)
    let mut c = @num.Integer::one()
    for i in 2..<n {
      c = c * iint(i)
    }
    let mut t = bf_div(bf_from_integer(c, w), bf_pow_int(h, n, w), w)
    finite = t
    for k in 1..<n {
      // ratio: q / (k (n - k)) times the sign
      t = bf_div(bf_mul(t, q, w), BF::int(k * (n - k)), w)
      // Alternating for K, not for Y.
      let t2 = if sign > 0 && k % 2 == 1 { t.neg() } else { t }
      finite = bf_add(finite, t2, w)
    }
  }
  // ψ(m + 1) = H_m - γ
  let gamma = bf_euler_gamma(w)
  let mut hk = BF::zero() // H_k
  let mut hnk = BF::zero() // H_(n + k)
  for i in 1..=n {
    hnk = bf_add(hnk, bf_div(BF::int(1), BF::int(i), w), w)
  }
  let mut nf = @num.Integer::one()
  for i in 2..=n {
    nf = nf * iint(i)
  }
  let mut u = bf_div(bf_pow_int(h, n, w), bf_from_integer(nf, w), w) // (x/2)^n (sq)^k / (k!(n+k)!)
  let two_g = bf_mul(BF::int(2), gamma, w)
  let mut s = bf_mul(u, bf_sub(bf_add(hk, hnk, w), two_g, w), w)
  let peak = (x.to_double() / 2.0).ceil().to_int()
  let mut k = 1
  while k < 1000000 {
    u = bf_div(bf_mul(u, sq, w), BF::int(k * (n + k)), w)
    hk = bf_add(hk, bf_div(BF::int(1), BF::int(k), w), w)
    hnk = bf_add(hnk, bf_div(BF::int(1), BF::int(n + k), w), w)
    let t = bf_mul(u, bf_sub(bf_add(hk, hnk, w), two_g, w), w)
    s = bf_add(s, t, w)
    if k > peak && (t.is_zero() || t.mag() < s.mag() - w - 2) {
      break
    }
    k += 1
  }
  (finite, s)
}

///|
fn bf_bessel(name : String, nu : BF, x : BF, p : Int) -> BF raise BigFloatError {
  let ni = nu.as_int()
  match name {
    "besselj" | "besseli" => {
      let sign = if name == "besselj" { -1 } else { 1 }
      match ni {
        Some(n) if n < 0 => {
          // J_(-n) = (-1)^n J_n, I_(-n) = I_n
          let v = bessel_series(BF::int(-n), x, sign, p)
          return if sign < 0 && n % 2 != 0 { v.neg() } else { v }
        }
        Some(_) => ()
        None =>
          if x.sign() < 0 {
            raise BigFloatError("\{name}(ν, x) is not real for x < 0 and a fractional ν")
          }
      }
      bessel_series(nu, x, sign, p)
    }
    _ => {
      if x.sign() <= 0 {
        raise BigFloatError("\{name}(ν, x) is real only for x > 0")
      }
      let xv = x.to_double()
      let k = name == "besselk"
      let w = p + 10 + guard_digits(if k { 2.0 * xv } else { xv })
      match ni {
        Some(n0) => {
          let n = if n0 < 0 { -n0 } else { n0 }
          let pi = bf_pi(w)
          let lh = bf_log(bf_div_int(x, 2, w), w)
          let r = if !k {
            // Y_n = (2/π) J_n log(x/2) - (1/π) finite - (1/π) infinite
            let (f, s) = bessel_integer_sums(n, x, -1, w)
            let j = bessel_series(BF::int(n), x, -1, w)
            bf_div(
              bf_sub(bf_sub(bf_mul(BF::int(2), bf_mul(j, lh, w), w), f, w), s, w),
              pi,
              w,
            )
          } else {
            // K_n = f/2 + (-1)^(n+1) log(x/2) I_n + (-1)^n s/2
            let (f, s) = bessel_integer_sums(n, x, 1, w)
            let i = bessel_series(BF::int(n), x, 1, w)
            let li = bf_mul(lh, i, w)
            let s2 = bf_div_int(s, 2, w)
            let mid = if n % 2 == 0 { bf_sub(s2, li, w) } else { bf_sub(li, s2, w) }
            bf_add(bf_div_int(f, 2, w), mid, w)
          }
          // Y_(-n) = (-1)^n Y_n; K_(-n) = K_n
          (if !k && n0 < 0 && n % 2 != 0 { r.neg() } else { r }).norm(p)
        }
        None => {
          let pi = bf_pi(w)
          let (sn, cs) = bf_sincos(bf_mul(nu, pi, w), w)
          let w2 = w + (if sn.mag() < 0 { -sn.mag() } else { 0 })
          if !k {
            // Y_ν = (J_ν cos νπ - J_(-ν)) / sin νπ
            let a = bessel_series(nu, x, -1, w2)
            let b = bessel_series(nu.neg(), x, -1, w2)
            bf_div(bf_sub(bf_mul(a, cs, w2), b, w2), sn, p)
          } else {
            // K_ν = π/2 (I_(-ν) - I_ν) / sin νπ
            let a = bessel_series(nu.neg(), x, 1, w2)
            let b = bessel_series(nu, x, 1, w2)
            bf_div(bf_mul(bf_div_int(pi, 2, w2), bf_sub(a, b, w2), w2), sn, p)
          }
        }
      }
    }
  }
}

///|
/// A special function of real arguments, to about p digits.
fn bf_special(name : String, a : Array[BF], p : Int) -> BF? raise BigFloatError {
  let r = match (name, a) {
    ("gamma", [x]) => bf_gamma(x, p)
    ("factorial", [x]) => bf_gamma(bf_add(x, BF::int(1), p + 10), p)
    ("erf", [x]) =>
      if x.sign() < 0 {
        bf_erf(x.abs(), p).neg()
      } else if x.to_double() > 3.0 {
        bf_sub(BF::int(1), bf_erfc(x, p), p)
      } else {
        bf_erf(x, p)
      }
    ("erfc", [x]) => bf_erfc(x, p)
    ("zeta", [s]) => bf_zeta(s, p)
    ("digamma", [x]) => bf_digamma(x, p)
    ("polygamma", [n, x]) =>
      match n.as_int() {
        Some(0) => bf_digamma(x, p)
        Some(k) if k > 0 && k <= 1000 => bf_polygamma(k, x, p)
        _ => raise BigFloatError("polygamma(n, x) needs an integer n >= 0")
      }
    ("beta", [x, y]) => {
      let w = p + 10
      bf_div(
        bf_mul(bf_gamma(x, w), bf_gamma(y, w), w),
        bf_gamma(bf_add(x, y, w), w),
        p,
      )
    }
    ("lambertw", [x]) => bf_lambertw(x, p)
    ("Si", [x]) => bf_si(x, p)
    ("Ci", [x]) => bf_ci(x, p)
    ("Ei", [x]) => bf_ei(x, p)
    ("li", [x]) => {
      if x.sign() < 0 {
        raise BigFloatError("li is real only for x >= 0")
      }
      if x.is_zero() {
        return Some(BF::zero())
      }
      let w = p + 10
      bf_ei(bf_log(x, w), p)
    }
    ("elliptic_k", [m]) => bf_elliptic(m, false, p)
    ("elliptic_e", [m]) => bf_elliptic(m, true, p)
    ("besselj" | "bessely" | "besseli" | "besselk", [nu, x]) =>
      bf_bessel(name, nu, x, p)
    _ => return None
  }
  Some(r)
}

///|
/// A special function at double arguments, NaN where it is not real.
pub fn special_double(name : String, args : Array[Double]) -> Double {
  if args.iter().any(x => x.is_nan() || x.is_inf()) {
    return @double.not_a_number
  }
  if name == "zeta" && args[0] != args[0].floor() {
    return zeta_double(args[0])
  }
  let r = try {
    // The exact binary value: the shown digits would lose accuracy where
    // the function is steep.
    let bs = args.map(x => match @num.Rational::from_double(x) {
      Some(r) => bf_from_rational(r, 25)
      None => raise BigFloatError("not a finite number")
    })
    bf_special(name, bs, 20)
  } catch {
    _ => None
  }
  match r {
    Some(v) => v.to_double()
    None => @double.not_a_number
  }
}

///|
/// Euler's constant as a double.
pub let euler_gamma_double : Double = 0.5772156649015329

///|
/// Borwein's coefficients d_k for n = 24, in doubles.
let zeta_d : Array[Double] = {
  let n = 24
  let ds = []
  let mut term = 1.0
  let mut acc = 1.0
  ds.push(acc)
  for i in 1..=n {
    term = term * 2.0 * (n + i - 1).to_double() * (n - i + 1).to_double() /
      (i.to_double() * (2 * i - 1).to_double())
    acc = acc + term
    ds.push(acc)
  }
  ds
}

///|
/// ζ(s) in doubles, for plots: Borwein's series, the functional equation
/// below 1/2.
fn zeta_double(s : Double) -> Double {
  if s == 1.0 {
    return @double.not_a_number
  }
  if s < 0.5 {
    let t = 1.0 - s
    return @math.pow(2.0, s) * @math.pow(pi_double, s - 1.0) *
      @math.sin(pi_double * s / 2.0) * gamma_double(t) * zeta_double(t)
  }
  let n = 24
  let dn = zeta_d[n]
  let mut sum = 0.0
  for k in 0..<n {
    let t = (zeta_d[k] - dn) / @math.pow((k + 1).to_double(), s)
    sum = if k % 2 == 0 { sum + t } else { sum - t }
  }
  -sum / (dn * (1.0 - @math.pow(2.0, 1.0 - s)))
}
