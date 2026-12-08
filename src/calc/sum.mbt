// Symbolic summation and numerical quadrature.

///|
/// Bernoulli numbers B_0..B_n (with B_1 = +1/2).
fn bernoulli(n : Int32) -> Array[@num.Rational] {
  let b : Array[@num.Rational] = []
  for m in 0..<=n {
    // B_m = 1 - sum_{k<m} binom(m, k) B_k / (m - k + 1)
    let mut acc = @num.Rational::one()
    for k in 0..<m {
      let c = @num.Integer::binomial(
        @num.Integer::from_int(m),
        @num.Integer::from_int(k),
      )
      acc = acc -
        @num.Rational::from_integer(c) *
        b[k] *
        @num.Rational::frac(1, m - k + 1)
    }
    b.push(acc)
  }
  b
}

///|
/// S_p(n) = sum_{k=1}^{n} k^p as a polynomial in n.
fn power_sum(p : Int32, n : Expr) -> Expr {
  let b = bernoulli(p)
  let terms : Array[Expr] = []
  for j in 0..<=p {
    let c = @num.Integer::binomial(
      @num.Integer::from_int(p + 1),
      @num.Integer::from_int(j),
    )
    terms.push(
      @expr.mul([
        Expr::Num(
          @num.Rational::from_integer(c) * b[j] * @num.Rational::frac(1, p + 1),
        ),
        @expr.pow(n, ex_int(p + 1 - j)),
      ]),
    )
  }
  @expr.add(terms)
}

///|
/// sum_{k=a}^{b} f.
pub fn summation(f : Expr, k : String, a : Expr, b : Expr) -> Expr {
  let ks = Expr::Sym(k)
  let unevaluated = Expr::Fn("Sum", [f, ks, a, b])
  if !@expr.has_symbol(f, k) {
    return @poly.factor(@expr.mul([f, @expr.add([b, @expr.neg(a), @expr.one])]))
  }
  // Small explicit ranges.
  match (a, b) {
    (Num(ra), Num(rb)) if ra.is_integer() && rb.is_integer() =>
      match (ra.to_int(), rb.to_int()) {
        (Some(ia), Some(ib)) if ib - ia <= 2000 => {
          let terms : Array[Expr] = []
          for i in ia..<=ib {
            terms.push(@expr.subs(f, ks, ex_int(i)))
          }
          return @poly.cancel(@expr.add(terms))
        }
        _ => ()
      }
    _ => ()
  }
  if b is Const("oo") {
    return match infinite_sum(f, k, a) {
      Some(r) => r
      None => unevaluated
    }
  }
  // Polynomial summand: Faulhaber.
  match @poly.coeffs_in(f, ks) {
    Some(cs) => {
      let am1 = @expr.sub(a, @expr.one)
      let terms : Array[Expr] = []
      for p, c in cs {
        if c.is_zero() {
          continue
        }
        let s = if p == 0 {
          @expr.sub(b, am1)
        } else {
          @expr.sub(power_sum(p, b), power_sum(p, am1))
        }
        terms.push(@expr.mul([c, s]))
      }
      return @poly.factor(@poly.expand(@expr.add(terms)))
    }
    None => ()
  }
  // Geometric: c * r^k.
  match geometric(f, k) {
    Some((c, r)) => {
      // c * (r^a - r^(b+1)) / (1 - r)
      let num = @expr.sub(
        @expr.pow(r, a),
        @expr.pow(r, @expr.add([b, @expr.one])),
      )
      return @poly.cancel(
        @expr.mul([c, num, @expr.pow(@expr.sub(@expr.one, r), @expr.minus_one)]),
      )
    }
    None => ()
  }
  unevaluated
}

