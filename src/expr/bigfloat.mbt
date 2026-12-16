// Arbitrary-precision decimal floating point, for N(x, digits).
//
// A value is m * 10^e with an integer mantissa m. Each operation is done at
// a working precision of p significant digits, truncating the rest. N
// evaluates the expression at two precisions and keeps the digits they agree
// on (see `high_precision`), so the result does not depend on an error
// analysis of each operation.

///|
pub(all) suberror BigFloatError {
  BigFloatError(String)
}

///|
priv struct BF {
  m : @num.Integer
  e : Int
}

///|
let pow10_cache : Map[Int, @num.Integer] = {}

///|
fn pow10(k : Int) -> @num.Integer {
  match pow10_cache.get(k) {
    Some(v) => v
    None => {
      let v = @num.Integer::from_int(10).pow(k)
      if k <= 4096 {
        pow10_cache.set(k, v)
      }
      v
    }
  }
}

///|
fn zint() -> @num.Integer {
  @num.Integer::zero()
}

///|
fn iint(i : Int) -> @num.Integer {
  @num.Integer::from_int(i)
}

///|
/// The number of decimal digits of |m| (0 for 0).
fn ndigits(m : @num.Integer) -> Int {
  let a = m.abs()
  if a.is_zero() {
    return 0
  }
  let mut d = (a.bit_length().to_double() * 0.30102999566398120).to_int()
  if d < 1 {
    d = 1
  }
  while pow10(d).compare(a) <= 0 {
    d += 1
  }
  while d > 1 && pow10(d - 1).compare(a) > 0 {
    d -= 1
  }
  d
}

///|
fn BF::zero() -> BF {
  { m: zint(), e: 0 }
}

///|
fn BF::int(i : Int) -> BF {
  { m: iint(i), e: 0 }
}

///|
fn BF::is_zero(self : BF) -> Bool {
  self.m.is_zero()
}

///|
fn BF::sign(self : BF) -> Int {
  self.m.sign()
}

///|
/// The decimal magnitude: |x| is in [10^(mag - 1), 10^mag).
fn BF::mag(self : BF) -> Int {
  if self.m.is_zero() {
    -2147483647
  } else {
    self.e + ndigits(self.m)
  }
}

///|
/// x cut to p significant digits (truncated towards zero).
fn BF::norm(self : BF, p : Int) -> BF {
  let d = ndigits(self.m)
  if d <= p {
    return self
  }
  { m: self.m.tdivrem(pow10(d - p)).0, e: self.e + d - p }
}

///|
fn BF::neg(self : BF) -> BF {
  { m: self.m.neg(), e: self.e }
}

///|
fn BF::abs(self : BF) -> BF {
  { m: self.m.abs(), e: self.e }
}

///|
fn bf_add(x : BF, y : BF, p : Int) -> BF {
  if x.is_zero() {
    return y.norm(p)
  }
  if y.is_zero() {
    return x.norm(p)
  }
  // A term below the last digit of the other does not change it.
  let mx = x.mag()
  let my = y.mag()
  if mx - my > p + 2 {
    return x.norm(p)
  }
  if my - mx > p + 2 {
    return y.norm(p)
  }
  let e = if x.e < y.e { x.e } else { y.e }
  let m = x.m * pow10(x.e - e) + y.m * pow10(y.e - e)
  { m, e }.norm(p)
}

///|
fn bf_sub(x : BF, y : BF, p : Int) -> BF {
  bf_add(x, y.neg(), p)
}

///|
fn bf_mul(x : BF, y : BF, p : Int) -> BF {
  { m: x.m * y.m, e: x.e + y.e }.norm(p)
}

///|
fn bf_div(x : BF, y : BF, p : Int) -> BF raise BigFloatError {
  if y.is_zero() {
    raise BigFloatError("division by zero")
  }
  if x.is_zero() {
    return BF::zero()
  }
  let mut k = p + ndigits(y.m) - ndigits(x.m) + 1
  if k < 0 {
    k = 0
  }
  let q = (x.m * pow10(k)).tdivrem(y.m).0
  { m: q, e: x.e - y.e - k }.norm(p)
}

