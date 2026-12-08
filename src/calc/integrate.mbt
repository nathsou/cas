// Symbolic integration.

///|
/// Antiderivative of f with respect to x; unevaluated Integral if no method
/// applies.
pub fn integrate(f : Expr, x : String) -> Expr {
  match f {
    List(xs) => return List(xs.map(t => integrate(t, x)))
    Add(ts) => {
      // Integrate term by term, keeping failures unevaluated.
      let out : Array[Expr] = []
      let failed : Array[Expr] = []
      for t in ts {
        match integ(t, x, 0) {
          Some(r) => out.push(r)
          None => failed.push(t)
        }
      }
      if failed.length() > 0 {
        // Perhaps the failing terms integrate jointly.
        match integ(@expr.add(failed), x, 0) {
          Some(r) => out.push(r)
          None => out.push(Fn("Integral", [@expr.add(failed), Sym(x)]))
        }
      }
      return tidy(@expr.add(out))
    }
    _ => ()
  }
  match integ(f, x, 0) {
    Some(r) => tidy(r)
    None => Fn("Integral", [f, Sym(x)])
  }
}

///|
/// Light clean-up of results.
fn tidy(e : Expr) -> Expr {
  let c = @poly.cancel(e)
  if @expr.complexity(c) <= @expr.complexity(e) {
    c
  } else {
    e
  }
}

///|
/// Definite integral.
pub fn integrate_definite(f : Expr, x : String, a : Expr, b : Expr) -> Expr {
  let big_f = integrate(f, x)
  if @expr.has_fn(big_f, "Integral") {
    return Fn("Integral", [f, Sym(x), a, b])
  }
  let eval_at = fn(p : Expr, dir : String) -> Expr {
    let v = @poly.cancel(@expr.subs(big_f, Sym(x), p))
    if is_finite_value(v) {
      v
    } else {
      limit(big_f, x, p, dir~)
    }
  }
  let fb = eval_at(b, "-")
  let fa = eval_at(a, "+")
  if @expr.has_fn(fb, "Limit") || @expr.has_fn(fa, "Limit") {
    return Fn("Integral", [f, Sym(x), a, b])
  }
  let r = @expr.sub(fb, fa)
  if r.is_nan() {
    return Fn("Integral", [f, Sym(x), a, b])
  }
  tidy(r)
}

///|
/// u = a*x + b with a, b free of x and a != 0: returns (a, b).
fn linear_coeffs(u : Expr, x : String) -> (Expr, Expr)? {
  match @poly.coeffs_in(u, Sym(x)) {
    Some([b, a]) => Some((a, b))
    _ => None
  }
}

///|
/// Quadratic coefficients (A, B, C) of u = A x^2 + B x + C.
fn quadratic_coeffs(u : Expr, x : String) -> (Expr, Expr, Expr)? {
  match @poly.coeffs_in(u, Sym(x)) {
    Some([c, b, a]) => Some((a, b, c))
    _ => None
  }
}

///|
fn integ(f : Expr, x : String, depth : Int32) -> Expr? {
  if depth > 8 {
    return None
  }
  let xs = Expr::Sym(x)
  if !@expr.has_symbol(f, x) {
    return Some(@expr.mul([f, xs]))
  }
  match f {
    Add(ts) => {
      let out : Array[Expr] = []
      for t in ts {
        match integ(t, x, depth + 1) {
          Some(r) => out.push(r)
          None => return integ_hard(f, x, depth)
        }
      }
      return Some(@expr.add(out))
    }
    Mul(fs) => {
      let consts : Array[Expr] = []
      let rest : Array[Expr] = []
      for g in fs {
        if @expr.has_symbol(g, x) {
          rest.push(g)
        } else {
          consts.push(g)
        }
      }
      if consts.length() > 0 {
        return match integ(@expr.mul(rest), x, depth) {
          Some(r) => Some(@expr.mul([@expr.mul(consts), r]))
          None => None
        }
      }
    }
    _ => ()
  }
  match table(f, x) {
    Some(r) => return Some(r)
    None => ()
  }
  integ_hard(f, x, depth)
}