///|
/// f = c * r^k with c, r free of k.
fn geometric(f : Expr, k : String) -> (Expr, Expr)? {
  let fs = match f {
    Mul(fs) => fs
    _ => [f]
  }
  let consts : Array[Expr] = []
  let mut r : Expr? = None
  for g in fs {
    if !@expr.has_symbol(g, k) {
      consts.push(g)
      continue
    }
    match g {
      Pow(base, e) if !@expr.has_symbol(base, k) =>
        match @poly.coeffs_in(e, Expr::Sym(k)) {
          Some([e0, e1]) => {
            consts.push(@expr.pow(base, e0))
            let rr = @expr.pow(base, e1)
            r = Some(
              match r {
                Some(r0) => @expr.mul([r0, rr])
                None => rr
              },
            )
          }
          _ => return None
        }
      _ => return None
    }
  }
  match r {
    Some(rr) => Some((@expr.mul(consts), rr))
    None => None
  }
}

///|
/// zeta(p) for p = 2, 4, 6, 8: a rational multiple of pi^p.
fn zeta_even(p : Int) -> Expr? {
  let c = match p {
    2 => Expr::rat(1, 6)
    4 => Expr::rat(1, 90)
    6 => Expr::rat(1, 945)
    8 => Expr::rat(1, 9450)
    _ => return None
  }
  Some(@expr.mul([c, @expr.pow(@expr.pi, ex_int(p))]))
}

///|
/// The exponent p of k^(-p), for a positive integer p.
fn inverse_power(e : Expr, k : String) -> Int? {
  match e {
    Pow(Sym(s), Num(q)) if s == k && q.is_integer() && q.is_neg() =>
      q.neg().to_int()
    _ => None
  }
}