///|
/// x divided by a small integer.
fn bf_div_int(x : BF, d : Int, p : Int) -> BF {
  let k = p + 12 - ndigits(x.m)
  let k = if k < 0 { 0 } else { k }
  { m: (x.m * pow10(k)).tdivrem(iint(d)).0, e: x.e - k }.norm(p)
}

///|
fn bf_from_integer(n : @num.Integer, p : Int) -> BF {
  { m: n, e: 0 }.norm(p)
}

///|
fn bf_from_rational(r : @num.Rational, p : Int) -> BF raise BigFloatError {
  bf_div(bf_from_integer(r.num(), p + 2), bf_from_integer(r.den(), p + 2), p)
}

///|
/// The value of a decimal numeral, such as "1.25e-3".
fn bf_parse(s : String) -> BF? {
  let mut mant = s
  let mut exp = 0
  match s.find("e") {
    Some(i) => {
      mant = s.view(end_offset=i).to_string()
      let es = s.view(start_offset=i + 1).to_string()
      let es = if es.has_prefix("+") { es.view(start_offset=1).to_string() } else { es }
      let neg = es.has_prefix("-")
      let es = if neg { es.view(start_offset=1).to_string() } else { es }
      let mut v = 0
      for c in es {
        if c < '0' || c > '9' {
          return None
        }
        v = v * 10 + (c.to_int() - '0'.to_int())
      }
      exp = if neg { -v } else { v }
    }
    None => ()
  }
  let digits = StringBuilder()
  let mut frac = 0
  let mut seen_point = false
  for c in mant {
    if c == '.' {
      seen_point = true
    } else {
      digits.write_char(c)
      if seen_point {
        frac += 1
      }
    }
  }
  match @num.Integer::parse(digits.to_string()) {
    Some(m) => Some({ m, e: exp - frac })
    None => None
  }
}

///|
fn bf_from_double(x : Double, p : Int) -> BF raise BigFloatError {
  if x.is_nan() || x.is_inf() {
    raise BigFloatError("\{x} is not a finite number")
  }
  if x == 0.0 {
    return BF::zero()
  }
  // The float as it is shown: 0.1 is one tenth, not the nearest double.
  match bf_parse(format_double(x)) {
    Some(v) => v.norm(p)
    None => raise BigFloatError("cannot read \{x}")
  }
}

///|
fn BF::to_double(self : BF) -> Double {
  let d = ndigits(self.m)
  let (m, e) = if d > 17 {
    (self.m.tdivrem(pow10(d - 17)).0, self.e + d - 17)
  } else {
    (self.m, self.e)
  }
  m.to_double() * @math.pow(10.0, e.to_double())
}

///|
/// The nearest integer.
fn BF::round_int(self : BF) -> @num.Integer {
  if self.e >= 0 {
    return self.m * pow10(self.e)
  }
  let d = pow10(-self.e)
  let (q, r) = self.m.abs().tdivrem(d)
  let q = if r * iint(2) >= d { q + iint(1) } else { q }
  if self.m.is_neg() {
    q.neg()
  } else {
    q
  }
}

///|
fn bf_sqrt(x : BF, p : Int) -> BF raise BigFloatError {
  if x.sign() < 0 {
    raise BigFloatError("the square root of a negative number is not real")
  }
  if x.is_zero() {
    return x
  }
  let mut t = 2 * p + 4 - ndigits(x.m)
  if t < 0 {
    t = 0
  }
  if (x.e - t) % 2 != 0 {
    t += 1
  }
  { m: (x.m * pow10(t)).isqrt(), e: (x.e - t) / 2 }.norm(p)
}

///|
fn bf_pow_int(x : BF, n : Int, p : Int) -> BF raise BigFloatError {
  if n < 0 {
    return bf_div(BF::int(1), bf_pow_int(x, -n, p + 5), p)
  }
  let mut result = BF::int(1)
  let mut base = x.norm(p)
  let mut k = n
  while k > 0 {
    if k % 2 == 1 {
      result = bf_mul(result, base, p)
    }
    k = k / 2
    if k > 0 {
      base = bf_mul(base, base, p)
    }
  }
  result
}

// --- Constants ---------------------------------------------------------------

///|
let pi_cache : Ref[(Int, BF)] = { val: (0, BF::zero()) }

///|
let ln2_cache : Ref[(Int, BF)] = { val: (0, BF::zero()) }

///|
let ln10_cache : Ref[(Int, BF)] = { val: (0, BF::zero()) }

