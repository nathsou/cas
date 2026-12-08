// Numeric evaluation.

///|
pub let pi_double : Double = 3.141592653589793

///|
pub let e_double : Double = 2.718281828459045

///|
/// Floating-point approximation; symbols stay symbolic.
pub fn evalf(e : Expr) -> Expr {
  // Integer powers of expressions with symbols keep their exact exponent:
  // sin(x)^2, not sin(x)^2.0.
  if e is Pow(b, Num(r)) && r.is_integer() && free_symbols(b).length() > 0 {
    return pow(evalf(b), Num(r))
  }
  match huge_number_value(e) {
    Some(v) => return Float(v)
    None => ()
  }
  if e is Fn("bigfloat", [Num(m), Num(k)]) {
    return Float(bigfloat_to_double(m.num(), k.to_int().unwrap_or(0)))
  }
  evalf_node(map_children(e, evalf))
}

///|
/// The value of c * r1^q1 * r2^q2 ... (rationals c, ri > 0, qi) whose parts
/// are too large for doubles, such as sqrt(n)/d with 900-digit n and d:
/// evaluated part by part it would be inf/inf. Computed from logarithms.
fn huge_number_value(e : Expr) -> Double? {
  let factors = match e {
    Mul(fs) => fs
    Pow(Num(_), Num(_)) => [e]
    _ => return None
  }
  let mut huge = false
  let mut sign = 1.0
  let mut log = 0.0
  for f in factors {
    match f {
      Num(c) => {
        if c.is_zero() {
          return None
        }
        huge = huge || c.is_huge(900)
        if c.is_neg() {
          sign = -sign
        }
        log = log + c.ln_abs()
      }
      Pow(Num(r), Num(q)) if !r.is_neg() && !r.is_zero() => {
        huge = huge || r.is_huge(900) || q.is_huge(900)
        log = log + q.to_double() * r.ln_abs()
      }
      _ => return None
    }
  }
  if huge {
    Some(sign * @math.exp(log))
  } else {
    None
  }
}

///|
fn evalf_node(x : Expr) -> Expr {
  (fn(x) {
    match x {
      Num(r) => Float(r.to_double())
      Const("pi") => Float(pi_double)
      Const("E") => Float(e_double)
      Const("euler_gamma") => Float(euler_gamma_double)
      Fn("bigfloat", [Num(m), Num(k)]) =>
        Float(bigfloat_to_double(m.num(), k.to_int().unwrap_or(0)))
      Fn(name, args) if args.iter().all(a => a is (Float(_) | Num(_))) =>
        match func(name, args) {
          Float(_) as v => v
          v => complex_or(v)
        }
      Float(_) | Sym(_) | List(_) | Rel(_, _, _) | Str(_) | Bool(_) => x
      _ => complex_or(x)
    }
  })(x)
}

///|
/// Numeric value of a closed (symbol-free) expression, complex if need be.
fn complex_or(x : Expr) -> Expr {
  if free_symbols(x).length() > 0 {
    return x
  }
  match complex_value(x) {
    Some(z) => cpx_to_expr(z)
    None => x
  }
}

