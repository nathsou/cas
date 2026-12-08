// Floating-point complex evaluation of expressions.

///|
#derive(Eq)
pub(all) struct Cpx {
  re : Double
  im : Double
}

///|
fn cx(re : Double, im : Double) -> Cpx {
  { re, im }
}

///|
let cnan : Cpx = { re: @double.not_a_number, im: @double.not_a_number }

///|
pub fn Cpx::add(a : Cpx, b : Cpx) -> Cpx {
  cx(a.re + b.re, a.im + b.im)
}

///|
pub fn Cpx::sub(a : Cpx, b : Cpx) -> Cpx {
  cx(a.re - b.re, a.im - b.im)
}

///|
pub fn Cpx::mul(a : Cpx, b : Cpx) -> Cpx {
  if a.im == 0.0 && b.im == 0.0 {
    return cx(a.re * b.re, 0.0)
  }
  cx(a.re * b.re - a.im * b.im, a.re * b.im + a.im * b.re)
}

///|
pub fn Cpx::div(a : Cpx, b : Cpx) -> Cpx {
  if a.im == 0.0 && b.im == 0.0 {
    return cx(a.re / b.re, 0.0)
  }
  // Smith's algorithm avoids overflow.
  if b.im.abs() <= b.re.abs() {
    let r = b.im / b.re
    let d = b.re + b.im * r
    cx((a.re + a.im * r) / d, (a.im - a.re * r) / d)
  } else {
    let r = b.re / b.im
    let d = b.re * r + b.im
    cx((a.re * r + a.im) / d, (a.im * r - a.re) / d)
  }
}

///|
pub fn Cpx::abs(a : Cpx) -> Double {
  @math.hypot(a.re, a.im)
}

///|
pub fn Cpx::arg(a : Cpx) -> Double {
  @math.atan2(a.im, a.re)
}

///|
pub fn Cpx::is_nan(a : Cpx) -> Bool {
  a.re.is_nan() || a.im.is_nan()
}

///|
pub fn cexp(a : Cpx) -> Cpx {
  let m = @math.exp(a.re)
  if a.im == 0.0 {
    return cx(m, 0.0)
  }
  cx(m * @math.cos(a.im), m * @math.sin(a.im))
}

///|
/// Principal logarithm.
pub fn clog(a : Cpx) -> Cpx {
  cx(@math.ln(a.abs()), a.arg())
}

///|
pub fn cpow(a : Cpx, b : Cpx) -> Cpx {
  if b.im == 0.0 && b.re == b.re.floor() && b.re.abs() <= 64.0 {
    // Exact repeated squaring for small integer powers.
    let mut n = b.re.to_int()
    let neg = n < 0
    if neg {
      n = -n
    }
    let mut r = cx(1.0, 0.0)
    let mut base = a
    while n > 0 {
      if n % 2 == 1 {
        r = r.mul(base)
      }
      base = base.mul(base)
      n = n / 2
    }
    return if neg { cx(1.0, 0.0).div(r) } else { r }
  }
  if a.re == 0.0 && a.im == 0.0 {
    return if b.re > 0.0 { cx(0.0, 0.0) } else { cnan }
  }
  if a.im == 0.0 && a.re > 0.0 && b.im == 0.0 {
    return cx(@math.pow(a.re, b.re), 0.0)
  }
  cexp(b.mul(clog(a)))
}

///|
pub fn csqrt(a : Cpx) -> Cpx {
  if a.im == 0.0 {
    return if a.re >= 0.0 {
      cx(a.re.sqrt(), 0.0)
    } else {
      cx(0.0, (-a.re).sqrt())
    }
  }
  let m = a.abs()
  let re = ((m + a.re) / 2.0).sqrt()
  let im = ((m - a.re) / 2.0).sqrt()
  cx(re, if a.im < 0.0 { -im } else { im })
}

///|
fn csin(a : Cpx) -> Cpx {
  cx(@math.sin(a.re) * @math.cosh(a.im), @math.cos(a.re) * @math.sinh(a.im))
}

///|
fn ccos(a : Cpx) -> Cpx {
  cx(@math.cos(a.re) * @math.cosh(a.im), -@math.sin(a.re) * @math.sinh(a.im))
}

///|
fn csinh(a : Cpx) -> Cpx {
  cx(@math.sinh(a.re) * @math.cos(a.im), @math.cosh(a.re) * @math.sin(a.im))
}

///|
fn ccosh(a : Cpx) -> Cpx {
  cx(@math.cosh(a.re) * @math.cos(a.im), @math.sinh(a.re) * @math.sin(a.im))
}

///|
let ci : Cpx = { re: 0.0, im: 1.0 }

///|
let cone : Cpx = { re: 1.0, im: 0.0 }

///|
/// asin z = -i log(iz + sqrt(1 - z^2))
fn casin(z : Cpx) -> Cpx {
  let w = clog(ci.mul(z).add(csqrt(cone.sub(z.mul(z)))))
  cx(w.im, -w.re)
}

///|
/// atan z = (i/2) log((i + z)/(i - z))
fn catan(z : Cpx) -> Cpx {
  let w = clog(ci.add(z).div(ci.sub(z)))
  cx(-w.im / 2.0, w.re / 2.0)
}