///|
fn integ_hard(f : Expr, x : String, depth : Int32) -> Expr? {
  match rational_integrate(f, x) {
    Some(r) => return Some(r)
    None => ()
  }
  match substitution(f, x, depth) {
    Some(r) => return Some(r)
    None => ()
  }
  if is_trig_exp_poly(f, x) &&
    (has_trig(f) || @expr.has_fn(f, "sinh") || @expr.has_fn(f, "cosh")) {
    match linearize_integrate(f, x) {
      Some(r) => return Some(r)
      None => ()
    }
  }
  match by_parts(f, x, depth) {
    Some(r) => return Some(r)
    None => ()
  }
  if is_trig_exp_poly(f, x) {
    match linearize_integrate(f, x) {
      Some(r) => return Some(r)
      None => ()
    }
  }
  // Last resort: expand and integrate term by term.
  let ex = @poly.expand(f)
  if ex != f && ex is Add(_) {
    return integ(ex, x, depth + 1)
  }
  // Rewrite tan/sec/... into sin and cos.
  let r = rewrite_sin_cos(f)
  if r != f {
    return integ(@poly.cancel(r), x, depth + 1)
  }
  None
}

///|
fn has_trig(f : Expr) -> Bool {
  @expr.has_fn(f, "sin") || @expr.has_fn(f, "cos")
}

///|
fn rewrite_sin_cos(e : Expr) -> Expr {
  @expr.transform(e, fn(t) {
    match t {
      Fn("tan", [u]) => @expr.div(@expr.sin(u), @expr.cos(u))
      Fn("cot", [u]) => @expr.div(@expr.cos(u), @expr.sin(u))
      Fn("sec", [u]) => @expr.div(@expr.one, @expr.cos(u))
      Fn("csc", [u]) => @expr.div(@expr.one, @expr.sin(u))
      _ => t
    }
  })
}

