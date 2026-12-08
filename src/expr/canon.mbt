// Canonicalizing constructors. Every expression built through these
// functions is in canonical form; algorithms should never build `Add`,
// `Mul` or `Pow` nodes directly.

///|
pub fn add(terms : Array[Expr]) -> Expr {
  // Fast paths.
  if terms.length() == 0 {
    return zero
  }
  if terms.length() == 1 {
    return terms[0]
  }
  let mut coef : Coef = Q(@num.Rational::zero())
  let collected : Map[Expr, Coef] = Map([])
  let mut pos_inf = false
  let mut neg_inf = false
  let mut special : Expr? = None
  fn visit(t : Expr) -> Unit {
    match t {
      Add(xs) =>
        for x in xs {
          visit(x)
        }
      Num(_) | Float(_) => coef = coef.add(Coef::of(t).unwrap())
      Const("oo") => pos_inf = true
      Const("-oo") => neg_inf = true
      Const("zoo") | Const("nan") => special = Some(t)
      List(_) | Rel(_, _, _) | Bool(_) | Str(_) => special = Some(nan)
      _ => {
        let (c, rest) = t.split_coef()
        match collected.get(rest) {
          Some(c0) => collected[rest] = c0.add(c)
          None => collected[rest] = c
        }
      }
    }
  }

  for t in terms {
    visit(t)
  }
  if special is Some(s) {
    return s
  }
  if pos_inf && neg_inf {
    return nan
  }
  if pos_inf {
    return infinity
  }
  if neg_inf {
    return neg_infinity
  }
  let mut out : Array[Expr] = []
  for rest, c in collected {
    if c.is_zero() {
      continue
    }
    out.push(make_term(c, rest))
  }
  // A float makes the closed real terms float too: sqrt(2) + 1.0 = 2.414...
  if coef is F(_) {
    let kept : Array[Expr] = []
    for t in out {
      match real_value(t) {
        Some(v) => coef = coef.add(F(v))
        None => kept.push(t)
      }
    }
    out = kept
  }
  out.sort_by(cmp)
  if !coef.is_zero() || (coef is F(_) && out.length() == 0) {
    out.insert(0, coef.to_expr())
  }
  match out.length() {
    0 => zero
    1 => out[0]
    _ => Add(out)
  }
}

///|
/// Builds c * rest for a canonical, coefficient-free `rest`.
fn make_term(c : Coef, rest : Expr) -> Expr {
  if c.is_one() {
    return rest
  }
  if rest.is_one() {
    return c.to_expr()
  }
  match rest {
    Mul(fs) => {
      let out = [c.to_expr()]
      out.push_iter(fs.iter())
      Mul(out)
    }
    Add(_) => mul([c.to_expr(), rest])
    _ => Mul([c.to_expr(), rest])
  }
}

///|
pub fn add2(a : Expr, b : Expr) -> Expr {
  add([a, b])
}

///|
pub fn neg(a : Expr) -> Expr {
  mul([minus_one, a])
}

///|
pub fn sub(a : Expr, b : Expr) -> Expr {
  add([a, neg(b)])
}

///|
pub fn mul2(a : Expr, b : Expr) -> Expr {
  mul([a, b])
}

///|
pub fn div(a : Expr, b : Expr) -> Expr {
  mul([a, pow(b, minus_one)])
}

