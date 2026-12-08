// Complex analysis: real and imaginary parts, residues, analyticity.
// Symbols are taken to be real when an expression is split into parts.

///|
fn cancel_pair(p : (Expr, Expr)) -> (Expr, Expr) {
  (@poly.cancel(p.0), @poly.cancel(p.1))
}

///|
fn cmul(a : (Expr, Expr), b : (Expr, Expr)) -> (Expr, Expr) {
  (
    @expr.sub(@expr.mul([a.0, b.0]), @expr.mul([a.1, b.1])),
    @expr.add([@expr.mul([a.0, b.1]), @expr.mul([a.1, b.0])]),
  )
}

///|
fn cinv(a : (Expr, Expr)) -> (Expr, Expr) {
  let d = @expr.add([@expr.pow(a.0, @expr.two), @expr.pow(a.1, @expr.two)])
  (@expr.div(a.0, d), @expr.neg(@expr.div(a.1, d)))
}

///|
fn modulus(a : (Expr, Expr)) -> Expr {
  if a.1.is_zero() {
    return @expr.abs(a.0)
  }
  let sq = @poly.cancel(
    @expr.add([@expr.pow(a.0, @expr.two), @expr.pow(a.1, @expr.two)]),
  )
  @expr.sqrt(simplify(sq))
}

///|
fn argument(a : (Expr, Expr)) -> Expr {
  @expr.func("atan2", [a.1, a.0])
}

///|
fn real(e : Expr) -> (Expr, Expr) {
  (e, @expr.zero)
}

///|
/// Integer power by squaring; `limit` bounds the exponent.
fn cpow_int(b : (Expr, Expr), n : Int, limit : Int) -> (Expr, Expr)? {
  if n.abs() > limit {
    return None
  }
  let mut r = real(@expr.one)
  let mut base = b
  let mut k = n.abs()
  while k > 0 {
    if k % 2 == 1 {
      r = cancel_pair(cmul(r, base))
    }
    k = k / 2
    if k > 0 {
      base = cancel_pair(cmul(base, base))
    }
  }
  Some(if n < 0 { cancel_pair(cinv(r)) } else { r })
}