///|
/// Table of elementary antiderivatives with linear arguments.
fn table(f : Expr, x : String) -> Expr? {
  let xs = Expr::Sym(x)
  if f == xs {
    return Some(@expr.mul([@expr.half, @expr.pow(xs, ex_int(2))]))
  }
  match integral_function(f, x) {
    Some(r) => return Some(r)
    None => ()
  }
  match f {
    Pow(Const("E"), g) =>
      match linear_coeffs(g, x) {
        Some((a, _)) => Some(@expr.div(f, a))
        None =>
          // exp(-a x^2 + ...) via erf
          match quadratic_coeffs(g, x) {
            Some((qa, qb, qc)) if const_sign(qa) < 0 => {
              // -a(x + b/(2a))^2 + c + b^2/(4a)  with a = -qa > 0
              let a = @expr.neg(qa)
              let shift = @expr.div(qb, @expr.mul([ex_int(2), a]))
              let k = @expr.add([
                qc,
                @expr.div(@expr.pow(qb, ex_int(2)), @expr.mul([ex_int(4), a])),
              ])
              Some(
                @expr.mul([
                  @expr.half,
                  @expr.sqrt(@expr.div(@expr.pi, a)),
                  @expr.exp(k),
                  @expr.func("erf", [
                    @expr.mul([@expr.sqrt(a), @expr.sub(xs, shift)]),
                  ]),
                ]),
              )
            }
            _ => None
          }
      }
    Pow(b, n) if !@expr.has_symbol(n, x) =>
      match linear_coeffs(b, x) {
        Some((a, _)) =>
          if n.is_minus_one() {
            Some(@expr.div(@expr.log(b), a))
          } else {
            let n1 = @expr.add([n, @expr.one])
            Some(@expr.div(@expr.pow(b, n1), @expr.mul([n1, a])))
          }
        None =>
          match (b, n) {
            (Fn("cos", [u]), Num(q)) if q == @num.Rational::from_int(-2) =>
              match linear_coeffs(u, x) {
                Some((a, _)) => Some(@expr.div(@expr.tan(u), a))
                None => None
              }
            (Fn("sin", [u]), Num(q)) if q == @num.Rational::from_int(-2) =>
              match linear_coeffs(u, x) {
                Some((a, _)) =>
                  Some(@expr.neg(@expr.div(@expr.func("cot", [u]), a)))
                None => None
              }
            (Fn("sec", [u]), Num(q)) if q == @num.Rational::from_int(2) =>
              match linear_coeffs(u, x) {
                Some((a, _)) => Some(@expr.div(@expr.tan(u), a))
                None => None
              }
            (Fn("csc", [u]), Num(q)) if q == @num.Rational::from_int(2) =>
              match linear_coeffs(u, x) {
                Some((a, _)) =>
                  Some(@expr.neg(@expr.div(@expr.func("cot", [u]), a)))
                None => None
              }
            (_, Num(q)) if q == @num.Rational::frac(-1, 2) =>
              inv_sqrt_quadratic(b, x)
            (_, Num(q)) if q == @num.Rational::frac(1, 2) =>
              sqrt_quadratic(b, x)
            _ => None
          }
      }
    Pow(c, g) if !@expr.has_symbol(c, x) =>
      // c^(a x + b)
      match linear_coeffs(g, x) {
        Some((a, _)) => Some(@expr.div(f, @expr.mul([a, @expr.log(c)])))
        None => None
      }
    Fn(name, [u]) =>
      match linear_coeffs(u, x) {
        Some((a, _)) => {
          let r = match name {
            "sin" => @expr.neg(@expr.cos(u))
            "cos" => @expr.sin(u)
            "tan" => @expr.neg(@expr.log(@expr.cos(u)))
            "cot" => @expr.log(@expr.sin(u))
            "sec" =>
              @expr.log(@expr.add([@expr.func("sec", [u]), @expr.tan(u)]))
            "csc" =>
              @expr.neg(
                @expr.log(
                  @expr.add([@expr.func("csc", [u]), @expr.func("cot", [u])]),
                ),
              )
            "sinh" => @expr.func("cosh", [u])
            "cosh" => @expr.func("sinh", [u])
            "tanh" => @expr.log(@expr.func("cosh", [u]))
            "log" => @expr.sub(@expr.mul([u, @expr.log(u)]), u)
            "asin" =>
              @expr.add([
                @expr.mul([u, @expr.func("asin", [u])]),
                @expr.sqrt(@expr.sub(@expr.one, @expr.pow(u, ex_int(2)))),
              ])
            "acos" =>
              @expr.sub(
                @expr.mul([u, @expr.func("acos", [u])]),
                @expr.sqrt(@expr.sub(@expr.one, @expr.pow(u, ex_int(2)))),
              )
            "atan" =>
              @expr.sub(
                @expr.mul([u, @expr.func("atan", [u])]),
                @expr.mul([
                  @expr.half,
                  @expr.log(@expr.add([@expr.one, @expr.pow(u, ex_int(2))])),
                ]),
              )
            "asinh" =>
              @expr.sub(
                @expr.mul([u, @expr.func("asinh", [u])]),
                @expr.sqrt(@expr.add([@expr.one, @expr.pow(u, ex_int(2))])),
              )
            "atanh" =>
              @expr.add([
                @expr.mul([u, @expr.func("atanh", [u])]),
                @expr.mul([
                  @expr.half,
                  @expr.log(@expr.sub(@expr.one, @expr.pow(u, ex_int(2)))),
                ]),
              ])
            "erf" =>
              @expr.add([
                @expr.mul([u, @expr.func("erf", [u])]),
                @expr.div(
                  @expr.exp(@expr.neg(@expr.pow(u, ex_int(2)))),
                  @expr.sqrt(@expr.pi),
                ),
              ])
            "abs" => @expr.mul([@expr.half, u, @expr.func("abs", [u])])
            "sign" => @expr.func("abs", [u])
            _ => return None
          }
          Some(@expr.div(r, a))
        }
        None => None
      }
    Mul([Fn("sec", [u]), Fn("tan", [v])]) if u == v =>
      match linear_coeffs(u, x) {
        Some((a, _)) => Some(@expr.div(@expr.func("sec", [u]), a))
        None => None
      }
    Mul([Fn("cot", [u]), Fn("csc", [v])]) if u == v =>
      match linear_coeffs(u, x) {
        Some((a, _)) => Some(@expr.neg(@expr.div(@expr.func("csc", [u]), a)))
        None => None
      }
    _ => None
  }
}

