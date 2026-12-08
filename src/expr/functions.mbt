// Elementary and special functions with automatic simplification of
// special values and symmetries.

///|
let sqrt2 : Expr = Pow(Expr::int(2), half)

///|
let sqrt3 : Expr = Pow(Expr::int(3), half)

///|
let sqrt6 : Expr = Pow(Expr::int(6), half)

///|
/// sin(k*pi/12) for k = 0..6.
let sin_table : Array[Expr] = [
  zero,
  mul([Expr::rat(1, 4), sub(sqrt6, sqrt2)]),
  half,
  mul([half, sqrt2]),
  mul([half, sqrt3]),
  mul([Expr::rat(1, 4), add([sqrt6, sqrt2])]),
  one,
]

///|
/// sin(k*pi/12) for any integer k.
fn sin_twelfths(k : Int32) -> Expr {
  let k = (k % 24 + 24) % 24
  if k >= 12 {
    neg(sin_twelfths(k - 12))
  } else if k <= 6 {
    sin_table[k]
  } else {
    sin_table[12 - k]
  }
}

///|
fn rsqrt(e : Expr) -> Expr {
  pow(e, half)
}

///|
/// sin(k*pi/8) for k = 0..4.
fn sin_table8() -> Array[Expr] {
  [
    zero,
    mul([half, rsqrt(sub(Expr::int(2), sqrt2))]),
    mul([half, sqrt2]),
    mul([half, rsqrt(add([Expr::int(2), sqrt2]))]),
    one,
  ]
}

///|
/// sin(k*pi/10) for k = 0..5.
fn sin_table10() -> Array[Expr] {
  let sqrt5 = rsqrt(Expr::int(5))
  let q = Expr::rat(1, 4)
  [
    zero,
    mul([q, sub(sqrt5, one)]),
    mul([q, rsqrt(sub(Expr::int(10), mul([two, sqrt5])))]),
    mul([q, add([sqrt5, one])]),
    mul([q, rsqrt(add([Expr::int(10), mul([two, sqrt5])]))]),
    one,
  ]
}

///|
/// tan(k*pi/d) for k = 0..d/2 (d = 12 or 8); the last entry is the pole.
fn tan_table(d : Int32) -> Array[Expr] {
  if d == 12 {
    [
      zero,
      sub(two, sqrt3),
      mul([Expr::rat(1, 3), sqrt3]),
      one,
      sqrt3,
      add([two, sqrt3]),
      complex_infinity,
    ]
  } else {
    [zero, sub(sqrt2, one), one, add([sqrt2, one]), complex_infinity]
  }
}

///|
/// 1/sin(k*pi/d) for k = 0..d/2 (d = 12 or 8).
fn csc_table(d : Int32) -> Array[Expr] {
  if d == 12 {
    [
      complex_infinity,
      add([sqrt6, sqrt2]),
      two,
      sqrt2,
      mul([Expr::rat(2, 3), sqrt3]),
      sub(sqrt6, sqrt2),
      one,
    ]
  } else {
    [
      complex_infinity,
      rsqrt(add([Expr::int(4), mul([two, sqrt2])])),
      sqrt2,
      rsqrt(sub(Expr::int(4), mul([two, sqrt2]))),
      one,
    ]
  }
}

///|
/// f(k*pi/d) for a function odd and 2pi-periodic, antiperiodic with period
/// pi, symmetric about pi/2 (sin, csc), from its values for k = 0..d/2.
fn sin_like(table : Array[Expr], k : Int32, d : Int32) -> Expr {
  let k = (k % (2 * d) + 2 * d) % (2 * d)
  if k >= d {
    let v = sin_like(table, k - d, d)
    if v == complex_infinity { v } else { neg(v) }
  } else if k <= d / 2 {
    table[k]
  } else {
    table[d - k]
  }
}

///|
/// tan(k*pi/d): odd with period pi.
fn tan_like(table : Array[Expr], k : Int32, d : Int32) -> Expr {
  let k = (k % d + d) % d
  if k <= d / 2 {
    table[k]
  } else {
    neg(table[d - k])
  }
}