///|
/// π by the Chudnovsky series, summed by binary splitting.
fn bf_pi(p : Int) -> BF raise BigFloatError {
  if pi_cache.val.0 >= p {
    return pi_cache.val.1.norm(p)
  }
  let q = p + 10
  let c3 = match @num.Integer::parse("10939058860032000") {
    Some(v) => v
    None => raise BigFloatError("constant")
  }
  fn split(a : Int, b : Int) -> (@num.Integer, @num.Integer, @num.Integer) {
    if b - a == 1 {
      if a == 0 {
        return (iint(1), iint(1), iint(13591409))
      }
      let pa = iint(6 * a - 5) * iint(2 * a - 1) * iint(6 * a - 1)
      let qa = iint(a) * iint(a) * iint(a) * c3
      let ta = pa * (iint(13591409) + iint(545140134) * iint(a))
      return (pa, qa, if a % 2 == 1 { ta.neg() } else { ta })
    }
    let mid = (a + b) / 2
    let (p1, q1, t1) = split(a, mid)
    let (p2, q2, t2) = split(mid, b)
    (p1 * p2, q1 * q2, t1 * q2 + p1 * t2)
  }
  let n = q / 14 + 2
  let (_, qq, tt) = split(0, n)
  let s = bf_sqrt(BF::int(10005), q)
  let num = bf_mul(bf_from_integer(qq * iint(426880), q), s, q)
  let v = bf_div(num, bf_from_integer(tt, q), q)
  pi_cache.val = (q, v)
  v.norm(p)
}

///|
/// atanh(1/n) for an integer n > 1, by its series in fixed point.
fn atanh_inv(n : Int, p : Int) -> BF {
  let scale = p + 10
  let n2 = iint(n * n)
  let mut x = pow10(scale).tdivrem(iint(n)).0
  let mut sum = x
  let mut k = 1
  while true {
    x = x.tdivrem(n2).0
    let t = x.tdivrem(iint(2 * k + 1)).0
    if t.is_zero() {
      break
    }
    sum = sum + t
    k += 1
  }
  { m: sum, e: -scale }.norm(p)
}

///|
fn bf_ln2(p : Int) -> BF {
  if ln2_cache.val.0 >= p {
    return ln2_cache.val.1.norm(p)
  }
  // ln 2 = 2 atanh(1/3)
  let q = p + 10
  let v = bf_mul(BF::int(2), atanh_inv(3, q), q)
  ln2_cache.val = (q, v)
  v.norm(p)
}

///|
fn bf_ln10(p : Int) -> BF {
  if ln10_cache.val.0 >= p {
    return ln10_cache.val.1.norm(p)
  }
  // ln 10 = 3 ln 2 + ln(5/4), and ln(5/4) = 2 atanh(1/9).
  let q = p + 10
  let v = bf_add(
    bf_mul(BF::int(3), bf_ln2(q), q),
    bf_mul(BF::int(2), atanh_inv(9, q), q),
    q,
  )
  ln10_cache.val = (q, v)
  v.norm(p)
}

// --- Elementary functions ----------------------------------------------------

///|
fn bf_exp(x : BF, p : Int) -> BF raise BigFloatError {
  if x.is_zero() {
    return BF::int(1)
  }
  if x.mag() > 10 {
    raise BigFloatError("exp: the argument is too large")
  }
  // exp(x) = 10^k exp(r) with r = x - k ln 10 in [0, ln 10).
  let wg = p + 10 + (if x.mag() > 0 { x.mag() } else { 0 })
  let l10 = bf_ln10(wg)
  let k = bf_div(x, l10, wg)
  let kf = {
    let ki = k.round_int()
    // floor
    if bf_sub(k, bf_from_integer(ki, wg), wg).sign() < 0 {
      ki - iint(1)
    } else {
      ki
    }
  }
  let r = bf_sub(x, bf_mul(bf_from_integer(kf, wg), l10, wg), wg)
  // exp(r) = exp(r / 2^h)^(2^h), with the series for the small argument.
  let h = 8 + (if p > 64 { p.to_double().sqrt().to_int() } else { 0 })
  let w = p + 10 + h
  let mut small = r
  for _ in 0..<h {
    small = bf_div_int(small, 2, w)
  }
  let mut term = BF::int(1)
  let mut sum = BF::int(1)
  let mut n = 1
  while true {
    term = bf_div_int(bf_mul(term, small, w), n, w)
    if term.is_zero() || term.mag() < sum.mag() - w {
      break
    }
    sum = bf_add(sum, term, w)
    n += 1
  }
  for _ in 0..<h {
    sum = bf_mul(sum, sum, w)
  }
  match kf.to_int() {
    Some(ki) => { m: sum.m, e: sum.e + ki }.norm(p)
    None => raise BigFloatError("exp: the result is too large")
  }
}