///|
/// Integral of 1/sqrt(A x^2 + B x + C).
fn inv_sqrt_quadratic(q : Expr, x : String) -> Expr? {
  guard quadratic_coeffs(q, x) is Some((a, b, c)) else { return None }
  let xs = Expr::Sym(x)
  let lin = @expr.add([@expr.mul([ex_int(2), a, xs]), b])
  let sa = const_sign(a)
  if sa > 0 {
    // log(2 sqrt(A) sqrt(Q) + 2 A x + B) / sqrt(A)
    if b.is_zero() && const_sign(c) > 0 {
      return Some(
        @expr.div(
          @expr.func("asinh", [@expr.mul([xs, @expr.sqrt(@expr.div(a, c))])]),
          @expr.sqrt(a),
        ),
      )
    }
    Some(
      @expr.div(
        @expr.log(
          @expr.add([@expr.mul([ex_int(2), @expr.sqrt(a), @expr.sqrt(q)]), lin]),
        ),
        @expr.sqrt(a),
      ),
    )
  } else if sa < 0 {
    // asin((-(2Ax + B)) / sqrt(B^2 - 4AC)) / sqrt(-A)
    let disc = @expr.sub(@expr.pow(b, ex_int(2)), @expr.mul([ex_int(4), a, c]))
    Some(
      @expr.div(
        @expr.func("asin", [@expr.div(@expr.neg(lin), @expr.sqrt(disc))]),
        @expr.sqrt(@expr.neg(a)),
      ),
    )
  } else {
    None
  }
}

///|
/// Integral of sqrt(A x^2 + C) for numeric A (B = 0).
fn sqrt_quadratic(q : Expr, x : String) -> Expr? {
  guard quadratic_coeffs(q, x) is Some((_, b, c)) else { return None }
  if !b.is_zero() {
    return None
  }
  let xs = Expr::Sym(x)
  // x sqrt(q)/2 + C/2 * integral 1/sqrt(q)
  match inv_sqrt_quadratic(q, x) {
    Some(i) =>
      Some(
        @expr.add([
          @expr.mul([@expr.half, xs, @expr.sqrt(q)]),
          @expr.mul([@expr.half, c, i]),
        ]),
      )
    None => None
  }
}

// ---------------------------------------------------------------------------
// Rational functions

///|
fn rational_integrate(f : Expr, x : String) -> Expr? {
  let xs = Expr::Sym(x)
  let gens = @poly.find_gens(f)
  if gens.length() == 0 ||
    gens.iter().any(g => @expr.has_symbol(g, x) && g != xs) {
    return None
  }
  // Pure Q-coefficient case: full partial fractions.
  if gens.length() == 1 {
    return ratint_q(f, x)
  }
  // Parametric coefficients: denominators of degree <= 2 only.
  let (n, d) = @poly.cancel(f).numer_denom()
  guard @poly.coeffs_in(d, xs) is Some(dc) else { return None }
  guard @poly.coeffs_in(n, xs) is Some(_) else { return None }
  if dc.length() > 3 {
    return None
  }
  if dc.length() <= 1 {
    // Polynomial: power rule term by term.
    guard @poly.coeffs_in(@poly.expand(f), xs) is Some(cs) else { return None }
    return Some(
      @expr.add(
        cs.mapi((i, c) => {
          @expr.mul([c, @expr.pow(xs, ex_int(i + 1)), Expr::rat(1, i + 1)])
        }),
      ),
    )
  }
  guard @poly.poly_divide(n, d, xs) is Some((q, r)) else { return None }
  guard @poly.coeffs_in(q, xs) is Some(qc) else { return None }
  let poly_part = @expr.add(
    qc.mapi((i, c) => {
      @expr.mul([c, @expr.pow(xs, ex_int(i + 1)), Expr::rat(1, i + 1)])
    }),
  )
  guard @poly.coeffs_in(r, xs) is Some(rc) else { return None }
  let beta = if rc.length() > 0 { rc[0] } else { @expr.zero }
  let alpha = if rc.length() > 1 { rc[1] } else { @expr.zero }
  if dc.length() == 2 {
    // beta / (a x + b)
    return Some(
      @expr.add([
        poly_part,
        @expr.mul([beta, @expr.log(d), @expr.pow(dc[1], @expr.minus_one)]),
      ]),
    )
  }
  Some(
    @expr.add([
      poly_part,
      quadratic_piece(alpha, beta, dc[2], dc[1], dc[0], 1, xs),
    ]),
  )
}

