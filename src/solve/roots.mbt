// Numeric polynomial roots (Aberth-Ehrlich) and Newton's method.

///|
using @expr {type Expr}

///|
priv struct Cx {
  re : Double
  im : Double
}

///|
fn cadd(a : Cx, b : Cx) -> Cx {
  { re: a.re + b.re, im: a.im + b.im, }
}

///|
fn csub(a : Cx, b : Cx) -> Cx {
  { re: a.re - b.re, im: a.im - b.im, }
}

///|
fn cmul(a : Cx, b : Cx) -> Cx {
  { re: a.re * b.re - a.im * b.im, im: a.re * b.im + a.im * b.re, }
}

///|
fn cdiv(a : Cx, b : Cx) -> Cx {
  let d = b.re * b.re + b.im * b.im
  { re: (a.re * b.re + a.im * b.im) / d, im: (a.im * b.re - a.re * b.im) / d, }
}

///|
fn cabs(a : Cx) -> Double {
  @math.hypot(a.re, a.im)
}

///|
/// Evaluates a closed numeric expression as a complex number.
fn to_complex(e : Expr) -> Cx? {
  let v = @expr.evalf(e)
  match v {
    Float(f) => Some({ re: f, im: 0.0, })
    Num(r) => Some({ re: r.to_double(), im: 0.0, })
    Const("I") => Some({ re: 0.0, im: 1.0, })
    Mul([Float(f), Const("I")]) => Some({ re: 0.0, im: f, })
    Add([Float(a), Mul([Float(b), Const("I")])]) => Some({ re: a, im: b, })
    Add([Float(a), Const("I")]) => Some({ re: a, im: 1.0, })
    _ => None
  }
}

///|
fn cx_to_expr(z : Cx, scale : Double) -> Expr {
  let tol = 1.0e-10 * Double::max(1.0, scale)
  let re = if z.re.abs() < tol { 0.0 } else { z.re }
  let im = if z.im.abs() < tol { 0.0 } else { z.im }
  if im == 0.0 {
    Float(re)
  } else if re == 0.0 {
    @expr.mul([Float(im), @expr.imag])
  } else {
    @expr.add([Float(re), @expr.mul([Float(im), @expr.imag])])
  }
}

///|
/// All complex roots of sum cs[i] x^i (numeric coefficients).
pub fn numeric_roots(cs : Array[Expr]) -> Array[Expr]? {
  let coeffs : Array[Cx] = []
  for c in cs {
    match to_complex(c) {
      Some(z) => coeffs.push(z)
      None => return None
    }
  }
  while coeffs.length() > 0 && cabs(coeffs[coeffs.length() - 1]) == 0.0 {
    coeffs.pop() |> ignore
  }
  let n = coeffs.length() - 1
  if n < 1 {
    return Some([])
  }
  // Monic.
  let lead = coeffs[n]
  let a = coeffs.map(c => cdiv(c, lead))
  let eval = fn(z : Cx) -> (Cx, Cx) {
    let mut p = a[n]
    let mut dp : Cx = { re: 0.0, im: 0.0, }
    for i = n - 1; i >= 0; i = i - 1 {
      dp = cadd(cmul(dp, z), p)
      p = cadd(cmul(p, z), a[i])
    }
    (p, dp)
  }
  // Cauchy bound for the initial circle.
  let mut bound = 0.0
  for i in 0..<n {
    bound = Double::max(bound, cabs(a[i]))
  }
  let r = 1.0 + bound
  let zs = Array::makei(n, k => {
    let ang = 2.0 * @expr.pi_double * k.to_double() / n.to_double() + 0.4
    ({ re: r * 0.5 * @math.cos(ang), im: r * 0.5 * @math.sin(ang), } : Cx)
  })
  for _iter in 0..<500 {
    let mut maxstep = 0.0
    for i in 0..<n {
      let (p, dp) = eval(zs[i])
      if cabs(p) == 0.0 {
        continue
      }
      let ratio = cdiv(p, dp)
      let mut s : Cx = { re: 0.0, im: 0.0, }
      for j in 0..<n {
        if j != i {
          s = cadd(s, cdiv({ re: 1.0, im: 0.0, }, csub(zs[i], zs[j])))
        }
      }
      let w = cdiv(ratio, csub({ re: 1.0, im: 0.0, }, cmul(ratio, s)))
      zs[i] = csub(zs[i], w)
      maxstep = Double::max(maxstep, cabs(w))
    }
    if maxstep < 1.0e-15 * r {
      break
    }
  }
  let out = zs.map(z => cx_to_expr(z, r))
  // Real roots first, ascending.
  out.sort_by((u, v) => {
    match (u, v) {
      (Float(x), Float(y)) => x.compare(y)
      (Float(_), _) => -1
      (_, Float(_)) => 1
      _ => @expr.cmp(u, v)
    }
  })
  Some(out)
}

///|
/// Newton's method from x0 for f(x) = 0.
pub fn nsolve(f : Expr, x : String, x0 : Double) -> Double? {
  let g = @expr.compile_real(@expr.evalf(f), x)
  let dg = @expr.compile_real(@expr.evalf(@calc.diff(f, x)), x)
  let mut xv = x0
  for _ in 0..<100 {
    let fv = g(xv)
    if fv.is_nan() {
      return None
    }
    if fv.abs() < 1.0e-15 {
      return Some(xv)
    }
    let mut d = dg(xv)
    if d.is_nan() || d == 0.0 {
      // Secant fallback.
      let h = 1.0e-7 * Double::max(1.0, xv.abs())
      d = (g(xv + h) - fv) / h
      if d == 0.0 || d.is_nan() {
        return None
      }
    }
    let step = fv / d
    xv = xv - step
    if step.abs() < 1.0e-14 * Double::max(1.0, xv.abs()) {
      return Some(xv)
    }
  }
  if g(xv).abs() < 1.0e-9 {
    Some(xv)
  } else {
    None
  }
}
