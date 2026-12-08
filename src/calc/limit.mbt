// Limits: series expansion first, then structural rules with L'Hopital.

///|
priv enum LV {
  Fin(Expr)
  Inf(Int32)
  Unknown
}

///|
/// Point of approach: finite value with side (+1 from above, -1 from below)
/// or +-infinity.
priv struct Approach {
  point : Expr
  side : Int32
  infinite : Bool
}

///|
fn is_finite_value(v : Expr) -> Bool {
  !@expr.has(v, @expr.complex_infinity) &&
  !@expr.has(v, @expr.nan) &&
  !@expr.has(v, @expr.infinity) &&
  !@expr.has(v, @expr.neg_infinity) &&
  !@expr.has_fn(v, "AccumBounds")
}

///|
/// Numeric sign of f near the approach point (0 if unclear).
fn side_sign(f : Expr, x : String, ap : Approach) -> Int32 {
  let g = @expr.compile_real(@expr.evalf(f), x)
  let pts = if ap.infinite {
    // For infinite points, side is the opposite of the direction.
    let s = (-ap.side).to_double()
    [s * 1.0e6, s * 1.0e7, s * 3.0e7]
  } else {
    match @expr.to_double(ap.point) {
      Some(p) => {
        let s = ap.side.to_double()
        [p + s * 1.0e-5, p + s * 1.0e-6, p + s * 1.0e-7]
      }
      None => return 0
    }
  }
  let mut sign = 0
  for pt in pts {
    let v = g(pt)
    if v.is_nan() {
      return 0
    }
    let s = if v > 0.0 { 1 } else if v < 0.0 { -1 } else { 0 }
    if sign == 0 {
      sign = s
    } else if s != sign && s != 0 {
      return 0
    }
  }
  sign
}

///|
/// Sign of a closed-form constant, if it evaluates to a real number.
fn const_sign(c : Expr) -> Int32 {
  match @expr.to_double(@expr.evalf(c)) {
    Some(v) => if v > 0.0 { 1 } else if v < 0.0 { -1 } else { 0 }
    None => 0
  }
}

///|
fn lv_to_expr(v : LV) -> Expr? {
  match v {
    Fin(e) => Some(e)
    Inf(s) => Some(if s > 0 { @expr.infinity } else { @expr.neg_infinity })
    Unknown => None
  }
}

///|
pub fn limit(e : Expr, x : String, a : Expr, dir~ : String = "+-") -> Expr {
  let result = match a {
    Const("oo") => one_sided(e, x, { point: a, side: -1, infinite: true, })
    Const("-oo") => one_sided(e, x, { point: a, side: 1, infinite: true, })
    _ =>
      match dir {
        "+" => one_sided(e, x, { point: a, side: 1, infinite: false, })
        "-" => one_sided(e, x, { point: a, side: -1, infinite: false, })
        _ => {
          let r = one_sided(e, x, { point: a, side: 1, infinite: false, })
          let l = one_sided(e, x, { point: a, side: -1, infinite: false, })
          match (r, l) {
            (Some(rv), Some(lv)) =>
              if rv == lv {
                Some(rv)
              } else if rv.is_infinite() && lv.is_infinite() {
                Some(@expr.complex_infinity)
              } else if @poly.cancel(@expr.sub(rv, lv)).is_zero() {
                Some(rv)
              } else {
                None
              }
            _ => None
          }
        }
      }
  }
  match result {
    Some(v) => v
    None => {
      let r = rewrite_trig(e)
      if r != e {
        match limit(r, x, a, dir~) {
          Fn("Limit", _) => ()
          v => return v
        }
      }
      Fn("Limit", [e, Sym(x), a])
    }
  }
}