///|
/// Integral of (alpha x + beta) / (A x^2 + B x + C)^j.
fn quadratic_piece(
  alpha : Expr,
  beta : Expr,
  a : Expr,
  b : Expr,
  c : Expr,
  j : Int32,
  xs : Expr,
) -> Expr {
  let q = @expr.add([
    @expr.mul([a, @expr.pow(xs, ex_int(2))]),
    @expr.mul([b, xs]),
    c,
  ])
  let two_a = @expr.mul([ex_int(2), a])
  // alpha/(2A) * integral (2Ax+B)/Q^j
  let k1 = @expr.div(alpha, two_a)
  let part1 = if alpha.is_zero() {
    @expr.zero
  } else if j == 1 {
    @expr.mul([k1, @expr.log(q)])
  } else {
    @expr.mul([k1, @expr.pow(q, ex_int(1 - j)), Expr::rat(1, 1 - j)])
  }
  // (beta - alpha B / (2A)) * I_j
  let k2 = @poly.cancel(
    @expr.sub(beta, @expr.mul([alpha, b, @expr.pow(two_a, @expr.minus_one)])),
  )
  let part2 = if k2.is_zero() {
    @expr.zero
  } else {
    @expr.mul([k2, inv_quadratic_power(a, b, c, j, xs)])
  }
  @expr.add([part1, part2])
}

///|
/// I_j = integral 1/(A x^2 + B x + C)^j.
fn inv_quadratic_power(
  a : Expr,
  b : Expr,
  c : Expr,
  j : Int32,
  xs : Expr,
) -> Expr {
  let q = @expr.add([
    @expr.mul([a, @expr.pow(xs, ex_int(2))]),
    @expr.mul([b, xs]),
    c,
  ])
  let lin = @expr.add([@expr.mul([ex_int(2), a, xs]), b])
  let d = @poly.cancel(
    @expr.sub(@expr.mul([ex_int(4), a, c]), @expr.pow(b, ex_int(2))),
  )
  if j == 1 {
    let sd = const_sign(d)
    if sd < 0 {
      // Real roots: logarithmic form.
      let r = @expr.sqrt(@expr.neg(d))
      return @expr.mul([
        @expr.pow(r, @expr.minus_one),
        @expr.log(@expr.div(@expr.sub(lin, r), @expr.add([lin, r]))),
      ])
    }
    let r = @expr.sqrt(d)
    return @expr.mul([
      ex_int(2),
      @expr.pow(r, @expr.minus_one),
      @expr.func("atan", [@expr.div(lin, r)]),
    ])
  }
  // I_j = lin / ((j-1) D Q^(j-1)) + 2A(2j-3)/((j-1) D) I_{j-1}
  let jm1 = ex_int(j - 1)
  @expr.add([
    @expr.mul([
      lin,
      @expr.pow(@expr.mul([jm1, d]), @expr.minus_one),
      @expr.pow(q, ex_int(1 - j)),
    ]),
    @expr.mul([
      ex_int(2),
      a,
      ex_int(2 * j - 3),
      @expr.pow(@expr.mul([jm1, d]), @expr.minus_one),
      inv_quadratic_power(a, b, c, j - 1, xs),
    ]),
  ])
}