///|
pub fn mul(factors : Array[Expr]) -> Expr {
  if factors.length() == 0 {
    return one
  }
  if factors.length() == 1 {
    return factors[0]
  }
  let mut coef : Coef = Q(@num.Rational::one())
  let bases : Map[Expr, Array[Expr]] = Map([])
  let mut inf_sign = 0
  let mut has_inf = false
  let mut special : Expr? = None
  fn visit(f : Expr) -> Unit {
    match f {
      Mul(xs) =>
        for x in xs {
          visit(x)
        }
      Num(_) | Float(_) => coef = coef.mul(Coef::of(f).unwrap())
      Const("oo") | Const("-oo") => {
        has_inf = true
        inf_sign = if inf_sign == 0 { 1 } else { inf_sign }
        if f is Const("-oo") {
          inf_sign = -inf_sign
        }
      }
      Const("zoo") | Const("nan") => special = Some(f)
      List(_) | Rel(_, _, _) | Bool(_) | Str(_) => special = Some(nan)
      _ => {
        let (b, e) = f.base_exp()
        match bases.get(b) {
          Some(es) => es.push(e)
          None => bases[b] = [e]
        }
      }
    }
  }

  for f in factors {
    visit(f)
  }
  if special is Some(s) {
    return s
  }
  if has_inf {
    if coef.is_zero() {
      return nan
    }
    let s = coef.sign() * inf_sign
    let rest : Array[Expr] = []
    for b, es in bases {
      rest.push(pow(b, add(es)))
    }
    let inf = if s >= 0 { infinity } else { neg_infinity }
    if rest.length() == 0 {
      return inf
    }
    rest.sort_by(cmp)
    rest.insert(0, inf)
    return Mul(rest)
  }
  if coef.is_zero() {
    return coef.to_expr()
  }
  // Combine exponents per base.
  let out : Array[Expr] = []
  let mut changed = false
  // Numeric bases with equal rational exponents merge: 2^(1/2)*3^(1/2).
  let num_by_exp : Map[Expr, @num.Rational] = Map([])
  for b, es in bases {
    let e = add(es)
    match (b, e) {
      (Num(r), Num(q)) if !q.is_integer() && es.length() == 1 && !r.is_neg() =>
        match num_by_exp.get(e) {
          Some(r0) => {
            num_by_exp[e] = r0 * r
            changed = true
          }
          None => num_by_exp[e] = r
        }
      _ => {
        let p = pow(b, e)
        match p {
          Num(_) | Float(_) => {
            coef = coef.mul(Coef::of(p).unwrap())
            changed = true
          }
          Mul(_) => {
            out.push(p)
            changed = true
          }
          _ => if !p.is_one() { out.push(p) }
        }
      }
    }
  }
  for e, r in num_by_exp {
    out.push(if changed { pow(Num(r), e) } else { Pow(Num(r), e) })
  }
  if changed {
    if !coef.is_one() {
      out.push(coef.to_expr())
    }
    return mul(out)
  }
  if coef.is_zero() {
    return zero
  }
  // A float coefficient absorbs the closed real factors: 2.0*pi = 6.28...
  if coef is F(_) && out.iter().any(f => real_value(f) is Some(_)) {
    let kept : Array[Expr] = []
    for f in out {
      match real_value(f) {
        Some(v) => coef = coef.mul(F(v))
        None => kept.push(f)
      }
    }
    kept.push(coef.to_expr())
    return mul(kept)
  }
  // Distribute a rational coefficient over a single sum: 2*(x+1) = 2*x+2.
  if out.length() == 1 && out[0] is Add(ts) && coef is Q(_) && !coef.is_one() {
    return add(ts.map(t => mul([coef.to_expr(), t])))
  }
  out.sort_by(cmp)
  if !coef.is_one() {
    out.insert(0, coef.to_expr())
  }
  match out.length() {
    0 => coef.to_expr()
    1 => out[0]
    _ => Mul(out)
  }
}