///|
fn bf_log(x : BF, p : Int) -> BF raise BigFloatError {
  if x.sign() <= 0 {
    raise BigFloatError("the logarithm of a number <= 0 is not real")
  }
  let w = p + 10
  // x = y 10^mag with y in [0.1, 1), then y 2^j in [0.75, 1.5).
  let mag = x.mag()
  let mut y : BF = { m: x.m, e: x.e - mag }
  let mut j = 0
  while bf_sub(y, { m: iint(75), e: -2 }, w).sign() < 0 {
    y = bf_mul(y, BF::int(2), w)
    j += 1
  }
  // log y = 2 atanh((y - 1)/(y + 1))
  let z = bf_div(bf_sub(y, BF::int(1), w), bf_add(y, BF::int(1), w), w)
  let z2 = bf_mul(z, z, w)
  let mut power = z
  let mut sum = z
  let mut k = 1
  while !power.is_zero() {
    power = bf_mul(power, z2, w)
    let t = bf_div_int(power, 2 * k + 1, w)
    if t.is_zero() || t.mag() < sum.mag() - w {
      break
    }
    sum = bf_add(sum, t, w)
    k += 1
  }
  let w2 = w + ndigits(iint(if mag < 0 { -mag } else { mag })) + 2
  let ly = bf_mul(BF::int(2), sum, w)
  let tens = bf_mul(BF::int(mag), bf_ln10(w2), w2)
  let twos = bf_mul(BF::int(j), bf_ln2(w2), w2)
  bf_sub(bf_add(ly, tens, w2), twos, w2).norm(p)
}

///|
/// [sin x, cos x]
fn bf_sincos(x : BF, p : Int) -> (BF, BF) raise BigFloatError {
  let w = p + 20
  // r = x - 2πk in [-π, π]
  let wx = w + (if x.mag() > 0 { x.mag() } else { 0 })
  let two_pi = bf_mul(BF::int(2), bf_pi(wx), wx)
  let k = bf_div(x, two_pi, wx).round_int()
  let r = bf_sub(x, bf_mul(bf_from_integer(k, wx), two_pi, wx), wx).norm(w)
  // Halve h times, sum the series, then double back.
  let h = 8
  let mut a = r
  for _ in 0..<h {
    a = bf_div_int(a, 2, w)
  }
  let a2 = bf_mul(a, a, w)
  let mut s = a
  let mut c = BF::int(1)
  let mut ts = a
  let mut tc = BF::int(1)
  let mut n = 1
  while true {
    ts = bf_div_int(bf_mul(ts, a2, w).neg(), (2 * n) * (2 * n + 1), w)
    tc = bf_div_int(bf_mul(tc, a2, w).neg(), (2 * n - 1) * (2 * n), w)
    if (ts.is_zero() || ts.mag() < -w) && (tc.is_zero() || tc.mag() < -w) {
      break
    }
    s = bf_add(s, ts, w)
    c = bf_add(c, tc, w)
    n += 1
  }
  for _ in 0..<h {
    let s2 = bf_mul(BF::int(2), bf_mul(s, c, w), w)
    let c2 = bf_sub(BF::int(1), bf_mul(BF::int(2), bf_mul(s, s, w), w), w)
    s = s2
    c = c2
  }
  (s.norm(p), c.norm(p))
}