///|
/// Rational function with rational coefficients: partial fractions over Q,
/// then term-wise integration (log/atan parts for linear and quadratic
/// factors).
fn ratint_q(f : Expr, x : String) -> Expr? {
  let xs = Expr::Sym(x)
  let gens = [xs]
  guard @poly.to_ratfunc(f, gens) is Some((n0, d0)) else { return None }
  let (n, d) = @poly.ratfunc_reduce(n0, d0)
  let out : Array[Expr] = []
  let lcd = d.lnum()
  let (q, r) = n.divrem(d.monic())
  // Polynomial part.
  match @poly.coeffs_in(@poly.from_poly(q.scale(lcd.inv()), gens), xs) {
    Some(cs) =>
      for i, c in cs {
        out.push(
          @expr.mul([c, @expr.pow(xs, ex_int(i + 1)), Expr::rat(1, i + 1)]),
        )
      }
    None => return None
  }
  if r.is_zero() {
    return Some(@expr.add(out))
  }
  let (c, fs) = @poly.factor_poly(d)
  let powers = fs.map(fk => fk.0.pow(fk.1))
  let cinv = Expr::Num(c.inv())
  for i, fk in fs {
    let (fpoly, k) = fk
    let pi = powers[i]
    let mut qi = @poly.pone
    for j, pj in powers {
      if j != i {
        qi = qi.mul(pj)
      }
    }
    let (_, s, _) = @poly.xgcd(qi, pi)
    let mut a = r.mul(s).divrem(pi).1
    let fcs = match @poly.coeffs_in(@poly.from_poly(fpoly, gens), xs) {
      Some(v) => v
      None => return None
    }
    for m in 0..<k {
      let (quot, am) = a.divrem(fpoly)
      a = quot
      if am.is_zero() {
        continue
      }
      let j = k - m
      let ac = match @poly.coeffs_in(@poly.from_poly(am, gens), xs) {
        Some(v) => v
        None => return None
      }
      let piece = match fcs.length() {
        2 => {
          // ac[0] / (fcs[1] x + fcs[0])^j
          let fe = @poly.from_poly(fpoly, gens)
          let num = ac[0]
          if j == 1 {
            @expr.mul([num, @expr.log(fe), @expr.pow(fcs[1], @expr.minus_one)])
          } else {
            @expr.mul([
              num,
              @expr.pow(fe, ex_int(1 - j)),
              @expr.pow(@expr.mul([fcs[1], ex_int(1 - j)]), @expr.minus_one),
            ])
          }
        }
        3 => {
          let alpha = if ac.length() > 1 { ac[1] } else { @expr.zero }
          let beta = if ac.length() > 0 { ac[0] } else { @expr.zero }
          quadratic_piece(alpha, beta, fcs[2], fcs[1], fcs[0], j, xs)
        }
        _ => {
          // Irreducible of degree >= 3: keep unevaluated.
          let fe = @poly.from_poly(fpoly, gens)
          Fn("Integral", [
            @expr.mul([@poly.from_poly(am, gens), @expr.pow(fe, ex_int(-j))]),
            xs,
          ])
        }
      }
      out.push(@expr.mul([cinv, piece]))
    }
  }
  Some(@expr.add(out))
}

// ---------------------------------------------------------------------------
// Products of polynomials, exponentials and sin/cos of linear arguments.

///|
fn is_trig_exp_poly(f : Expr, x : String) -> Bool {
  if !@expr.has_symbol(f, x) {
    return true
  }
  match f {
    Sym(_) => true
    Add(ts) | Mul(ts) => ts.iter().all(t => is_trig_exp_poly(t, x))
    Pow(Const("E"), g) => linear_coeffs(g, x) is Some(_)
    Pow(b, Num(q)) if q.is_integer() && !q.is_neg() => is_trig_exp_poly(b, x)
    Fn("sin" | "cos" | "sinh" | "cosh", [u]) => linear_coeffs(u, x) is Some(_)
    _ => false
  }
}

