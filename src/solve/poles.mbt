// Poles, residues and contour integrals of meromorphic functions.

///|
/// A disc |z - center| < radius.
pub(all) struct Disc {
  center : Expr
  radius : Expr
}

///|
fn cabs_value(e : Expr) -> Double? {
  match @expr.complex_value(e) {
    Some(z) => Some(z.abs())
    None => None
  }
}

///|
/// Zeros of one factor of a denominator. Periodic families need a disc.
fn factor_zeros(
  g : Expr,
  z : String,
  disc : Disc?,
) -> Result[Array[Expr], String] {
  if !@expr.has_symbol(g, z) {
    return Ok([])
  }
  match g {
    Pow(Const("E"), _) | Fn("exp", _) => return Ok([])
    Pow(b, _) => return factor_zeros(b, z, disc)
    Fn(("sin" | "cos" | "sinh" | "cosh") as name, [u]) => {
      guard @poly.coeffs_in(@poly.expand(u), Sym(z)) is Some([b, a]) &&
        !@expr.has_symbol(a, z) &&
        !@expr.has_symbol(b, z) else {
        return Err("cannot find the zeros of \{@expr.to_text(g)}")
      }
      guard disc is Some(d) else {
        return Err(
          "\{@expr.to_text(g)} has infinitely many zeros; give a disc to look in",
        )
      }
      let (shift, step) = match name {
        "sin" => (@expr.zero, @expr.pi)
        "cos" => (@expr.div(@expr.pi, @expr.two), @expr.pi)
        "sinh" => (@expr.zero, @expr.mul([@expr.pi, @expr.imag]))
        _ =>
          (
            @expr.mul([@expr.div(@expr.pi, @expr.two), @expr.imag]),
            @expr.mul([@expr.pi, @expr.imag]),
          )
      }
      guard cabs_value(a) is Some(av) &&
        cabs_value(b) is Some(bv) &&
        cabs_value(d.center) is Some(cv) &&
        cabs_value(d.radius) is Some(rv) else {
        return Err("the disc and the coefficients of \{@expr.to_text(g)} must be numeric")
      }
      let kmax = ((av * (cv + rv) + bv) / @expr.pi_double).ceil().to_int() + 1
      if kmax > 2000 {
        return Err("too many zeros of \{@expr.to_text(g)} in the disc")
      }
      let out : Array[Expr] = []
      for k = -kmax; k <= kmax; k = k + 1 {
        let theta = @expr.add([shift, @expr.mul([Expr::int(k), step])])
        out.push(@poly.cancel(@expr.div(@expr.sub(theta, b), a)))
      }
      return Ok(out)
    }
    _ => ()
  }
  match @poly.degree(g, Sym(z)) {
    Some(_) =>
      match solve(g, z) {
        Some(rs) => Ok(rs)
        None => Err("cannot find the roots of \{@expr.to_text(g)}")
      }
    None => Err("cannot find the zeros of \{@expr.to_text(g)}")
  }
}

///|
fn inside(p : Expr, disc : Disc) -> Result[Bool, String] {
  guard cabs_value(@expr.sub(p, disc.center)) is Some(dist) &&
    cabs_value(disc.radius) is Some(r) else {
    return Err("cannot locate the pole \{@expr.to_text(p)} numerically")
  }
  if (dist - r).abs() <= 1.0e-12 * Double::max(1.0, r) {
    return Err("the pole \{@expr.to_text(p)} lies on the contour")
  }
  Ok(dist < r)
}

///|
fn has_float(e : Expr) -> Bool {
  @expr.collect(e, x => x is Float(_)).length() > 0
}

///|
fn value_at(e : Expr, z : String, p : Expr) -> @expr.Cpx? {
  @expr.complex_value(@expr.evalf(@expr.subs(e, Sym(z), p)))
}

///|
/// Order of a pole at a numerical root p of the denominator: the
/// multiplicity of p in the denominator, when the numerator does not vanish
/// there.
fn numeric_order(
  num : Expr,
  den : Expr,
  z : String,
  p : Expr,
) -> Result[Int, String] {
  let mut d = den
  let mut m = 0
  while m < 8 {
    d = @calc.diff(d, z)
    m = m + 1
    match value_at(d, z, p) {
      Some(v) if v.abs() > 1.0e-6 => break
      Some(_) => ()
      None => return Err("cannot evaluate the denominator at \{@expr.to_text(p)}")
    }
  }
  match value_at(num, z, p) {
    Some(v) if v.abs() > 1.0e-9 => Ok(m)
    _ => Err("cannot decide whether \{@expr.to_text(p)} is a pole")
  }
}