///|
fn infinite_sum(f : Expr, k : String, a : Expr) -> Expr? {
  // Constant factors come out: sum(4/k^2) = 4 sum(1/k^2).
  if f is Mul(fs) {
    let consts = fs.filter(g => !@expr.has_symbol(g, k))
    if consts.length() > 0 && consts.length() < fs.length() {
      let rest = @expr.mul(fs.filter(g => @expr.has_symbol(g, k)))
      return infinite_sum(rest, k, a).map(s => @expr.mul([@expr.mul(consts), s]))
    }
  }
  if a.is_one() {
    // Alternating: sum (-1)^k/k^p = -(1 - 2^(1-p)) zeta(p), and -log(2)
    // for p = 1; (-1)^(k + c) is (-1)^c (-1)^k.
    match f {
      Mul([Pow(Num(m), e), g]) | Mul([g, Pow(Num(m), e)]) if m.is_minus_one() =>
        match (@poly.expand(@expr.sub(e, Sym(k))), inverse_power(g, k)) {
          (Num(c), Some(p)) if c.is_integer() => {
            let sign = if c.num().is_even() { @expr.one } else { @expr.minus_one }
            let eta = if p == 1 {
              Some(@expr.log(ex_int(2)))
            } else {
              zeta_even(p).map(z => @expr.mul([
                @expr.sub(@expr.one, @expr.pow(ex_int(2), ex_int(1 - p))),
                z,
              ]))
            }
            match eta {
              Some(v) => return Some(@expr.neg(@expr.mul([sign, v])))
              None => ()
            }
          }
          _ => ()
        }
      _ => ()
    }
  }
  // Odd terms: sum 1/(2k - 1)^p from 1 (or 1/(2k + 1)^p from 0) is
  // (1 - 2^-p) zeta(p).
  if a.is_one() || a.is_zero() {
    let first = if a.is_one() { @expr.minus_one } else { @expr.one }
    match f {
      Pow(base, Num(q)) if q.is_integer() &&
        q.is_neg() &&
        @poly.expand(@expr.sub(base, @expr.add([@expr.mul([ex_int(2), Sym(k)]), first]))).is_zero() =>
        match q.neg().to_int() {
          Some(p) =>
            match zeta_even(p) {
              Some(z) =>
                return Some(
                  @expr.mul([
                    @expr.sub(@expr.one, @expr.pow(ex_int(2), ex_int(-p))),
                    z,
                  ]),
                )
              None => ()
            }
          None => ()
        }
      _ => ()
    }
  }
  // Leibniz: sum (-1)^k/(2k + 1) = pi/4 and sum (-1)^k/(2k + 1)^3 = pi^3/32
  // from k = 0 (Dirichlet's beta at 1 and 3).
  if a.is_zero() {
    match f {
      Mul([Pow(Num(m), e), Pow(base, Num(q))])
      | Mul([Pow(base, Num(q)), Pow(Num(m), e)]) if m.is_minus_one() &&
        q.is_integer() &&
        @poly.expand(@expr.sub(base, @expr.add([@expr.mul([ex_int(2), Sym(k)]), @expr.one]))).is_zero() =>
        match (@poly.expand(@expr.sub(e, Sym(k))), q.neg().to_int()) {
          (Num(c), Some(p)) if c.is_integer() && (p == 1 || p == 3) => {
            let sign = if c.num().is_even() { @expr.one } else { @expr.minus_one }
            let beta = if p == 1 {
              @expr.mul([Expr::rat(1, 4), @expr.pi])
            } else {
              @expr.mul([Expr::rat(1, 32), @expr.pow(@expr.pi, ex_int(3))])
            }
            return Some(@expr.mul([sign, beta]))
          }
          _ => ()
        }
      _ => ()
    }
  }
  let ks = Expr::Sym(k)
  match geometric(f, k) {
    Some((c, r)) =>
      match @expr.to_double(@expr.evalf(r)) {
        Some(v) if v.abs() < 1.0 =>
          return Some(
            @poly.cancel(
              @expr.mul([
                c,
                @expr.pow(r, a),
                @expr.pow(@expr.sub(@expr.one, r), @expr.minus_one),
              ]),
            ),
          )
        Some(_) => return Some(@expr.infinity)
        None => ()
      }
    None => ()
  }
  // p-series sum 1/k^p from k = 1 with even p: zeta(p).
  if a.is_one() {
    match f {
      Pow(Sym(s), Num(q)) if s == k && q.is_integer() =>
        match q.to_int() {
          Some(-1) => return Some(@expr.infinity)
          Some(-2) =>
            return Some(
              @expr.mul([Expr::rat(1, 6), @expr.pow(@expr.pi, ex_int(2))]),
            )
          Some(-4) =>
            return Some(
              @expr.mul([Expr::rat(1, 90), @expr.pow(@expr.pi, ex_int(4))]),
            )
          Some(-6) =>
            return Some(
              @expr.mul([Expr::rat(1, 945), @expr.pow(@expr.pi, ex_int(6))]),
            )
          Some(-8) =>
            return Some(
              @expr.mul([Expr::rat(1, 9450), @expr.pow(@expr.pi, ex_int(8))]),
            )
          _ => ()
        }
      _ => ()
    }
  }
  // Exponential series: x^k / k!
  if a.is_zero() {
    let factors = match f {
      Mul(fs) => fs
      g => [g]
    }
    match factors {
      fs => {
        let mut fact = false
        let rest : Array[Expr] = []
        for g in fs {
          match g {
            Pow(Fn("factorial", [Sym(s)]), Num(q)) if s == k && q.is_minus_one() =>
              fact = true
            _ => rest.push(g)
          }
        }
        if fact && !@expr.has_symbol(@expr.mul(rest), k) {
          // c/k!: the series of c e.
          return Some(@expr.mul([@expr.mul(rest), @expr.exp(@expr.one)]))
        }
        if fact {
          match geometric(@expr.mul(rest), k) {
            Some((c, r)) => return Some(@expr.mul([c, @expr.exp(r)]))
            None => ()
          }
        }
      }
    }
  }
  // Divergence test: terms not tending to zero.
  let l = limit(f, k, @expr.infinity)
  if l.is_infinite() {
    return Some(
      if l is Const("-oo") {
        @expr.neg_infinity
      } else {
        @expr.infinity
      },
    )
  }
  ignore(ks)
  None
}