///|
fn linearize_integrate(f : Expr, x : String) -> Expr? {
  let xs = Expr::Sym(x)
  let g = @poly.expand(trig_to_exp(f))
  let terms = match g {
    Add(ts) => ts
    _ => [g]
  }
  let out : Array[Expr] = []
  for t in terms {
    // t = c * x^n * exp(k x + m)
    let fs = match t {
      Mul(fs) => fs
      _ => [t]
    }
    let mut n = 0
    let mut expo = @expr.zero
    let consts : Array[Expr] = []
    for factor in fs {
      match factor {
        Sym(s) if s == x => n += 1
        Pow(Sym(s), Num(q)) if s == x && q.is_integer() =>
          n += q.to_int().unwrap_or(0)
        Pow(Const("E"), e) => expo = @expr.add([expo, e])
        _ =>
          if @expr.has_symbol(factor, x) {
            return None
          } else {
            consts.push(factor)
          }
      }
    }
    if n < 0 {
      return None
    }
    let c = @expr.mul(consts)
    let (k, m) = match linear_coeffs(expo, x) {
      Some(km) => km
      None =>
        if @expr.has_symbol(expo, x) {
          return None
        } else {
          (@expr.zero, expo)
        }
    }
    if k.is_zero() {
      out.push(
        @expr.mul([
          c,
          @expr.exp(m),
          @expr.pow(xs, ex_int(n + 1)),
          Expr::rat(1, n + 1),
        ]),
      )
    } else {
      // e^(kx+m) * sum_j (-1)^j n!/(n-j)! x^(n-j) / k^(j+1)
      let parts : Array[Expr] = []
      let mut falling = @num.Integer::one()
      for j in 0..<=n {
        let sign = if j % 2 == 0 { 1 } else { -1 }
        parts.push(
          @expr.mul([
            Expr::integer(falling * @num.Integer::from_int(sign)),
            @expr.pow(xs, ex_int(n - j)),
            @expr.pow(k, ex_int(-(j + 1))),
          ]),
        )
        falling = falling * @num.Integer::from_int(n - j)
      }
      out.push(
        @expr.mul([
          c,
          @expr.exp(@expr.add([@expr.mul([k, xs]), m])),
          @expr.add(parts),
        ]),
      )
    }
  }
  let res = exp_to_trig(@expr.add(out))
  Some(clean_trig(res))
}

///|
/// Cancels coefficients term by term after converting back to trig form.
fn clean_trig(e : Expr) -> Expr {
  let ex = @poly.expand(e)
  match ex {
    Add(ts) =>
      // Group by non-numeric "shape" and cancel coefficients.
      @expr.add(ts.map(t => @poly.cancel(t)))
    _ => ex
  }
}

// ---------------------------------------------------------------------------
// Substitution and integration by parts

///|
fn substitution(f : Expr, x : String, depth : Int32) -> Expr? {
  let xs = Expr::Sym(x)
  let cands = @expr.collect(f, e => {
    if e == xs || !@expr.has_symbol(e, x) {
      return false
    }
    match e {
      Fn(_, _) => true
      Pow(Const("E"), _) => true
      Pow(_, Num(q)) => !q.is_integer() || q.is_neg()
      Add(_) => true
      _ => false
    }
  })
  // Arguments of functions and bases of powers are candidates too.
  let more : Array[Expr] = []
  for c in cands {
    match c {
      Fn(_, [u]) => more.push(u)
      Pow(Const("E"), g) => more.push(g)
      Pow(b, _) => more.push(b)
      _ => ()
    }
  }
  for m in more {
    if m != xs && @expr.has_symbol(m, x) && !cands.contains(m) {
      cands.push(m)
    }
  }
  // Larger candidates first.
  cands.sort_by((a, b) => @expr.size(b).compare(@expr.size(a)))
  let t = "_u\{depth}"
  let ts = Expr::Sym(t)
  for u in cands {
    if linear_coeffs(u, x) is Some(_) {
      continue
    }
    let du = diff(u, x)
    if du.is_zero() {
      continue
    }
    let q = @poly.cancel(@expr.div(f, du))
    let qt = @expr.subs(q, u, ts)
    let qt = if @expr.has_symbol(qt, x) {
      // Try the expanded form too.
      @expr.subs(@poly.cancel(@poly.expand(q)), u, ts)
    } else {
      qt
    }
    if @expr.has_symbol(qt, x) {
      continue
    }
    match integ(qt, t, depth + 1) {
      Some(r) => return Some(@expr.subs(r, ts, u))
      None => ()
    }
  }
  None
}