///|
fn one_sided(e : Expr, x : String, ap : Approach) -> Expr? {
  // 1. Direct substitution.
  if !ap.infinite {
    let v = @poly.cancel(@expr.subs(e, Sym(x), ap.point))
    if is_finite_value(v) {
      return Some(v)
    }
  }
  // 2. Leading term of a series in t -> 0+.
  let t = "_lt"
  let et = if ap.infinite {
    @expr.subs(e, Sym(x), @expr.div(ex_int(-ap.side), Sym(t)))
  } else {
    @expr.subs(
      e,
      Sym(x),
      @expr.add([ap.point, @expr.mul([ex_int(ap.side), Sym(t)])]),
    )
  }
  match leading_term(et, t, @expr.zero) {
    Some((c, v)) =>
      if v > 0 {
        return Some(@expr.zero)
      } else if v == 0 {
        return Some(c)
      } else {
        let s = const_sign(c)
        if s > 0 {
          return Some(@expr.infinity)
        } else if s < 0 {
          return Some(@expr.neg_infinity)
        }
        // Complex or symbolic leading coefficient.
        return Some(@expr.mul([c, @expr.infinity]))
      }
    None => ()
  }
  // 3. Structural rules.
  lv_to_expr(lim_rec(e, x, ap, 0))
}

///|
fn lim_rec(e : Expr, x : String, ap : Approach, depth : Int32) -> LV {
  if depth > 12 {
    return Unknown
  }
  if !@expr.has_symbol(e, x) {
    return Fin(e)
  }
  match e {
    Sym(_) => if ap.infinite { Inf(-ap.side) } else { Fin(ap.point) }
    Add(ts) => {
      let fin : Array[Expr] = []
      let mut pos = false
      let mut neg = false
      for t in ts {
        match lim_rec(t, x, ap, depth + 1) {
          Fin(v) => fin.push(v)
          Inf(s) => if s > 0 { pos = true } else { neg = true }
          Unknown => return Unknown
        }
      }
      if pos && neg {
        // oo - oo: combine and retry.
        let c = @poly.cancel(e)
        if c != e {
          return lim_rec(c, x, ap, depth + 1)
        }
        let (n, d) = c.numer_denom()
        if !d.is_one() {
          return quotient_limit(n, d, x, ap, depth)
        }
        return Unknown
      }
      if pos {
        Inf(1)
      } else if neg {
        Inf(-1)
      } else {
        Fin(@poly.cancel(@expr.add(fin)))
      }
    }
    Mul(_) => {
      let (n, d) = e.numer_denom()
      if !d.is_one() {
        return quotient_limit(n, d, x, ap, depth)
      }
      guard e is Mul(fs) else { return Unknown }
      let fin : Array[Expr] = []
      let mut inf_sign = 1
      let mut has_inf = false
      let mut has_zero = false
      let zero_factors : Array[Expr] = []
      let inf_factors : Array[Expr] = []
      for f in fs {
        match lim_rec(f, x, ap, depth + 1) {
          Fin(v) =>
            if @poly.cancel(v).is_zero() {
              has_zero = true
              zero_factors.push(f)
            } else {
              fin.push(v)
            }
          Inf(s) => {
            has_inf = true
            inf_sign = inf_sign * s
            inf_factors.push(f)
          }
          Unknown => return Unknown
        }
      }
      if has_zero && has_inf {
        // 0 * oo: write as (infinite part) / (1 / zero part).
        let num = @expr.mul(inf_factors.iter().concat(fin.iter()).collect())
        let den = @expr.pow(@expr.mul(zero_factors), @expr.minus_one)
        return quotient_limit(num, den, x, ap, depth)
      }
      if has_zero {
        return Fin(@expr.zero)
      }
      let p = @expr.mul(fin)
      if has_inf {
        let s = const_sign(p)
        if s == 0 {
          return Unknown
        }
        return Inf(inf_sign * s)
      }
      Fin(p)
    }
    Pow(Const("E"), g) =>
      match lim_rec(g, x, ap, depth + 1) {
        Fin(v) => Fin(@expr.exp(v))
        Inf(s) => if s > 0 { Inf(1) } else { Fin(@expr.zero) }
        Unknown => Unknown
      }
    Pow(b, n) if !@expr.has_symbol(n, x) => {
      let ns = const_sign(n)
      match lim_rec(b, x, ap, depth + 1) {
        Fin(v) =>
          if @poly.cancel(v).is_zero() && ns < 0 {
            let s = side_sign(e, x, ap)
            if s == 0 {
              Unknown
            } else {
              Inf(s)
            }
          } else {
            Fin(@expr.pow(v, n))
          }
        Inf(s) =>
          if ns < 0 {
            Fin(@expr.zero)
          } else if ns > 0 {
            if s > 0 {
              Inf(1)
            } else {
              let r = side_sign(e, x, ap)
              if r == 0 {
                Unknown
              } else {
                Inf(r)
              }
            }
          } else {
            Unknown
          }
        Unknown => Unknown
      }
    }
    Pow(b, g) =>
      lim_rec(@expr.exp(@expr.mul([g, @expr.log(b)])), x, ap, depth + 1)
    Fn(name, [u]) =>
      match lim_rec(u, x, ap, depth + 1) {
        Fin(v) =>
          if name == "log" && @poly.cancel(v).is_zero() {
            Inf(-1)
          } else {
            let r = @expr.func(name, [v])
            if is_finite_value(r) {
              Fin(r)
            } else {
              match r {
                Const("oo") => Inf(1)
                Const("-oo") => Inf(-1)
                _ => Unknown
              }
            }
          }
        Inf(s) =>
          match name {
            "log" => if s > 0 { Inf(1) } else { Unknown }
            "atan" => Fin(@expr.mul([Expr::rat(s, 2), @expr.pi]))
            "tanh" | "erf" => Fin(ex_int(s))
            "erfc" => Fin(if s > 0 { @expr.zero } else { ex_int(2) })
            "Si" => Fin(@expr.mul([Expr::rat(s, 2), @expr.pi]))
            "Ci" => if s > 0 { Fin(@expr.zero) } else { Unknown }
            "Ei" => if s > 0 { Inf(1) } else { Fin(@expr.zero) }
            "li" | "lambertw" | "digamma" => if s > 0 { Inf(1) } else { Unknown }
            "zeta" => if s > 0 { Fin(@expr.one) } else { Unknown }
            "sinh" | "asinh" => Inf(s)
            "cosh" => Inf(1)
            "acosh" => if s > 0 { Inf(1) } else { Unknown }
            "abs" => Inf(1)
            "sqrt" => if s > 0 { Inf(1) } else { Unknown }
            "gamma" | "factorial" => if s > 0 { Inf(1) } else { Unknown }
            _ => Unknown
          }
        Unknown => Unknown
      }
    _ => Unknown
  }
}