///|
fn bf_atan(x : BF, p : Int) -> BF raise BigFloatError {
  if x.is_zero() {
    return x
  }
  let w = p + 20
  if x.sign() < 0 {
    return bf_atan(x.neg(), p).neg()
  }
  if bf_sub(x, BF::int(1), w).sign() > 0 {
    // atan x = π/2 - atan(1/x)
    let half_pi = bf_div_int(bf_pi(w), 2, w)
    return bf_sub(half_pi, bf_atan(bf_div(BF::int(1), x, w), w), w).norm(p)
  }
  // atan x = 2 atan(x / (1 + sqrt(1 + x²))), h times.
  let h = 8
  let mut y = x
  for _ in 0..<h {
    let root = bf_sqrt(bf_add(BF::int(1), bf_mul(y, y, w), w), w)
    y = bf_div(y, bf_add(BF::int(1), root, w), w)
  }
  let y2 = bf_mul(y, y, w)
  let mut power = y
  let mut sum = y
  let mut k = 1
  while true {
    power = bf_mul(power, y2, w).neg()
    let t = bf_div_int(power, 2 * k + 1, w)
    if t.is_zero() || t.mag() < sum.mag() - w {
      break
    }
    sum = bf_add(sum, t, w)
    k += 1
  }
  let mut f = sum
  for _ in 0..<h {
    f = bf_mul(BF::int(2), f, w)
  }
  f.norm(p)
}

///|
fn bf_asin(x : BF, p : Int) -> BF raise BigFloatError {
  let w = p + 20
  let one_minus = bf_sub(BF::int(1), bf_mul(x, x, w), w)
  if one_minus.sign() < 0 {
    raise BigFloatError("asin and acos of a number outside [-1, 1] are not real")
  }
  if one_minus.is_zero() {
    let half_pi = bf_div_int(bf_pi(w), 2, w)
    return (if x.sign() < 0 { half_pi.neg() } else { half_pi }).norm(p)
  }
  bf_atan(bf_div(x, bf_sqrt(one_minus, w), w), p)
}

// --- Expressions ----------------------------------------------------------------