///|
fn liate_rank(e : Expr) -> Int32 {
  match e {
    Fn("log", _) | Pow(Fn("log", _), _) => 0
    Fn("atan" | "asin" | "acos" | "asinh" | "acosh" | "atanh", _) => 1
    Sym(_) | Pow(Sym(_), _) => 2
    Fn("sin" | "cos" | "sinh" | "cosh", _) => 3
    Pow(Const("E"), _) => 4
    _ => 5
  }
}

///|
fn by_parts(f : Expr, x : String, depth : Int32) -> Expr? {
  if depth > 4 {
    return None
  }
  let fs = match f {
    Mul(fs) => fs
    _ => [f]
  }
  // Candidate u factors in LIATE order; dv is the rest.
  let order = fs.copy()
  order.sort_by((a, b) => liate_rank(a).compare(liate_rank(b)))
  for u in order {
    let r = liate_rank(u)
    if r > 1 && fs.length() == 1 {
      continue
    }
    if r >= 3 {
      continue
    }
    let rest : Array[Expr] = []
    let mut removed = false
    for g in fs {
      if !removed && g == u {
        removed = true
      } else {
        rest.push(g)
      }
    }
    let dv = @expr.mul(rest)
    guard integ(dv, x, depth + 1) is Some(v) else { continue }
    let du = diff(u, x)
    let inner = @poly.cancel(@expr.mul([v, du]))
    match integ(inner, x, depth + 1) {
      Some(w) => return Some(@expr.sub(@expr.mul([u, v]), w))
      None => ()
    }
  }
  None
}

///|
/// sin(ax)/x, cos(ax)/x, e^(ax)/x and 1/log(x): the sine, cosine,
/// exponential and logarithmic integrals.
fn integral_function(f : Expr, x : String) -> Expr? {
  let xs = Expr::Sym(x)
  // a x with a constant a ≠ 0
  let scaled = (u : Expr) => match linear_coeffs(u, x) {
    Some((_, b)) => b.is_zero()
    None => false
  }
  match f {
    Mul([Pow(Sym(s), Num(m)), g]) | Mul([g, Pow(Sym(s), Num(m))]) if s == x &&
      m.is_minus_one() =>
      match g {
        Fn("sin", [u]) if scaled(u) => Some(@expr.func("Si", [u]))
        Fn("cos", [u]) if scaled(u) => Some(@expr.func("Ci", [u]))
        Fn("sinh", [u]) if scaled(u) =>
          Some(@expr.mul([@expr.half, @expr.sub(@expr.func("Ei", [u]), @expr.func("Ei", [@expr.neg(u)]))]))
        Fn("cosh", [u]) if scaled(u) =>
          Some(@expr.mul([@expr.half, @expr.add([@expr.func("Ei", [u]), @expr.func("Ei", [@expr.neg(u)])])]))
        Pow(Const("E"), u) if scaled(u) => Some(@expr.func("Ei", [u]))
        _ => None
      }
    Pow(Fn("log", [u]), Num(m)) if m.is_minus_one() && u == xs =>
      Some(@expr.func("li", [xs]))
    _ => None
  }
}