///|
/// Numerical integration. Two methods run, as they fail in different ways:
///
/// - tanh-sinh quadrature, which crowds its points toward the ends of the
///   interval and so handles endpoint singularities (1/sqrt(x), log(x)) to
///   full precision, but can step over a narrow peak inside a wide
///   interval;
/// - globally adaptive Gauss–Kronrod (7 and 15 points), which bisects the
///   subinterval with the largest error estimate until the estimates add
///   up to less than the tolerance, and so finds interior peaks.
///
/// When the two agree, tanh-sinh's value is kept; when they do not, the
/// Gauss–Kronrod value is, if its error estimate converged.
pub fn nintegrate(f : Expr, x : String, a : Expr, b : Expr) -> Double {
  let g = @expr.compile_real(@expr.evalf(f), x)
  let inf_a = a is Const("-oo")
  let inf_b = b is Const("oo")
  let av = if inf_a {
    0.0
  } else {
    @expr.to_double(@expr.evalf(a)).unwrap_or(@double.not_a_number)
  }
  let bv = if inf_b {
    0.0
  } else {
    @expr.to_double(@expr.evalf(b)).unwrap_or(@double.not_a_number)
  }
  let (ts, ts_ok) = tanh_sinh(g, inf_a, inf_b, av, bv)
  // Gauss–Kronrod on a finite interval of t, with x = x(t).
  let (gk, gk_ok) = if inf_a && inf_b {
    gauss_kronrod(
      t => {
        let d = 1.0 - t * t
        g(t / d) * (1.0 + t * t) / (d * d)
      },
      -1.0,
      1.0,
    )
  } else if inf_b {
    gauss_kronrod(t => g(av + t / (1.0 - t)) / ((1.0 - t) * (1.0 - t)), 0.0, 1.0)
  } else if inf_a {
    gauss_kronrod(t => g(bv - t / (1.0 - t)) / ((1.0 - t) * (1.0 - t)), 0.0, 1.0)
  } else {
    gauss_kronrod(g, av, bv)
  }
  if gk_ok &&
    (!ts_ok || (gk - ts).abs() > 1.0e-9 * Double::max(1.0, gk.abs())) {
    gk
  } else {
    ts
  }
}

///|
/// Tanh-sinh quadrature: the value, and whether successive halvings of
/// the step agreed.
fn tanh_sinh(
  g : (Double) -> Double,
  inf_a : Bool,
  inf_b : Bool,
  av : Double,
  bv : Double,
) -> (Double, Bool) {
  // Map t in (-1, 1) to x, returning (x, dx/dt).
  let map = fn(t : Double) -> (Double, Double) {
    if inf_a && inf_b {
      let d = 1.0 - t * t
      (t / d, (1.0 + t * t) / (d * d))
    } else if inf_b {
      let d = 1.0 - t
      (av + (1.0 + t) / d, 2.0 / (d * d))
    } else if inf_a {
      let d = 1.0 + t
      (bv - (1.0 - t) / d, 2.0 / (d * d))
    } else {
      let h = (bv - av) / 2.0
      (av + h * (t + 1.0), h)
    }
  }
  // Finite interval: distances to the endpoints computed without
  // cancellation, from s with t = tanh(s).
  let finite = !inf_a && !inf_b
  let half_pi = @expr.pi_double / 2.0
  let mut prev = @double.not_a_number
  let mut h = 1.0
  for level in 0..<10 {
    let mut sum = 0.0
    let n = (6.0 / h).to_int()
    for k = -n; k <= n; k = k + 1 {
      let tk = k.to_double() * h
      let s = half_pi * @math.sinh(tk)
      let t = @math.tanh(s)
      if t.abs() >= 1.0 && !finite {
        continue
      }
      let w = half_pi * @math.cosh(tk) / (@math.cosh(s) * @math.cosh(s))
      let (xv, dx) = if finite {
        let hh = (bv - av) / 2.0
        if s < 0.0 {
          (av + hh * 2.0 / (1.0 + @math.exp(-2.0 * s)), hh)
        } else {
          (bv - hh * 2.0 / (1.0 + @math.exp(2.0 * s)), hh)
        }
      } else {
        map(t)
      }
      let fv = g(xv)
      if fv.is_nan() || fv.is_inf() {
        continue
      }
      sum = sum + w * fv * dx
    }
    let est = sum * h
    if level > 2 && (est - prev).abs() <= 1.0e-12 * Double::max(1.0, est.abs()) {
      return (est, true)
    }
    prev = est
    h = h / 2.0
  }
  (prev, false)
}