///|
fn bf_eval(e : Expr, p : Int) -> BF raise BigFloatError {
  let w = p + 5
  match e {
    Num(r) => bf_from_rational(r, p)
    Float(x) => bf_from_double(x, p)
    Const("pi") => bf_pi(p)
    Const("E") => bf_exp(BF::int(1), p)
    Const("euler_gamma") => bf_euler_gamma(p)
    Const(c) => raise BigFloatError("\{c} has no real value")
    Fn("bigfloat", [Num(m), Num(k)]) =>
      match k.to_int() {
        Some(k) => { m: m.num(), e: k }.norm(p)
        None => raise BigFloatError("bad number")
      }
    Add(ts) => {
      let mut s = BF::zero()
      for t in ts {
        s = bf_add(s, bf_eval(t, w), w)
      }
      s.norm(p)
    }
    Mul(fs) => {
      let mut s = BF::int(1)
      for f in fs {
        s = bf_mul(s, bf_eval(f, w), w)
      }
      s.norm(p)
    }
    Pow(Const("E"), x) => bf_exp(bf_eval(x, w), p)
    Pow(b, Num(q)) if q.is_integer() =>
      match q.to_int() {
        Some(n) => bf_pow_int(bf_eval(b, w + 5), n, p)
        None => raise BigFloatError("the exponent is too large")
      }
    Pow(b, Num(q)) if q == @num.Rational::frac(1, 2) => bf_sqrt(bf_eval(b, w), p)
    Pow(b, x) => {
      let bv = bf_eval(b, w)
      let xv = bf_eval(x, w)
      if bv.is_zero() {
        if xv.sign() > 0 {
          return BF::zero()
        }
        raise BigFloatError("0 to a power <= 0")
      }
      if bv.sign() < 0 {
        // A real root of a negative number: an odd denominator. With
        // principal_roots, the power is the principal (complex) value.
        match x {
          Num(q) if !q.den().is_even() && !principal_roots.val => {
            let v = bf_exp(bf_mul(xv, bf_log(bv.neg(), w), w), p)
            return if q.num().is_even() { v } else { v.neg() }
          }
          _ =>
            raise BigFloatError(
              "a negative number to a fractional power is not real",
            )
        }
      }
      bf_exp(bf_mul(xv, bf_log(bv, w + 5), w), p)
    }
    Fn(name, [arg]) => {
      let x = bf_eval(arg, w)
      match name {
        "sin" => bf_sincos(x, p).0
        "cos" => bf_sincos(x, p).1
        "tan" | "cot" | "sec" | "csc" => {
          let (s, c) = bf_sincos(x, w)
          match name {
            "tan" => bf_div(s, c, p)
            "cot" => bf_div(c, s, p)
            "sec" => bf_div(BF::int(1), c, p)
            _ => bf_div(BF::int(1), s, p)
          }
        }
        "atan" => bf_atan(x, p)
        "asin" => bf_asin(x, p)
        "acos" => bf_sub(bf_div_int(bf_pi(w), 2, w), bf_asin(x, w), w).norm(p)
        "acot" =>
          if x.is_zero() {
            bf_div_int(bf_pi(w), 2, p)
          } else {
            bf_atan(bf_div(BF::int(1), x, w), p)
          }
        "log" | "ln" => bf_log(x, p)
        "exp" => bf_exp(x, p)
        "sqrt" => bf_sqrt(x, p)
        "abs" => x.abs().norm(p)
        "sign" => BF::int(x.sign())
        "sinh" | "cosh" | "tanh" => {
          let ex = bf_exp(x, w)
          let emx = bf_div(BF::int(1), ex, w)
          let sh = bf_div_int(bf_sub(ex, emx, w), 2, w)
          let ch = bf_div_int(bf_add(ex, emx, w), 2, w)
          match name {
            "sinh" => sh.norm(p)
            "cosh" => ch.norm(p)
            _ => bf_div(sh, ch, p)
          }
        }
        "asinh" => {
          let ax = x.abs()
          let v = bf_log(
            bf_add(ax, bf_sqrt(bf_add(bf_mul(ax, ax, w), BF::int(1), w), w), w),
            p,
          )
          if x.sign() < 0 {
            v.neg()
          } else {
            v
          }
        }
        "acosh" =>
          bf_log(
            bf_add(x, bf_sqrt(bf_sub(bf_mul(x, x, w), BF::int(1), w), w), w),
            p,
          )
        "atanh" => {
          let q = bf_div(bf_add(BF::int(1), x, w), bf_sub(BF::int(1), x, w), w)
          bf_div_int(bf_log(q, w), 2, p)
        }
        _ =>
          match bf_special(name, [x], p) {
            Some(v) => v
            None =>
              raise BigFloatError("\{name} is not available at high precision")
          }
      }
    }
    Fn("log", [x, b]) => bf_div(bf_log(bf_eval(x, w), w), bf_log(bf_eval(b, w), w), p)
    Fn("atan2", [y, x]) => {
      let yv = bf_eval(y, w)
      let xv = bf_eval(x, w)
      if xv.sign() > 0 {
        bf_atan(bf_div(yv, xv, w), p)
      } else if xv.is_zero() {
        let h = bf_div_int(bf_pi(w), 2, w)
        (if yv.sign() < 0 { h.neg() } else { h }).norm(p)
      } else {
        let a = bf_atan(bf_div(yv, xv, w), w)
        let pi = bf_pi(w)
        (if yv.sign() < 0 { bf_sub(a, pi, w) } else { bf_add(a, pi, w) }).norm(p)
      }
    }
    Fn(name, args) => {
      let vs = args.map(a => bf_eval(a, w))
      match bf_special(name, vs, p) {
        Some(v) => v
        None => raise BigFloatError("\{name} is not available at high precision")
      }
    }
    _ => raise BigFloatError("\{to_text(e)} is not a real number")
  }
}

///|
/// x rounded to d significant digits.
fn BF::round_digits(self : BF, d : Int) -> BF {
  let n = ndigits(self.m)
  if n <= d {
    // Pad with zeros: the value is known to d digits.
    return { m: self.m * pow10(d - n), e: self.e - (d - n) }
  }
  let unit = pow10(n - d)
  let (q, r) = self.m.abs().tdivrem(unit)
  let mut q = if r * iint(2) >= unit { q + iint(1) } else { q }
  let mut e = self.e + n - d
  if ndigits(q) > d {
    q = q.tdivrem(iint(10)).0
    e += 1
  }
  { m: if self.m.is_neg() { q.neg() } else { q }, e }
}

///|
fn bf_to_expr(v : BF) -> Expr {
  if v.m.is_zero() {
    return Num(@num.Rational::zero())
  }
  let f = Fn("bigfloat", [Num(@num.Rational::from_integer(v.m.abs())), Expr::int(v.e)])
  if v.m.is_neg() {
    Mul([Num(@num.Rational::from_int(-1)), f])
  } else {
    f
  }
}