///|
/// (re, im) of e, treating every symbol as real. None when some part of e
/// has no known decomposition.
pub fn split_complex(e : Expr) -> (Expr, Expr)? {
  match e {
    Num(_) | Float(_) | Sym(_) | Bool(_) | Str(_) => Some(real(e))
    Const("pi") | Const("E") | Const("euler_gamma") => Some(real(e))
    Const("I") => Some((@expr.zero, @expr.one))
    Const(_) => None
    Add(ts) => {
      let res : Array[Expr] = []
      let ims : Array[Expr] = []
      for t in ts {
        guard split_complex(t) is Some((a, b)) else { return None }
        res.push(a)
        ims.push(b)
      }
      Some((@expr.add(res), @expr.add(ims)))
    }
    Mul(ts) => {
      let mut acc = real(@expr.one)
      for t in ts {
        guard split_complex(t) is Some(p) else { return None }
        acc = if p.1.is_zero() {
          (@expr.mul([acc.0, p.0]), @expr.mul([acc.1, p.0]))
        } else if acc.1.is_zero() {
          (@expr.mul([acc.0, p.0]), @expr.mul([acc.0, p.1]))
        } else {
          cmul(acc, p)
        }
      }
      Some(acc)
    }
    Pow(Const("E"), w) => {
      guard split_complex(w) is Some((a, b)) else { return None }
      let m = @expr.exp(a)
      if b.is_zero() {
        Some(real(m))
      } else {
        Some((@expr.mul([m, @expr.cos(b)]), @expr.mul([m, @expr.sin(b)])))
      }
    }
    Pow(b, x) => {
      guard split_complex(b) is Some(bp) else { return None }
      guard split_complex(x) is Some((xr, xi)) else { return None }
      let closed = @expr.free_symbols(b).length() == 0
      match (x.as_int(), xi.is_zero()) {
        (Some(n), _) =>
          if bp.1.is_zero() {
            Some(real(e))
          } else {
            cpow_int(bp, n, if closed { 4096 } else { 16 })
          }
        (None, true) => {
          // Real exponent: real when the base is a positive real.
          let positive = bp.1.is_zero() &&
            (!closed ||
            (match @expr.to_double(@expr.evalf(b)) {
              Some(v) => v > 0.0
              None => false
            }))
          if positive {
            Some(real(e))
          } else {
            // Principal value r^x (cos(x θ) + i sin(x θ)).
            let r = modulus(bp)
            let th = @expr.mul([xr, argument(bp)])
            let m = @expr.pow(r, xr)
            Some((@expr.mul([m, @expr.cos(th)]), @expr.mul([m, @expr.sin(th)])))
          }
        }
        (None, false) =>
          // b^x = exp(x log b)
          split_complex(@expr.exp(@expr.mul([x, @expr.log(b)])))
      }
    }
    Fn(name, [u]) => {
      guard split_complex(u) is Some((a, b)) else { return None }
      if b.is_zero() {
        return match name {
          "re" | "conjugate" | "abs" => Some(real(if name == "abs" { @expr.abs(a) } else { a }))
          "im" => Some(real(@expr.zero))
          "arg" => Some(real(@expr.func("atan2", [@expr.zero, a])))
          _ => Some(real(e))
        }
      }
      let (sa, ca) = (@expr.sin(a), @expr.cos(a))
      let (sha, cha) = (@expr.func("sinh", [a]), @expr.func("cosh", [a]))
      let (sb, cb) = (@expr.sin(b), @expr.cos(b))
      let (shb, chb) = (@expr.func("sinh", [b]), @expr.func("cosh", [b]))
      let m = @expr.mul
      match name {
        "sin" => Some((m([sa, chb]), m([ca, shb])))
        "cos" => Some((m([ca, chb]), @expr.neg(m([sa, shb]))))
        "sinh" => Some((m([sha, cb]), m([cha, sb])))
        "cosh" => Some((m([cha, cb]), m([sha, sb])))
        "tan" | "tanh" | "cot" | "sec" | "csc" => {
          let (num, den) = match name {
            "tan" => (@expr.sin(u), @expr.cos(u))
            "tanh" => (@expr.func("sinh", [u]), @expr.func("cosh", [u]))
            "cot" => (@expr.cos(u), @expr.sin(u))
            "sec" => (@expr.one, @expr.cos(u))
            _ => (@expr.one, @expr.sin(u))
          }
          guard split_complex(num) is Some(np) else { return None }
          guard split_complex(den) is Some(dp) else { return None }
          Some(cmul(np, cinv(dp)))
        }
        "exp" => split_complex(@expr.exp(u))
        "log" => Some((@expr.log(modulus((a, b))), argument((a, b))))
        "sqrt" => split_complex(@expr.sqrt(u))
        "abs" => Some(real(modulus((a, b))))
        "arg" => Some(real(argument((a, b))))
        "re" => Some(real(a))
        "im" => Some(real(b))
        "conjugate" => Some((a, @expr.neg(b)))
        _ => None
      }
    }
    Fn("atan2", [y, x]) =>
      match (split_complex(y), split_complex(x)) {
        (Some((_, yi)), Some((_, xi))) if yi.is_zero() && xi.is_zero() =>
          Some(real(e))
        _ => None
      }
    _ => None
  }
}

///|
/// Rewrites e as re + im*I (symbols taken as real).
pub fn expand_complex(e : Expr) -> Expr? {
  guard split_complex(e) is Some((a, b)) else { return None }
  let a = @poly.cancel(a)
  let b = @poly.cancel(b)
  Some(@expr.add([a, @expr.mul([b, @expr.imag])]))
}