///|
/// If x = r*pi with r a multiple of 1/d for one of the given denominators,
/// returns (k, d) with x = k*pi/d.
fn pi_fraction(x : Expr, dens : Array[Int32]) -> (Int32, Int32)? {
  guard pi_multiple(x) is Some(r) else { return None }
  for d in dens {
    let k = r * @num.Rational::from_int(d)
    if k.is_integer() {
      return Some((k.num().fmod(@num.Integer::from_int(4 * d)).to_int().unwrap(), d))
    }
  }
  None
}

///|
/// sin(x) for x a multiple of pi/12, pi/10 or pi/8.
fn sin_exact(x : Expr) -> Expr? {
  match pi_fraction(x, [12, 10, 8]) {
    Some((k, 12)) => Some(sin_twelfths(k))
    Some((k, 10)) => Some(sin_like(sin_table10(), k, 10))
    Some((k, d)) => Some(sin_like(sin_table8(), k, d))
    None => None
  }
}

///|
/// If e = r*pi for a rational r, returns r.
pub fn pi_multiple(e : Expr) -> @num.Rational? {
  match e {
    Const("pi") => Some(@num.Rational::one())
    Mul([Num(r), Const("pi")]) => Some(r)
    _ => if e.is_zero() { Some(@num.Rational::zero()) } else { None }
  }
}

///|
/// Splits x into (rest, r) where x = rest + r*pi.
fn split_pi_shift(x : Expr) -> (Expr, @num.Rational)? {
  guard x is Add(ts) else { return None }
  for i, t in ts {
    match pi_multiple(t) {
      Some(r) if !r.is_zero() => {
        let rest = ts.copy()
        rest.remove(i) |> ignore
        return Some((add(rest), r))
      }
      _ => ()
    }
  }
  None
}

///|
fn is_float_arg(args : Array[Expr]) -> Bool {
  args.iter().any(a => a is Float(_)) &&
  args.iter().all(a => a is (Float(_) | Num(_)))
}

///|
/// The value of an inexact complex number such as 0.3 + 0.4*I: a sum or
/// product of numbers and I with at least one float and a nonzero imaginary
/// part. Functions of it evaluate in floating point, as they do for floats.
fn inexact_complex_value(x : Expr) -> Cpx? {
  fn numeric(e : Expr) -> Bool {
    match e {
      Num(_) | Float(_) | Const("I") => true
      Add(ts) | Mul(ts) => ts.iter().all(numeric)
      _ => false
    }
  }

  fn has_float(e : Expr) -> Bool {
    match e {
      Float(_) => true
      Add(ts) | Mul(ts) => ts.iter().any(has_float)
      _ => false
    }
  }

  if !(x is (Add(_) | Mul(_))) || !numeric(x) || !has_float(x) {
    return None
  }
  match complex_value(x) {
    Some(z) if z.im != 0.0 => Some(z)
    _ => None
  }
}

///|
fn float_of(e : Expr) -> Double {
  match e {
    Float(f) => f
    Num(r) => r.to_double()
    _ => @double.not_a_number
  }
}

///|
let odd_functions : Array[String] = [
  "sin", "tan", "cot", "csc", "asin", "atan", "sinh", "tanh", "asinh", "atanh",
  "erf", "Si",
]

///|
let even_functions : Array[String] = ["cos", "sec", "cosh"]

///|
pub fn func(name : String, args : Array[Expr]) -> Expr {
  if args.iter().any(a => a.is_nan()) {
    return nan
  }
  if args.length() == 1 {
    let x = args[0]
    if is_float_arg(args) {
      match float_fn(name, float_of(x)) {
        Some(v) => return v
        None => ()
      }
    }
    match inexact_complex_value(x) {
      Some(z) => {
        let v = cfun(name, z)
        if !(v.is_nan() || v.re.is_inf() || v.im.is_inf()) {
          return cpx_to_expr(v)
        }
      }
      None => ()
    }
    if x.is_negative_term() && !x.is_infinite() {
      if odd_functions.contains(name) {
        return neg(func(name, [neg(x)]))
      }
      if even_functions.contains(name) {
        return func(name, [neg(x)])
      }
    }
    match special_value(name, x) {
      Some(v) => return v
      None => ()
    }
  }
  if args.length() == 2 && special_functions.get(name) == Some(2) {
    if is_float_arg(args) {
      let v = special_double(name, args.map(float_of))
      if !v.is_nan() {
        return Float(v)
      }
    }
    match special_value2(name, args[0], args[1]) {
      Some(v) => return v
      None => ()
    }
  }
  match (name, args) {
    ("exp", [x]) => exp(x)
    ("sqrt", [x]) => sqrt(x)
    ("factorial", [Num(r)]) if r.is_integer() =>
      match r.to_int() {
        Some(n) if n >= 0 && n <= 5000 =>
          Expr::integer(@num.Integer::factorial(n))
        Some(n) if n < 0 => complex_infinity
        _ => Fn(name, args)
      }
    // x! = Γ(x + 1), which is known in closed form at half-integers.
    ("factorial", [Num(r)]) =>
      match func("gamma", [Num(r + @num.Rational::from_int(1))]) {
        Fn("gamma", _) => Fn(name, args)
        v => v
      }
    ("atan2", [y, x]) => atan2_value(y, x)
    ("binomial", [Num(n), Num(k)]) if n.is_integer() && k.is_integer() =>
      Expr::integer(@num.Integer::binomial(n.num(), k.num()))
    _ => Fn(name, args)
  }
}