///|
/// The value of a closed expression to d significant digits: computed at
/// two working precisions, more if they disagree, until they agree on d + 2
/// digits.
fn high_value(e : Expr, d : Int) -> Expr raise BigFloatError {
  match e {
    Num(r) if r.is_zero() => return e
    _ => ()
  }
  let mut p = d + 12
  let mut prev = bf_eval(e, p)
  let limit = 4 * d + 400
  while p <= limit {
    p = 2 * p
    let cur = bf_eval(e, p)
    if cur.is_zero() && prev.is_zero() {
      return Num(@num.Rational::zero())
    }
    let diff = bf_sub(cur, prev, p)
    if diff.is_zero() || diff.mag() <= cur.mag() - d - 2 {
      return bf_to_expr(cur.round_digits(d))
    }
    prev = cur
  }
  // Every precision tried gives a different value close to 0: the value is
  // probably 0, which N cannot tell apart from a very small number.
  if prev.mag() < -(p / 2) {
    return Num(@num.Rational::zero())
  }
  raise BigFloatError("could not compute \{d} correct digits")
}

///|
/// When set, a negative number to a fractional power is not real, as in
/// the rest of the system ((-8)^(1/3) is 1 + sqrt(3)*I), instead of the
/// real root that numeric evaluation gives for an odd denominator.
pub let principal_roots : Ref[Bool] = { val: false }

///|
/// N(e, digits): closed parts of e to the given number of significant
/// digits; symbols stay symbolic.
pub fn high_precision(e : Expr, digits : Int) -> Expr raise BigFloatError {
  match e {
    List(xs) => return List(xs.map(x => high_precision(x, digits)))
    Rel(op, a, b) => return Rel(op, high_precision(a, digits), high_precision(b, digits))
    Bool(_) | Str(_) | Sym(_) => return e
    _ => ()
  }
  if free_symbols(e).length() == 0 {
    return high_value(e, digits)
  }
  match e {
    Add(ts) => add(ts.map(t => high_precision(t, digits)))
    Mul(fs) => mul(fs.map(f => high_precision(f, digits)))
    Pow(b, Num(q)) if q.is_integer() => pow(high_precision(b, digits), Num(q))
    Pow(b, x) => pow(high_precision(b, digits), high_precision(x, digits))
    Fn(name, args) => Fn(name, args.map(a => high_precision(a, digits)))
    _ => e
  }
}

///|
/// The digits of a bigfloat mantissa m * 10^k, as shown.
pub fn format_bigfloat(m : @num.Integer, k : Int) -> String {
  let ds = m.abs().to_string()
  let d = ds.length()
  // pos: the number of digits before the decimal point.
  let pos = d + k
  let body = if pos > d || pos <= -6 {
    let rest = ds.view(start_offset=1).to_string()
    let mant = if rest.is_empty() { ds } else { ds.view(end_offset=1).to_string() + "." + rest }
    "\{mant}e\{pos - 1}"
  } else if pos <= 0 {
    "0." + String::make(-pos, '0') + ds
  } else if pos == d {
    ds + ".0"
  } else {
    ds.view(end_offset=pos).to_string() + "." + ds.view(start_offset=pos).to_string()
  }
  if m.is_neg() {
    "-" + body
  } else {
    body
  }
}

///|
/// The double nearest to a bigfloat m * 10^k.
pub fn bigfloat_to_double(m : @num.Integer, k : Int) -> Double {
  ({ m, e: k } : BF).to_double()
}

///|
fn bigfloat_digits(e : Expr) -> Int? {
  match e {
    Fn("bigfloat", [Num(m), _]) => Some(ndigits(m.num()))
    _ => {
      let mut best : Int? = None
      for c in e.args() {
        match (bigfloat_digits(c), best) {
          (Some(d), None) => best = Some(d)
          (Some(d), Some(b)) if d < b => best = Some(d)
          _ => ()
        }
      }
      best
    }
  }
}

///|
fn has_float(e : Expr) -> Bool {
  match e {
    Float(_) => true
    _ => e.args().iter().any(has_float)
  }
}