///|
/// Simplifies closed complex numbers built from + - * / and powers, such as
/// (1 + 2I)/(3 - I), into a + b*I. Leaves other expressions alone.
pub fn normalize_complex(e : Expr) -> Expr {
  if !is_complex_number(e) || @expr.free_symbols(e).length() > 0 {
    return e
  }
  if @expr.collect(e, t => t is Fn(_, _)).length() > 0 {
    return e
  }
  match expand_complex(e) {
    Some(v) => {
      let v = if @expr.complexity(v) > @expr.complexity(e) {
        // Radicals from polar forms often simplify further.
        let w = simplify(v)
        if @expr.complexity(w) < @expr.complexity(v) { w } else { v }
      } else {
        v
      }
      if @expr.complexity(v) <= @expr.complexity(e) + 12 &&
        !@expr.has_fn(v, "atan2") {
        v
      } else {
        e
      }
    }
    None => e
  }
}

///|
/// |z| for complex expressions, when the parts are known.
pub fn complex_abs(e : Expr) -> Expr? {
  guard split_complex(e) is Some(p) else { return None }
  let p = cancel_pair(p)
  if p.1.is_zero() {
    return None
  }
  Some(modulus(p))
}

///|
/// Principal argument of z.
pub fn complex_arg(e : Expr) -> Expr? {
  guard split_complex(e) is Some(p) else { return None }
  let p = cancel_pair(p)
  Some(argument(p))
}

///|
/// tan, cot, sec, csc and tanh as quotients of sin, cos, sinh and cosh.
pub fn rewrite_trig(e : Expr) -> Expr {
  @expr.transform(e, fn(x) {
    match x {
      Fn("tan", [u]) => @expr.div(@expr.sin(u), @expr.cos(u))
      Fn("cot", [u]) => @expr.div(@expr.cos(u), @expr.sin(u))
      Fn("sec", [u]) => @expr.div(@expr.one, @expr.cos(u))
      Fn("csc", [u]) => @expr.div(@expr.one, @expr.sin(u))
      Fn("tanh", [u]) =>
        @expr.div(@expr.func("sinh", [u]), @expr.func("cosh", [u]))
      _ => x
    }
  })
}

///|
/// Residue of f at z = z0.
pub fn residue(f : Expr, z : String, z0 : Expr) -> Expr? {
  laurent_coeff(rewrite_trig(f), z, z0, -1)
}

///|
/// Checks the Cauchy–Riemann equations for f(z) with z = x + iy.
/// Some(true) if they hold everywhere, Some(false) if not, None if unknown.
pub fn is_analytic(f : Expr, z : String) -> Bool? {
  let x = "_x"
  let y = "_y"
  let fz = @expr.subs(
    f,
    Sym(z),
    @expr.add([Sym(x), @expr.mul([Sym(y), @expr.imag])]),
  )
  guard split_complex(fz) is Some((u, v)) else { return None }
  let e1 = simplify(@expr.sub(diff(u, x), diff(v, y)))
  let e2 = simplify(@expr.add([diff(u, y), diff(v, x)]))
  if e1.is_zero() && e2.is_zero() {
    Some(true)
  } else {
    Some(false)
  }
}

///|
/// A harmonic conjugate v of u(x, y): u + iv is analytic. None if u is not
/// harmonic or an integral fails.
pub fn harmonic_conjugate(u : Expr, x : String, y : String) -> Expr? {
  let lap = simplify(@expr.add([diff_n(u, x, 2), diff_n(u, y, 2)]))
  if !lap.is_zero() {
    return None
  }
  // v_y = u_x, v_x = -u_y
  let v1 = integrate(diff(u, x), y)
  if @expr.has_fn(v1, "Integral") {
    return None
  }
  let rest = simplify(@expr.sub(@expr.neg(diff(u, y)), diff(v1, x)))
  if @expr.has_symbol(rest, y) {
    return None
  }
  let g = integrate(rest, x)
  if @expr.has_fn(g, "Integral") {
    return None
  }
  Some(simplify(@expr.add([v1, g])))
}

///|
/// Whether e visibly involves I or an even root of a negative number.
pub fn is_complex_number(e : Expr) -> Bool {
  @expr.collect(e, t => {
    match t {
      Const("I") => true
      Pow(Num(r), Num(q)) => r.is_neg() && !q.is_integer()
      _ => false
    }
  }).length() >
  0
}