///|
pub fn sin(x : Expr) -> Expr {
  func("sin", [x])
}

///|
pub fn cos(x : Expr) -> Expr {
  func("cos", [x])
}

///|
pub fn tan(x : Expr) -> Expr {
  func("tan", [x])
}

///|
pub fn log(x : Expr) -> Expr {
  func("log", [x])
}

///|
pub fn abs(x : Expr) -> Expr {
  func("abs", [x])
}

///|
fn float_fn(name : String, x : Double) -> Expr? {
  let v = match name {
    "sin" => @math.sin(x)
    "cos" => @math.cos(x)
    "tan" => @math.tan(x)
    "cot" => 1.0 / @math.tan(x)
    "sec" => 1.0 / @math.cos(x)
    "csc" => 1.0 / @math.sin(x)
    "asin" if x.abs() <= 1.0 => @math.asin(x)
    "acos" if x.abs() <= 1.0 => @math.acos(x)
    "atan" => @math.atan(x)
    "sinh" => @math.sinh(x)
    "cosh" => @math.cosh(x)
    "tanh" => @math.tanh(x)
    "asinh" => @math.asinh(x)
    "acosh" if x >= 1.0 => @math.acosh(x)
    "atanh" if x.abs() < 1.0 => @math.atanh(x)
    "log" if x > 0.0 => @math.ln(x)
    "log" if x < 0.0 =>
      return Some(
        add([Float(@math.ln(-x)), mul([Float(3.141592653589793), imag])]),
      )
    "abs" => x.abs()
    "sign" => if x > 0.0 { 1.0 } else if x < 0.0 { -1.0 } else { 0.0 }
    "gamma" => gamma_double(x)
    "factorial" => gamma_double(x + 1.0)
    "erf" => erf_double(x)
    _ if special_functions.get(name) == Some(1) => {
      let v = special_double(name, [x])
      if v.is_nan() {
        return None
      }
      v
    }
    _ => return None
  }
  Some(Float(v))
}

///|
/// floor, ceil, round (half away from zero) or trunc of an exact rational.
fn round_rational(name : String, r : @num.Rational) -> @num.Integer {
  let half = @num.Rational::new(@num.Integer::one(), @num.Integer::from_int(2))
  match name {
    "floor" => r.floor()
    "ceil" => r.neg().floor().neg()
    "trunc" => if r.sign() < 0 { r.neg().floor().neg() } else { r.floor() }
    _ =>
      if r.sign() < 0 {
        (r.neg() + half).floor().neg()
      } else {
        (r + half).floor()
      }
  }
}

///|
/// The exact integer floor(x), ceil(x), round(x) or trunc(x), for a number
/// or a real constant expression such as 100 sqrt(2). Floats give exact
/// integers too: their fractional part is gone, so is the approximation.
fn integer_part(name : String, x : Expr) -> Expr? {
  match x {
    Num(r) => Some(Expr::integer(round_rational(name, r)))
    Float(f) =>
      match @num.Rational::from_double(f) {
        Some(r) => Some(Expr::integer(round_rational(name, r)))
        None => None
      }
    _ => {
      // A real constant: decide on its double value when it is clearly
      // away from the points where the answer changes.
      if free_symbols(x).length() > 0 || x is (List(_) | Rel(_, _, _)) {
        return None
      }
      match bigfloat_integer_part(name, x) {
        Some(_) as r => return r
        None => ()
      }
      guard to_double(evalf(x)) is Some(v) &&
        !v.is_nan() &&
        !v.is_inf() &&
        v.abs() < 1.0e15 else {
        return None
      }
      let edge = if name == "round" {
        (v - 0.5).floor() + 0.5
      } else {
        v.floor()
      }
      let gap = (v - edge).min(edge + 1.0 - v)
      if gap < 1.0e-9 * v.abs().max(1.0) {
        return None
      }
      match @num.Rational::from_double(v) {
        Some(r) => Some(Expr::integer(round_rational(name, r)))
        None => None
      }
    }
  }
}