///|
fn quotient_limit(
  n : Expr,
  d : Expr,
  x : String,
  ap : Approach,
  depth : Int32,
) -> LV {
  let ln = lim_rec(n, x, ap, depth + 1)
  let ld = lim_rec(d, x, ap, depth + 1)
  let is_zero = fn(v : LV) {
    match v {
      Fin(c) => @poly.cancel(c).is_zero()
      _ => false
    }
  }
  match (ln, ld) {
    (Unknown, _) | (_, Unknown) => lhopital(n, d, x, ap, depth)
    (Fin(a), Fin(b)) =>
      if is_zero(ld) {
        if is_zero(ln) {
          lhopital(n, d, x, ap, depth)
        } else {
          let s = side_sign(@expr.div(n, d), x, ap)
          if s == 0 {
            Unknown
          } else {
            Inf(s)
          }
        }
      } else {
        Fin(@poly.cancel(@expr.div(a, b)))
      }
    (Fin(_), Inf(_)) => Fin(@expr.zero)
    (Inf(s), Fin(b)) => {
      let sb = if is_zero(ld) { side_sign(d, x, ap) } else { const_sign(b) }
      if sb == 0 {
        Unknown
      } else {
        Inf(s * sb)
      }
    }
    (Inf(_), Inf(_)) => lhopital(n, d, x, ap, depth)
  }
}

///|
fn lhopital(n : Expr, d : Expr, x : String, ap : Approach, depth : Int32) -> LV {
  if depth > 10 {
    return Unknown
  }
  let dn = diff(n, x)
  let dd = diff(d, x)
  if dd.is_zero() {
    return Unknown
  }
  let q = @poly.cancel(@expr.div(dn, dd))
  match one_sided_quick(q, x, ap) {
    Some(v) => v
    None => lim_rec(q, x, ap, depth + 1)
  }
}

///|
/// Direct substitution and series only (no recursion), for L'Hopital steps.
fn one_sided_quick(e : Expr, x : String, ap : Approach) -> LV? {
  if !ap.infinite {
    let v = @poly.cancel(@expr.subs(e, Sym(x), ap.point))
    if is_finite_value(v) {
      return Some(Fin(v))
    }
  }
  None
}