///|
pub fn pow(b : Expr, e : Expr) -> Expr {
  match (b, e) {
    (_, Num(q)) if q.is_zero() => one
    (_, Num(q)) if q.is_one() => b
    (Num(r), _) if r.is_one() => one
    (Const("nan"), _) | (_, Const("nan")) => nan
    (Num(r), Num(q)) => rational_pow(r, q)
    (Float(x), Num(q)) => float_pow(x, q.to_double(), b, e)
    (Num(r), Float(y)) => float_pow(r.to_double(), y, b, e)
    (Float(x), Float(y)) => float_pow(x, y, b, e)
    // A closed real base with a float exponent: pi^2.0 = 9.869...
    (_, Float(y)) if real_value(b) is Some(x) => float_pow(x, y, b, e)
    (Num(r), _) if r.is_zero() =>
      if e.is_negative_term() {
        complex_infinity
      } else {
        Pow(b, e)
      }
    // A float complex base to a large integer power, (1.0 + 0.002*I)^1000000:
    // smaller powers are multiplied out exactly elsewhere.
    (Add(_), Num(q)) if q.is_integer() &&
      q.num().bit_length() > 12 &&
      inexact_complex_value(b) is Some(z) => {
      let v = cpow(z, cx(q.to_double(), 0.0))
      if v.is_nan() || v.re.is_inf() || v.im.is_inf() {
        Pow(b, e)
      } else {
        cpx_to_expr(v)
      }
    }
    (Const("I"), Num(q)) if q.is_integer() =>
      match q.num().fmod(@num.Integer::from_int(4)).to_int() {
        Some(0) => one
        Some(1) => imag
        Some(2) => minus_one
        _ => neg(imag)
      }
    (Const("oo"), _) =>
      if e.is_negative_term() {
        zero
      } else if e.is_number() {
        infinity
      } else {
        Pow(b, e)
      }
    (Const("E"), Fn("log", [x])) => x
    (Const("E"), Const("-oo")) => zero
    (Const("E"), Const("oo")) => infinity
    (Const("E"), _) =>
      match euler(e) {
        Some(v) => v
        None => Pow(b, e)
      }
    (Pow(c, d), Num(q)) if q.is_integer() => pow(c, mul([d, e]))
    (Mul(fs), Num(q)) if q.is_integer() => mul(fs.map(f => pow(f, e)))
    (Mul(fs), Num(_)) =>
      // Pull positive rational factors out of the radical.
      match fs[0] {
        Num(c) if !c.is_neg() => {
          let rest = Mul(fs[1:].to_owned()) |> fix_single
          mul([rational_pow(c, e.as_rational().unwrap()), pow(rest, e)])
        }
        Num(c) if c.is_minus_one() => Pow(b, e)
        Num(c) => {
          let rest = mul([minus_one].iter().concat(fs[1:].iter()).collect())
          mul([rational_pow(c.neg(), e.as_rational().unwrap()), pow(rest, e)])
        }
        _ => Pow(b, e)
      }
    _ => Pow(b, e)
  }
}

///|
fn fix_single(e : Expr) -> Expr {
  match e {
    Mul([x]) => x
    _ => e
  }
}

///|
/// exp(r*I*pi) for simple rationals r.
fn euler(e : Expr) -> Expr? {
  let (c, rest) = e.split_coef()
  guard c is Q(r) else { return None }
  let target = Mul([imag, pi])
  if rest != target {
    return None
  }
  // r mod 2
  let two_r = r * @num.Rational::from_int(2)
  if !two_r.is_integer() {
    return None
  }
  match two_r.num().fmod(@num.Integer::from_int(4)).to_int() {
    Some(0) => Some(one)
    Some(1) => Some(imag)
    Some(2) => Some(minus_one)
    _ => Some(neg(imag))
  }
}

///|
fn float_pow(x : Double, y : Double, b : Expr, e : Expr) -> Expr {
  if x < 0.0 && y != y.floor() {
    // Complex result: keep it symbolic unless the exponent is 1/2.
    if y == 0.5 {
      return mul([Float((-x).sqrt()), imag])
    }
    return Pow(b, e)
  }
  Float(@math.pow(x, y))
}

///|
let pow_size_limit : Int32 = 1000000

///|
/// r^q for rationals, extracting perfect powers from radicals.
pub fn rational_pow(r : @num.Rational, q : @num.Rational) -> Expr {
  if q.is_integer() {
    match q.to_int() {
      Some(n) => {
        let bits = Int32::max(r.num().bit_length(), r.den().bit_length())
        if n.abs().to_double() * bits.to_double() > pow_size_limit.to_double() {
          return Pow(Num(r), Num(q))
        }
        if n < 0 && r.is_zero() {
          return complex_infinity
        }
        return Num(r.pow(n))
      }
      None => return Pow(Num(r), Num(q))
    }
  }
  if r.is_zero() {
    return if q.is_neg() { complex_infinity } else { zero }
  }
  if r.is_neg() {
    // (-r)^q = (-1)^q * r^q, with q reduced into [0, 2).
    let two = @num.Rational::from_int(2)
    let k = (q / two).floor()
    let qr = q - two * @num.Rational::from_integer(k)
    let (sign_flip, qr) = if qr >= @num.Rational::one() {
      (true, qr - @num.Rational::one())
    } else {
      (false, qr)
    }
    let sign = if qr.den() == @num.Integer::from_int(2) {
      // (-1)^(1/2) = I
      imag
    } else {
      Pow(minus_one, Num(qr))
    }
    let parts = [sign]
    if sign_flip {
      parts.push(minus_one)
    }
    if !r.is_minus_one() {
      parts.push(rational_pow(r.neg(), q))
    }
    return mul(parts)
  }
  if !r.den().is_one() {
    // (n/d)^q = n^q * d^(-q); d^(-q) is rationalized by integer_pow.
    return mul([integer_pow(r.num(), q), integer_pow(r.den(), q.neg())])
  }
  integer_pow(r.num(), q)
}