///|
/// Lanczos approximation of the gamma function.
pub fn gamma_double(x : Double) -> Double {
  if x < 0.5 {
    return 3.141592653589793 /
      (@math.sin(3.141592653589793 * x) * gamma_double(1.0 - x))
  }
  let g = 7.0
  let c = [
    0.99999999999980993, 676.5203681218851, -1259.1392167224028, 771.32342877765313,
    -176.61502916214059, 12.507343278686905, -0.13857109526572012, 9.9843695780195716e-6,
    1.5056327351493116e-7,
  ]
  let x = x - 1.0
  let mut a = c[0]
  let t = x + g + 0.5
  for i in 1..<9 {
    a = a + c[i] / (x + i.to_double())
  }
  (2.0 * 3.141592653589793).sqrt() * @math.pow(t, x + 0.5) * @math.exp(-t) * a
}

///|
/// Error function, Abramowitz-Stegun 7.1.26 refined by a series near 0.
pub fn erf_double(x : Double) -> Double {
  if x.abs() < 2.0 {
    // Maclaurin series converges fast here.
    let mut sum = 0.0
    let mut term = x
    let mut n = 0
    while n < 60 {
      let contrib = term / (2 * n + 1).to_double()
      sum = sum + contrib
      if contrib.abs() < 1.0e-17 {
        break
      }
      n += 1
      term = -term * x * x / n.to_double()
    }
    return 2.0 / 3.141592653589793.sqrt() * sum
  }
  // Continued fraction for erfc for large |x|.
  let ax = x.abs()
  let mut f = 0.0
  for k = 60; k >= 1; k = k - 1 {
    f = k.to_double() / 2.0 / (ax + f)
  }
  let erfc = @math.exp(-ax * ax) / 3.141592653589793.sqrt() / (ax + f)
  if x > 0.0 {
    1.0 - erfc
  } else {
    erfc - 1.0
  }
}