///|
/// Lanczos approximation, with reflection for Re z < 1/2.
pub fn cgamma(z : Cpx) -> Cpx {
  if z.re < 0.5 {
    // Γ(z) Γ(1 - z) = π / sin(πz)
    let s = csin(cx(pi_double * z.re, pi_double * z.im))
    return cx(pi_double, 0.0).div(s.mul(cgamma(cone.sub(z))))
  }
  let g = 7.0
  let coef = [
    0.99999999999980993, 676.5203681218851, -1259.1392167224028, 771.32342877765313,
    -176.61502916214059, 12.507343278686905, -0.13857109526572012, 9.9843695780195716e-6,
    1.5056327351493116e-7,
  ]
  let z1 = cx(z.re - 1.0, z.im)
  let mut x = cx(coef[0], 0.0)
  for i in 1..<9 {
    x = x.add(cx(coef[i], 0.0).div(z1.add(cx(i.to_double(), 0.0))))
  }
  let t = z1.add(cx(g + 0.5, 0.0))
  let sq = cx((2.0 * pi_double).sqrt(), 0.0)
  sq.mul(cpow(t, z1.add(cx(0.5, 0.0)))).mul(cexp(cx(-t.re, -t.im))).mul(x)
}

///|
fn cfun(name : String, z : Cpx) -> Cpx {
  match name {
    "exp" => cexp(z)
    "log" => clog(z)
    "sqrt" => csqrt(z)
    "sin" => csin(z)
    "cos" => ccos(z)
    "tan" => csin(z).div(ccos(z))
    "cot" => ccos(z).div(csin(z))
    "sec" => cone.div(ccos(z))
    "csc" => cone.div(csin(z))
    "sinh" => csinh(z)
    "cosh" => ccosh(z)
    "tanh" => csinh(z).div(ccosh(z))
    "asin" => casin(z)
    "acos" => {
      let w = casin(z)
      cx(pi_double / 2.0 - w.re, -w.im)
    }
    "atan" => catan(z)
    // asinh z = log(z + sqrt(z^2 + 1))
    "asinh" => clog(z.add(csqrt(z.mul(z).add(cone))))
    // acosh z = log(z + sqrt(z + 1) sqrt(z - 1))
    "acosh" => clog(z.add(csqrt(z.add(cone)).mul(csqrt(z.sub(cone)))))
    // atanh z = log((1 + z)/(1 - z)) / 2
    "atanh" => {
      let w = clog(cone.add(z).div(cone.sub(z)))
      cx(w.re / 2.0, w.im / 2.0)
    }
    "abs" => cx(z.abs(), 0.0)
    "arg" => cx(z.arg(), 0.0)
    "re" => cx(z.re, 0.0)
    "im" => cx(z.im, 0.0)
    "conjugate" | "conj" => cx(z.re, -z.im)
    "gamma" => cgamma(z)
    "factorial" => cgamma(z.add(cone))
    _ =>
      // Real-only functions.
      if z.im == 0.0 {
        let v = compile_real(Fn(name, [Sym("_r")]), "_r")(z.re)
        cx(v, 0.0)
      } else {
        cnan
      }
  }
}

///|
/// Compiles `e` into a complex function of the variable `zvar`.
pub fn compile_complex(e : Expr, zvar : String) -> (Cpx) -> Cpx {
  match e {
    Num(r) => {
      let v = cx(r.to_double(), 0.0)
      _ => v
    }
    Float(f) => {
      let v = cx(f, 0.0)
      _ => v
    }
    Const("pi") => _ => cx(pi_double, 0.0)
    Const("E") => _ => cx(e_double, 0.0)
    Const("euler_gamma") => _ => cx(euler_gamma_double, 0.0)
    Const("I") => _ => ci
    Sym(s) => if s == zvar { z => z } else { _ => cnan }
    Add(ts) => {
      let fs = ts.map(t => compile_complex(t, zvar))
      z => {
        let mut s = cx(0.0, 0.0)
        for f in fs {
          s = s.add(f(z))
        }
        s
      }
    }
    Mul(ts) => {
      let fs = ts.map(t => compile_complex(t, zvar))
      z => {
        let mut s = cone
        for f in fs {
          s = s.mul(f(z))
        }
        s
      }
    }
    Pow(Const("E"), b) => {
      let fb = compile_complex(b, zvar)
      z => cexp(fb(z))
    }
    Pow(a, Num(r)) if r.den() == @num.Integer::from_int(2) && r.num().is_one() => {
      let fa = compile_complex(a, zvar)
      z => csqrt(fa(z))
    }
    Pow(a, b) => {
      let fa = compile_complex(a, zvar)
      let fb = compile_complex(b, zvar)
      z => cpow(fa(z), fb(z))
    }
    Fn("atan2", [y, x]) => {
      let fy = compile_complex(y, zvar)
      let fx = compile_complex(x, zvar)
      z => {
        let (a, b) = (fy(z), fx(z))
        if a.im == 0.0 && b.im == 0.0 {
          cx(@math.atan2(a.re, b.re), 0.0)
        } else {
          cnan
        }
      }
    }
    Fn(name, [a]) => {
      let fa = compile_complex(a, zvar)
      z => cfun(name, fa(z))
    }
    _ => _ => cnan
  }
}

///|
/// Value of a closed expression as a complex number.
pub fn complex_value(e : Expr) -> Cpx? {
  let v = compile_complex(e, "")(cx(0.0, 0.0))
  if v.is_nan() || v.re.is_inf() || v.im.is_inf() {
    None
  } else {
    Some(v)
  }
}

///|
/// a + b*I from floating-point parts.
pub fn cpx_to_expr(z : Cpx) -> Expr {
  let scale = Double::max(z.re.abs(), z.im.abs())
  let tol = 1.0e-15 * scale
  let re = if z.re.abs() <= tol { 0.0 } else { z.re }
  let im = if z.im.abs() <= tol { 0.0 } else { z.im }
  if im == 0.0 {
    Float(re)
  } else if re == 0.0 {
    mul([Float(im), imag])
  } else {
    add([Float(re), mul([Float(im), imag])])
  }
}