///|
/// Compiles `e` into a closure of one real variable. Non-real or undefined
/// results evaluate to NaN.
pub fn compile_real(e : Expr, xvar : String) -> (Double) -> Double {
  match e {
    Num(r) => {
      let v = r.to_double()
      _ => v
    }
    Float(f) => _ => f
    Fn("bigfloat", [Num(m), Num(k)]) => {
      let v = bigfloat_to_double(m.num(), k.to_int().unwrap_or(0))
      _ => v
    }
    Const("pi") => _ => pi_double
    Const("E") => _ => e_double
    Const("euler_gamma") => _ => euler_gamma_double
    Sym(s) => if s == xvar { x => x } else { _ => @double.not_a_number }
    Add(ts) => {
      let fs = ts.map(t => compile_real(t, xvar))
      x => {
        let mut s = 0.0
        for f in fs {
          s = s + f(x)
        }
        s
      }
    }
    Mul(ts) => {
      let fs = ts.map(t => compile_real(t, xvar))
      x => {
        let mut s = 1.0
        for f in fs {
          s = s * f(x)
        }
        s
      }
    }
    Pow(Const("E"), b) => {
      let fb = compile_real(b, xvar)
      x => @math.exp(fb(x))
    }
    Pow(a, Num(r)) => {
      let fa = compile_real(a, xvar)
      if r.is_integer() {
        let n = r.to_double()
        x => @math.pow(fa(x), n)
      } else if r.den() == @num.Integer::from_int(2) {
        let n = r.to_double()
        x => {
          let b = fa(x)
          if b < 0.0 {
            @double.not_a_number
          } else {
            @math.pow(b, n)
          }
        }
      } else if r.den().is_even() {
        let n = r.to_double()
        x => @math.pow(fa(x), n)
      } else {
        // Odd roots of negative numbers: use the real root.
        let n = r.to_double()
        x => {
          let b = fa(x)
          if b < 0.0 {
            -@math.pow(-b, n)
          } else {
            @math.pow(b, n)
          }
        }
      }
    }
    Pow(a, b) => {
      let fa = compile_real(a, xvar)
      let fb = compile_real(b, xvar)
      x => @math.pow(fa(x), fb(x))
    }
    Fn(name, [a]) => {
      let fa = compile_real(a, xvar)
      let g : (Double) -> Double = match name {
        "sin" => @math.sin
        "cos" => @math.cos
        "tan" => @math.tan
        "cot" => t => 1.0 / @math.tan(t)
        "sec" => t => 1.0 / @math.cos(t)
        "csc" => t => 1.0 / @math.sin(t)
        "asin" => @math.asin
        "acos" => @math.acos
        "atan" => @math.atan
        "sinh" => @math.sinh
        "cosh" => @math.cosh
        "tanh" => @math.tanh
        "asinh" => @math.asinh
        "acosh" => @math.acosh
        "atanh" => @math.atanh
        "log" => t => if t < 0.0 { @double.not_a_number } else { @math.ln(t) }
        "abs" => t => t.abs()
        "floor" => t => t.floor()
        "ceil" => t => t.ceil()
        "trunc" => t => if t < 0.0 { t.ceil() } else { t.floor() }
        "round" =>
          t => if t < 0.0 { -(0.5 - t).floor() } else { (t + 0.5).floor() }
        "sign" => t => if t > 0.0 { 1.0 } else if t < 0.0 { -1.0 } else { 0.0 }
        "gamma" => gamma_double
        "factorial" => t => gamma_double(t + 1.0)
        "erf" => erf_double
        _ if special_functions.get(name) == Some(1) => t => special_double(name, [t])
        _ => _ => @double.not_a_number
      }
      x => g(fa(x))
    }
    Fn(name, [a, b]) if special_functions.get(name) == Some(2) => {
      let fa = compile_real(a, xvar)
      let fb = compile_real(b, xvar)
      x => special_double(name, [fa(x), fb(x)])
    }
    _ => _ => @double.not_a_number
  }
}

///|
/// Evaluates a closed expression to a double, if it is real.
pub fn to_double(e : Expr) -> Double? {
  let v = compile_real(e, "")(0.0)
  if v.is_nan() {
    None
  } else {
    Some(v)
  }
}

///|
/// Formats a double with up to `digits` significant digits, trimming zeros.
pub fn format_double(x : Double, digits~ : Int32 = 15) -> String {
  if x.is_nan() {
    return "nan"
  }
  if x.is_inf() {
    return if x > 0.0 { "oo" } else { "-oo" }
  }
  if x == 0.0 {
    return "0.0"
  }
  let ax = x.abs()
  let exp10 = @math.floor(@math.log10(ax)).to_int()
  if exp10 >= 16 || exp10 < -6 {
    // Scientific notation.
    let m = x / @math.pow(10.0, exp10.to_double())
    let ms = format_fixed(m, digits - 1)
    return "\{ms}e\{exp10}"
  }
  let decimals = Int32::max(0, digits - 1 - exp10)
  let s = format_fixed(x, Int32::min(decimals, 17))
  if s.contains(".") {
    s
  } else {
    s + ".0"
  }
}

///|
fn format_fixed(x : Double, decimals : Int32) -> String {
  let neg = x < 0.0
  let ax = x.abs()
  let scale = @math.pow(10.0, decimals.to_double())
  let r = @math.round(ax * scale)
  // Integer and fractional parts as digit strings.
  let int_part = (r / scale).floor()
  let frac = r - int_part * scale
  let int_s = if int_part < 9.0e15 {
    int_part.to_int64().to_string()
  } else {
    int_part.to_string()
  }
  let mut frac_s = if decimals > 0 {
    let raw = frac.to_int64().to_string()
    "0".repeat(decimals - raw.length()) + raw
  } else {
    ""
  }
  // Trim trailing zeros but keep one decimal.
  while frac_s.length() > 1 && frac_s.has_suffix("0") {
    frac_s = frac_s[:frac_s.length() - 1].to_owned()
  }
  let body = if frac_s.length() > 0 { int_s + "." + frac_s } else { int_s }
  if neg {
    "-" + body
  } else {
    body
  }
}