///|
fn special_value(name : String, x : Expr) -> Expr? {
  match name {
    "sin" =>
      match sin_exact(x) {
        Some(v) => Some(v)
        None =>
          match x {
            Fn("asin", [y]) => Some(y)
            Const("oo" | "-oo") => Some(Fn("AccumBounds", [minus_one, one]))
            _ =>
              match split_pi_shift(x) {
                Some((rest, r)) => shift_trig("sin", rest, r)
                None => None
              }
          }
      }
    "cos" =>
      match sin_exact(add([x, mul([half, pi])])) {
        Some(v) => Some(v)
        None =>
          match x {
            Fn("acos", [y]) => Some(y)
            _ =>
              match split_pi_shift(x) {
                Some((rest, r)) => shift_trig("cos", rest, r)
                None => None
              }
          }
      }
    "tan" =>
      match pi_fraction(x, [12, 8]) {
        Some((k, d)) => Some(tan_like(tan_table(d), k, d))
        None =>
          match x {
            Fn("atan", [y]) => Some(y)
            _ => None
          }
      }
    "cot" | "sec" | "csc" =>
      // cot x = tan(pi/2 - x), sec x = csc(x + pi/2).
      match pi_fraction(x, [12, 8]) {
        Some((k, d)) =>
          Some(
            match name {
              "cot" => tan_like(tan_table(d), d / 2 - k, d)
              "sec" => sin_like(csc_table(d), k + d / 2, d)
              _ => sin_like(csc_table(d), k, d)
            },
          )
        None => None
      }
    "asin" => inverse_sin(x)
    "acos" =>
      // acos(-y) = pi - acos(y)
      if x.is_negative_term() {
        match inverse_sin(neg(x)) {
          Some(v) => Some(add([mul([half, pi]), v]))
          None => None
        }
      } else {
        match inverse_sin(x) {
          Some(v) => Some(sub(mul([half, pi]), v))
          None => None
        }
      }
    "atan" =>
      if x.is_zero() {
        Some(zero)
      } else if x.is_one() {
        Some(mul([Expr::rat(1, 4), pi]))
      } else if x == sqrt3 {
        Some(mul([Expr::rat(1, 3), pi]))
      } else if x == mul([Expr::rat(1, 3), sqrt3]) {
        Some(mul([Expr::rat(1, 6), pi]))
      } else if x is Const("oo") {
        Some(mul([half, pi]))
      } else if x is Const("-oo") {
        Some(mul([Expr::rat(-1, 2), pi]))
      } else {
        inverse_tan(x)
      }
    "sinh" | "tanh" | "asinh" | "atanh" =>
      match (name, x) {
        (_, _) if x.is_zero() => Some(zero)
        ("sinh", Fn("asinh", [y])) | ("tanh", Fn("atanh", [y])) => Some(y)
        ("sinh" | "asinh", Const("oo")) => Some(x)
        ("sinh" | "asinh", Const("-oo")) => Some(x)
        ("tanh", Const("oo")) => Some(one)
        ("tanh", Const("-oo")) => Some(minus_one)
        ("atanh", Num(r)) if r.is_one() => Some(infinity)
        _ => None
      }
    "cosh" =>
      match x {
        _ if x.is_zero() => Some(one)
        Fn("acosh", [y]) => Some(y)
        Const("oo" | "-oo") => Some(infinity)
        _ => None
      }
    "acosh" => if x.is_one() { Some(zero) } else { None }
    "log" => log_value(x)
    "abs" => abs_value(x)
    "sign" =>
      match x {
        Num(r) => Some(Expr::int(r.sign()))
        Const("pi" | "E" | "oo") => Some(one)
        Const("-oo") => Some(minus_one)
        _ if free_symbols(x).length() == 0 =>
          // A closed real number such as 1 - sqrt(2): its sign numerically.
          match evalf(x) {
            Float(d) if d > 1.0e-9 => Some(one)
            Float(d) if d < -1.0e-9 => Some(minus_one)
            _ => None
          }
        _ => None
      }
    "floor" | "ceil" | "round" | "trunc" => integer_part(name, x)
    "gamma" =>
      match x {
        Num(r) if r.is_integer() =>
          match r.to_int() {
            Some(n) if n > 0 && n <= 5001 =>
              Some(Expr::integer(@num.Integer::factorial(n - 1)))
            Some(n) if n <= 0 => Some(complex_infinity)
            _ => None
          }
        Num(r) if r.den() == @num.Integer::from_int(2) && !r.is_neg() =>
          // gamma(n + 1/2) = (2n)! / (4^n n!) sqrt(pi)
          match (r - half_q).to_int() {
            Some(n) if n <= 2000 => {
              let num = @num.Integer::factorial(2 * n)
              let den = @num.Integer::from_int(4).pow(n) *
                @num.Integer::factorial(n)
              Some(mul([Num(@num.Rational::new(num, den)), sqrt(pi)]))
            }
            _ => None
          }
        Num(r) if r.den() == @num.Integer::from_int(2) =>
          // gamma(1/2 - n) = (-4)^n n! / (2n)! sqrt(pi)
          match (half_q - r).to_int() {
            Some(n) if n <= 2000 => {
              let num = @num.Integer::from_int(-4).pow(n) *
                @num.Integer::factorial(n)
              let den = @num.Integer::factorial(2 * n)
              Some(mul([Num(@num.Rational::new(num, den)), sqrt(pi)]))
            }
            _ => None
          }
        _ => None
      }
    "erf" =>
      if x.is_zero() {
        Some(zero)
      } else if x is Const("oo") {
        Some(one)
      } else if x is Const("-oo") {
        Some(minus_one)
      } else {
        None
      }
    _ => special_value1(name, x)
  }
}

///|
let half_q : @num.Rational = @num.Rational::frac(1, 2)