///|
let gk_nodes : FixedArray[Double] = [
  0.991455371120812639206854697526329, 0.949107912342758524526189684047851, 0.864864423359769072789712788640926,
  0.741531185599394439863864773280788, 0.586087235467691130294144845693013, 0.405845151377397166906606412076961,
  0.207784955007898467600689403773245,
]

///|
let gk_weights : FixedArray[Double] = [
  0.022935322010529224963732008058970, 0.063092092629978553290700663189204, 0.104790010322250183839876322541518,
  0.140653259715525918745189590510238, 0.169004726639267902826583426598550, 0.190350578064785409913256402421014,
  0.204432940075298892414161999234649, 0.209482141084727828012999174891714,
]

///|
/// Weights of the 7-point Gauss rule, at the odd Kronrod nodes and the centre.
let gauss7_weights : FixedArray[Double] = [
  0.129484966168869693270611432679082, 0.279705391489276667901467771423780, 0.381830050505118944950369775488975,
  0.417959183673469387755102040816327,
]

///|
/// The 15-point Kronrod value on [a, b] and its error estimate, the
/// difference with the embedded 7-point Gauss value.
fn gk15(g : (Double) -> Double, a : Double, b : Double) -> (Double, Double) {
  let c = (a + b) / 2.0
  let h = (b - a) / 2.0
  // A point where the integrand is not finite, such as sin(x)/x at 0, is
  // replaced by a point very close to it.
  let at = fn(x : Double) {
    let v = g(x)
    if v.is_nan() || v.is_inf() {
      let w = g(x + 1.0e-9 * h)
      if w.is_nan() || w.is_inf() { 0.0 } else { w }
    } else {
      v
    }
  }
  let fc = at(c)
  let mut k = gk_weights[7] * fc
  let mut gs = gauss7_weights[3] * fc
  for j in 0..<7 {
    let d = h * gk_nodes[j]
    let s = at(c - d) + at(c + d)
    k = k + gk_weights[j] * s
    if j % 2 == 1 {
      gs = gs + gauss7_weights[j / 2] * s
    }
  }
  (k * h, ((k - gs) * h).abs())
}

///|
/// Globally adaptive Gauss–Kronrod on [a, b]: the value, and whether the
/// error estimate fell below the tolerance within 2000 subintervals.
fn gauss_kronrod(g : (Double) -> Double, a : Double, b : Double) -> (Double, Bool) {
  if a.is_nan() || b.is_nan() || a == b {
    return (0.0, a == b)
  }
  let los : Array[Double] = []
  let his : Array[Double] = []
  let vals : Array[Double] = []
  let errs : Array[Double] = []
  let push = fn(lo : Double, hi : Double) {
    let (v, e) = gk15(g, lo, hi)
    los.push(lo)
    his.push(hi)
    vals.push(v)
    errs.push(e)
  }
  // Start from 8 pieces, so that a narrow feature is less likely to fall
  // between the nodes of the first estimate.
  for i in 0..<8 {
    push(
      a + (b - a) * i.to_double() / 8.0,
      a + (b - a) * (i + 1).to_double() / 8.0,
    )
  }
  while true {
    let mut total = 0.0
    let mut err = 0.0
    let mut worst = 0
    for i in 0..<vals.length() {
      total = total + vals[i]
      err = err + errs[i]
      if errs[i] > errs[worst] {
        worst = i
      }
    }
    if total.is_nan() || total.is_inf() {
      return (total, false)
    }
    if err <= Double::max(1.0e-15, 1.0e-13 * total.abs()) {
      return (total, true)
    }
    if vals.length() >= 2000 {
      return (total, false)
    }
    let lo = los[worst]
    let hi = his[worst]
    let mid = (lo + hi) / 2.0
    if mid <= lo || mid >= hi {
      return (total, false)
    }
    // The worst piece becomes its left half; the right half is added.
    let (v1, e1) = gk15(g, lo, mid)
    his[worst] = mid
    vals[worst] = v1
    errs[worst] = e1
    push(mid, hi)
  }
  (@double.not_a_number, false)
}
