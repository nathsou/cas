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
fn infinite_sum(f : Expr, k : String, a : Expr) -> Expr? {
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
/// Numerical integration by tanh-sinh quadrature; handles endpoint
/// singularities and infinite intervals.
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
      return est
    }
    prev = est
    h = h / 2.0
  }
  prev
}