///|
fn shift_trig(name : String, rest : Expr, r : @num.Rational) -> Expr? {
  // Only shifts by multiples of pi/2.
  let k = r * @num.Rational::from_int(2)
  guard k.is_integer() else { return None }
  let q = k.num().fmod(@num.Integer::from_int(4)).to_int().unwrap()
  let f = if name == "sin" { 0 } else { 1 }
  // sin(x + q*pi/2) cycles through sin, cos, -sin, -cos.
  let idx = (q + f) % 4
  Some(
    match idx {
      0 => sin(rest)
      1 => cos(rest)
      2 => neg(sin(rest))
      _ => neg(cos(rest))
    },
  )
}

///|
fn inverse_sin(x : Expr) -> Expr? {
  let table : Array[(Expr, Expr)] = [
    (zero, zero),
    (half, mul([Expr::rat(1, 6), pi])),
    (mul([half, sqrt2]), mul([Expr::rat(1, 4), pi])),
    (mul([half, sqrt3]), mul([Expr::rat(1, 3), pi])),
    (one, mul([half, pi])),
  ]
  for entry in table {
    if entry.0 == x {
      return Some(entry.1)
    }
  }
  // The other angles k*pi/d of the exact tables, in [0, pi/2].
  for d in [12, 10, 8] {
    let t = if d == 12 {
      [sin_twelfths(1), sin_twelfths(5)]
    } else if d == 10 {
      sin_table10()
    } else {
      sin_table8()
    }
    for k, v in t {
      if v == x {
        let k = if d == 12 && k == 1 { 5 } else if d == 12 { 1 } else { k }
        return Some(mul([Expr::rat(k, d), pi]))
      }
    }
  }
  // asin(sin(y)) = y only holds on [-pi/2, pi/2], so it is not applied.
  None
}

///|
/// atan of the exact values of tan at multiples of pi/12 and pi/8.
fn inverse_tan(x : Expr) -> Expr? {
  for d in [12, 8] {
    let t = tan_table(d)
    for k in 0..<(d / 2) {
      if t[k] == x {
        return Some(mul([Expr::rat(k, d), pi]))
      }
    }
  }
  None
}

///|
fn log_value(x : Expr) -> Expr? {
  match x {
    Num(r) =>
      if r.is_one() {
        Some(zero)
      } else if r.is_zero() {
        Some(neg_infinity)
      } else if r.is_neg() {
        Some(add([log(Num(r.neg())), mul([imag, pi])]))
      } else if r.num().is_one() {
        Some(neg(log(Num(r.inv()))))
      } else {
        None
      }
    Const("E") => Some(one)
    Const("oo") => Some(infinity)
    Const("I") => Some(mul([half, imag, pi]))
    Pow(Const("E"), Num(r)) => Some(Num(r))
    Pow(Const("E"), Float(f)) => Some(Float(f))
    _ => None
  }
}

///|
fn abs_value(x : Expr) -> Expr? {
  match x {
    Num(r) => Some(Num(r.abs()))
    Float(f) => Some(Float(f.abs()))
    Const("pi" | "E") => Some(x)
    Const("I") => Some(one)
    Const("oo" | "-oo" | "zoo") => Some(infinity)
    Fn("abs", _) => Some(x)
    Mul(fs) =>
      match fs[0] {
        Num(_) | Float(_) | Const("I") => {
          let rest = fs[1:].to_owned().map(f => abs(f))
          rest.push(abs_value(fs[0]).unwrap())
          Some(mul(rest))
        }
        _ => None
      }
    Pow(Const("E"), Num(_)) => Some(x)
    Pow(Num(r), Num(_)) if !r.is_neg() => Some(x)
    _ => None
  }
}

///|
/// atan2(y, x): the angle of the point (x, y), exact when the signs are known.
fn atan2_value(y : Expr, x : Expr) -> Expr {
  let held = Fn("atan2", [y, x])
  if free_symbols(y).length() > 0 || free_symbols(x).length() > 0 {
    return held
  }
  match (to_double(evalf(y)), to_double(evalf(x))) {
    (Some(yv), Some(xv)) =>
      if y is Float(_) || x is Float(_) {
        Float(@math.atan2(yv, xv))
      } else if xv > 0.0 {
        func("atan", [div(y, x)])
      } else if xv < 0.0 {
        if yv >= 0.0 {
          add([func("atan", [div(y, x)]), pi])
        } else {
          sub(func("atan", [div(y, x)]), pi)
        }
      } else if yv > 0.0 {
        div(pi, two)
      } else if yv < 0.0 {
        neg(div(pi, two))
      } else {
        held
      }
    _ => held
  }
}