///|
/// n^q for a positive integer n and non-integer rational q.
fn integer_pow(n : @num.Integer, q : @num.Rational) -> Expr {
  if n.is_one() {
    return one
  }
  if q.is_integer() {
    return rational_pow(@num.Rational::from_integer(n), q)
  }
  // q = k + a/m with 0 < a/m < 1
  let k = q.floor()
  let frac = q - @num.Rational::from_integer(k)
  let m = frac.den()
  let a = frac.num()
  guard m.to_int() is Some(mi) && a.to_int() is Some(ai) else {
    return Pow(Num(@num.Rational::from_integer(n)), Num(q))
  }
  let (fs, rest) = n.factor_trial(1000)
  // outside * prod p^(j/m) grouped by j.
  let mut outside = @num.Integer::one()
  let groups : Map[Int32, @num.Integer] = Map([])
  for pk in fs {
    let (p, e) = pk
    let total = e * ai
    outside = outside * p.pow(total / mi)
    let j = total % mi
    if j != 0 {
      groups[j] = groups.get(j).unwrap_or(@num.Integer::one()) * p
    }
  }
  // Unfactored part: rest^(a/m), in the same factor as the primes with
  // that exponent. Two numeric powers with one exponent would be merged by
  // `mul` and split again here, forever.
  if !rest.is_one() {
    groups[ai] = groups.get(ai).unwrap_or(@num.Integer::one()) * rest
  }
  let factors : Array[Expr] = []
  for j, base in groups {
    factors.push(
      Pow(
        Num(@num.Rational::from_integer(base)),
        Num(@num.Rational::frac(j, mi)),
      ),
    )
  }
  let kpart = match k.to_int() {
    Some(ki) =>
      rational_pow(@num.Rational::from_integer(n), @num.Rational::from_int(ki))
    None =>
      Pow(
        Num(@num.Rational::from_integer(n)),
        Num(@num.Rational::from_integer(k)),
      )
  }
  factors.sort_by(cmp)
  let radical = match factors.length() {
    0 => one
    1 => factors[0]
    _ => Mul(factors)
  }
  // Assemble without re-entering mul on the radical part to avoid loops.
  let c = mul([kpart, Num(@num.Rational::from_integer(outside))])
  if radical.is_one() {
    return c
  }
  match c {
    Num(cr) =>
      if cr.is_one() {
        radical
      } else {
        match radical {
          Mul(rs) => Mul([c].iter().concat(rs.iter()).collect())
          _ => Mul([c, radical])
        }
      }
    _ => Mul([c, radical])
  }
}

///|
pub fn sqrt(x : Expr) -> Expr {
  pow(x, half)
}

///|
pub fn exp(x : Expr) -> Expr {
  pow(e_const, x)
}

///|
pub fn rel(op : String, a : Expr, b : Expr) -> Expr {
  Rel(op, a, b)
}

///|
pub impl Add for Expr with fn add(a, b) {
  add([a, b])
}

///|
pub impl Sub for Expr with fn sub(a, b) {
  sub(a, b)
}

///|
pub impl Mul for Expr with fn mul(a, b) {
  mul([a, b])
}

///|
pub impl Div for Expr with fn div(a, b) {
  div(a, b)
}

///|
pub impl Neg for Expr with fn neg(a) {
  neg(a)
}

///|
/// The value of a closed expression that is a finite real number.
fn real_value(e : Expr) -> Double? {
  if e is (Num(_) | Float(_)) || free_symbols(e).length() > 0 {
    return None
  }
  match complex_value(e) {
    Some(z) if z.im == 0.0 && !z.re.is_nan() && !z.re.is_inf() => Some(z.re)
    _ => None
  }
}