///|
/// Poles of f in z with their orders, optionally only those inside a disc.
pub fn poles(
  f : Expr,
  z : String,
  disc : Disc?,
) -> Result[Array[(Expr, Int)], String] {
  for name in ["gamma", "zeta", "polygamma", "digamma"] {
    if @expr.has_fn(f, name) {
      return Err("cannot find the poles of \{name}")
    }
  }
  let g = @poly.together(@calc.rewrite_trig(f))
  let (num, den) = g.numer_denom()
  let factors = match den {
    Mul(fs) => fs
    d => [d]
  }
  let candidates : Array[Expr] = []
  for fac in factors {
    match factor_zeros(fac, z, disc) {
      Ok(zs) =>
        for p in zs {
          if !candidates.iter().any(q => @poly.cancel(@expr.sub(p, q)).is_zero()) {
            candidates.push(p)
          }
        }
      Err(msg) => return Err(msg)
    }
  }
  let out : Array[(Expr, Int)] = []
  for p in candidates {
    match disc {
      Some(d) =>
        match inside(p, d) {
          Ok(false) => continue
          Ok(true) => ()
          Err(msg) => return Err(msg)
        }
      None => ()
    }
    // Roots found numerically are not exact zeros of the denominator, so
    // the Laurent expansion would not see the pole.
    if has_float(p) {
      match numeric_order(num, den, z, p) {
        Ok(k) => out.push((p, k))
        Err(msg) => return Err(msg)
      }
      continue
    }
    match @calc.laurent_order(@calc.rewrite_trig(f), z, p) {
      Some(v) => if v < 0 { out.push((p, -v)) }
      None => return Err("cannot expand \{@expr.to_text(f)} around \{@expr.to_text(p)}")
    }
  }
  Ok(out)
}

///|
/// Residues of f at each of its poles (inside the disc, if given).
pub fn residues(
  f : Expr,
  z : String,
  disc : Disc?,
) -> Result[Array[(Expr, Expr)], String] {
  let ps = match poles(f, z, disc) {
    Ok(ps) => ps
    Err(m) => return Err(m)
  }
  let out : Array[(Expr, Expr)] = []
  let (num, den) = @poly.together(@calc.rewrite_trig(f)).numer_denom()
  for pk in ps {
    if has_float(pk.0) {
      // Simple numerical pole: the residue is N(p)/D'(p).
      guard pk.1 == 1 &&
        value_at(num, z, pk.0) is Some(n) &&
        value_at(@calc.diff(den, z), z, pk.0) is Some(d) else {
        return Err("cannot compute the residue at the numerical pole \{@expr.to_text(pk.0)}")
      }
      out.push((pk.0, @expr.cpx_to_expr(n.div(d))))
      continue
    }
    match @calc.residue(@calc.rewrite_trig(f), z, pk.0) {
      Some(r) => out.push((pk.0, r))
      None => return Err("cannot compute the residue at \{@expr.to_text(pk.0)}")
    }
  }
  Ok(out)
}

///|
/// Integral of f around the circle |z - c| = r (counterclockwise), by the
/// residue theorem.
pub fn contour_integral(f : Expr, z : String, disc : Disc) -> Result[Expr, String] {
  match residues(f, z, Some(disc)) {
    Ok(rs) if rs.iter().any(p => has_float(p.1)) => {
      // Numerical residues: sum as floats and drop the rounding noise.
      let mut t : @expr.Cpx = { re: 0.0, im: 0.0 }
      let mut scale = 0.0
      for p in rs {
        guard @expr.complex_value(@expr.evalf(p.1)) is Some(v) else {
          return Err("cannot evaluate the residue at \{@expr.to_text(p.0)}")
        }
        t = t.add(v)
        scale = scale + v.abs()
      }
      let chop = fn(x : Double) { if x.abs() <= 1.0e-12 * scale { 0.0 } else { x } }
      let sum = @expr.cpx_to_expr({ re: chop(t.re), im: chop(t.im) })
      Ok(@expr.mul([@expr.two, @expr.pi, @expr.imag, sum]))
    }
    Ok(rs) => {
      let total = @expr.add(rs.map(p => p.1))
      let v = @expr.mul([@expr.two, @expr.pi, @expr.imag, total])
      Ok(@calc.simplify(@poly.cancel(v)))
    }
    Err(m) => Err(m)
  }
}