///|
fn is_bigfloat_leaf(e : Expr) -> Bool {
  match e {
    Fn("bigfloat", _) => true
    Mul([Num(r), Fn("bigfloat", _)]) => r.is_minus_one()
    _ => false
  }
}

///|
/// floor, ceil, round or trunc of x, a value known to d significant digits.
fn bf_to_integer(x : BF, d : Int, name : String) -> @num.Integer raise BigFloatError {
  if x.e >= 0 {
    return x.m * pow10(x.e)
  }
  if x.mag() > d {
    raise BigFloatError(
      "\{name}: the number has more than \{d} digits before the point, but only \{d} are known",
    )
  }
  let unit = pow10(-x.e)
  let (q, r) = x.m.tdivrem(unit)
  if r.is_zero() {
    return q
  }
  let one = iint(1)
  match name {
    "floor" => if x.m.is_neg() { q - one } else { q }
    "ceil" => if x.m.is_neg() { q } else { q + one }
    "trunc" => q
    _ => {
      // Half away from zero, like round on exact numbers.
      let twice = r.abs() * iint(2)
      if twice >= unit {
        if x.m.is_neg() { q - one } else { q + one }
      } else {
        q
      }
    }
  }
}

///|
/// floor(x) and the like for a closed x with a high-precision number in it,
/// to the precision of that number. None when x has none, or a float.
fn bigfloat_integer_part(name : String, x : Expr) -> Expr? {
  guard bigfloat_digits(x) is Some(d) && !has_float(x) && !has(x, Const("I")) else {
    return None
  }
  let v = bf_to_integer(bf_eval(x, d + 12), d, name) catch { _ => return None }
  Some(Num(@num.Rational::from_integer(v)))
}

///|
/// Arithmetic on high-precision numbers: a closed expression that contains
/// one, such as N(pi, 30)^2 or sin(N(1, 30)), is evaluated at the smallest
/// precision among its numbers. With a machine float it becomes a float.
pub fn settle_bigfloats(e : Expr) -> Expr raise BigFloatError {
  let d = match bigfloat_digits(e) {
    Some(d) => d
    None => return e
  }
  fn go(x : Expr) -> Expr raise BigFloatError {
    if bigfloat_digits(x) is None || is_bigfloat_leaf(x) {
      return x
    }
    match x {
      List(_) | Rel(_, _, _) => ()
      Fn(("floor" | "ceil" | "round" | "trunc") as name, [arg]) if free_symbols(
          arg,
        ).length() ==
        0 &&
        !has(arg, Const("I")) &&
        !has_float(arg) => return Num(@num.Rational::from_integer(bf_to_integer(bf_eval(arg, d + 12), d, name)))
      _ =>
        if free_symbols(x).length() == 0 && !has(x, Const("I")) {
          return if has_float(x) { evalf(x) } else { high_value(x, d) }
        }
    }
    match x {
      Add(ts) => add(ts.map(go))
      Mul(fs) => mul(fs.map(go))
      Pow(b, y) => pow(go(b), go(y))
      Fn(name, args) => Fn(name, args.map(go))
      List(xs) => List(xs.map(go))
      Rel(op, a, b) => Rel(op, go(a), go(b))
      _ => x
    }
  }
  go(e)
}

///|
/// An approximation of a closed real expression with about `digits`
/// significant digits, as an exact rational (a decimal fraction). Floats
/// are taken as shown: 0.1 is 1/10. Not verified: compare two precisions
/// to know which digits are right.
pub fn decimal_approximation(
  e : Expr,
  digits : Int,
) -> @num.Rational raise BigFloatError {
  let v = bf_eval(e, digits)
  if v.e >= 0 {
    @num.Rational::from_integer(v.m * pow10(v.e))
  } else {
    @num.Rational::new(v.m, pow10(-v.e))
  }
}

///|
/// The real value of a closed expression, computed once with p working
/// digits, as (sign, decimal magnitude): |e| is in [10^(mag - 1), 10^mag),
/// and the sign is 0 for 0. Raises when e has no real value, such as the
/// square root of a negative number, or a function the bigfloat code does
/// not know. Used by the derivation checker to test that a difference
/// vanishes to many digits.
pub fn real_estimate(e : Expr, p : Int32) -> (Int32, Int32) raise BigFloatError {
  let v = bf_eval(e, p)
  (v.sign(), v.mag())
}
