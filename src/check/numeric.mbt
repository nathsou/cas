// The numeric stage: a difference evaluated at sample points.
//
// Points are drawn from the region the assumptions allow, small "nice"
// values first so that a counterexample is easy to read, then values from
// a fixed pseudo-random sequence. Real points are evaluated with bigfloats
// at 120 working digits; complex points (for symbols assumed complex) and
// functions the bigfloat code does not know fall back to doubles.

///|
/// Working precision of the numeric stage, in decimal digits.
let work_digits = 120

///|
/// A difference counts as zero when it is this many digits below the size
/// of the two sides.
let zero_digits = 40

///|
/// Points to evaluate before calling a step plausible.
pub let sample_points = 8

///|
/// Candidates tried before giving up on finding enough valid points.
let max_candidates = 40

///|
fn q(n : Int32, d : Int32) -> @num.Rational {
  @num.Rational::frac(n, d)
}

///|
/// Real values to try, nice ones first.
let nice_reals : Array[(Int32, Int32)] = [
  (0, 1),
  (1, 1),
  (-1, 1),
  (2, 1),
  (1, 2),
  (-1, 2),
  (3, 1),
  (-2, 1),
  (1, 3),
  (3, 2),
  (5, 7),
  (-7, 5),
  (7, 3),
  (-3, 4),
  (11, 5),
  (13, 7),
  (-5, 3),
  (17, 4),
  (2, 9),
  (-9, 4),
]

///|
let nice_integers : Array[Int32] = [
  0, 1, -1, 2, -2, 3, 5, -3, 4, 7, 10, -5, 6, 11, 8,
]

///|
/// Offsets from a lower or upper bound.
let offsets : Array[(Int32, Int32)] = [
  (1, 1),
  (1, 2),
  (2, 1),
  (3, 1),
  (1, 3),
  (5, 2),
  (7, 3),
  (1, 7),
  (9, 4),
  (11, 3),
  (4, 1),
  (13, 5),
]

///|
/// Fractions of an interval.
let fractions : Array[(Int32, Int32)] = [
  (1, 2),
  (1, 3),
  (2, 3),
  (1, 4),
  (3, 4),
  (1, 5),
  (4, 5),
  (2, 7),
  (5, 7),
  (3, 8),
  (7, 9),
  (1, 9),
]

///|
/// A fixed pseudo-random sequence of rationals in (-6, 6), so that runs
/// are reproducible.
fn random_rationals(n : Int32, seed : Int32) -> Array[@num.Rational] {
  let out : Array[@num.Rational] = []
  let mut s = seed
  for _ in 0..<n {
    s = (s * 1103515245 + 12345) & 0x7fffffff
    let num = s % 1201 - 600
    s = (s * 1103515245 + 12345) & 0x7fffffff
    let den = s % 97 + 3
    out.push(q(num, den * 1))
  }
  out
}

///|
fn in_bounds(
  v : @num.Rational,
  lo : @num.Rational?,
  lo_strict : Bool,
  hi : @num.Rational?,
  hi_strict : Bool,
  nonzero : Bool,
) -> Bool {
  if nonzero && v.is_zero() {
    return false
  }
  match lo {
    Some(l) => if v < l || (lo_strict && v == l) { return false }
    None => ()
  }
  match hi {
    Some(h) => if v > h || (hi_strict && v == h) { return false }
    None => ()
  }
  true
}

///|
/// The values to try for one real symbol, in order.
fn real_candidates(a : Assumptions, x : String, seed : Int32) -> Array[Expr] {
  let (lo, lo_strict, hi, hi_strict, nonzero) = a.bounds(x)
  let raw : Array[@num.Rational] = []
  if a.is_integer_var(x) {
    let base = match (lo, hi) {
      (Some(l), _) => {
        let f = @num.Rational::from_integer(l.floor())
        if f < l || (lo_strict && f == l) {
          f + @num.Rational::one()
        } else {
          f
        }
      }
      (None, Some(h)) => {
        let f = @num.Rational::from_integer(h.floor())
        if hi_strict && f == h {
          f - @num.Rational::one()
        } else {
          f
        }
      }
      _ => @num.Rational::zero()
    }
    let step = if lo is None && hi is Some(_) {
      @num.Rational::from_int(-1)
    } else {
      @num.Rational::one()
    }
    if lo is None && hi is None {
      for k in nice_integers {
        raw.push(@num.Rational::from_int(k))
      }
    } else {
      for k in [0, 1, 2, 3, 4, 5, 7, 10, 6, 8, 9, 12, 15, 20] {
        raw.push(base + step * @num.Rational::from_int(k))
      }
    }
  } else {
    match (lo, hi) {
      (Some(l), Some(h)) => {
        if !lo_strict {
          raw.push(l)
        }
        if !hi_strict {
          raw.push(h)
        }
        for f in fractions {
          raw.push(l + (h - l) * q(f.0, f.1))
        }
      }
      (Some(l), None) => {
        if !lo_strict {
          raw.push(l)
        }
        for o in offsets {
          raw.push(l + q(o.0, o.1))
        }
      }
      (None, Some(h)) => {
        if !hi_strict {
          raw.push(h)
        }
        for o in offsets {
          raw.push(h - q(o.0, o.1))
        }
      }
      (None, None) => {
        for v in nice_reals {
          raw.push(q(v.0, v.1))
        }
        for r in random_rationals(20, seed) {
          raw.push(r)
        }
      }
    }
  }
  raw
  .filter(v => in_bounds(v, lo, lo_strict, hi, hi_strict, nonzero))
  .map(v => Expr::Num(v))
}

///|
/// Values to try for a complex symbol.
fn complex_candidates() -> Array[Expr] {
  let pts : Array[(Int32, Int32, Int32, Int32)] = [
    (1, 1, 1, 1),
    (1, 2, -1, 1),
    (-1, 1, 2, 1),
    (2, 1, 0, 1),
    (-1, 1, 0, 1),
    (0, 1, 1, 1),
    (-2, 1, -1, 2),
    (3, 2, 1, 3),
    (-3, 4, -5, 3),
    (5, 3, 7, 4),
    (-7, 5, 3, 2),
    (1, 3, -9, 4),
  ]
  pts.map(p => {
    @expr.add([Num(q(p.0, p.1)), @expr.mul([Num(q(p.2, p.3)), @expr.imag])])
  })
}

///|
/// The sample points for a set of symbols: point i gives symbol j its
/// (i + 3j)-th candidate, so that symbols do not all take the same value.
pub fn sample_points_for(
  a : Assumptions,
  vars : Array[String],
  n : Int32,
) -> Array[Map[String, Expr]] {
  let cands = vars.mapi((j, x) => {
    if a.is_complex(x) {
      complex_candidates()
    } else {
      real_candidates(a, x, 7919 * (j + 1))
    }
  })
  let out : Array[Map[String, Expr]] = []
  if vars.is_empty() {
    out.push(Map([]))
    return out
  }
  if cands.iter().any(c => c.is_empty()) {
    return out
  }
  for i in 0..<n {
    let m : Map[String, Expr] = Map([])
    for j, x in vars {
      let c = cands[j]
      m[x] = c[(i + 3 * j) % c.length()]
    }
    out.push(m)
  }
  out
}

///|
/// The result of evaluating a quantity at a point.
pub(all) enum Eval {
  /// Defined, with its sign (0 when it vanishes to the working precision)
  /// and its decimal magnitude.
  Real(Int32, Int32)
  /// Defined, but only known in double precision (complex points, or
  /// functions bigfloats do not cover): |value| and a scale to compare to.
  Approx(Double, Double)
  /// Not defined there: a pole, or not real for a real point.
  Undefined
  /// Cannot be evaluated: an unknown function or an inert form.
  Opaque
}

///|
/// Whether an expression can be evaluated numerically at all: every
/// function in it is known to the numeric code.
fn evaluable(e : Expr) -> Bool {
  match e {
    Fn("Integral" | "Sum" | "Limit" | "Derivative" | "Product", _) => false
    Fn(name, args) =>
      (@expr.special_functions.contains(name) || known_function(name)) &&
      args.iter().all(evaluable)
    _ => e.args().iter().all(evaluable)
  }
}

///|
fn known_function(name : String) -> Bool {
  name
  is ("sin"
  | "cos"
  | "tan"
  | "cot"
  | "sec"
  | "csc"
  | "asin"
  | "acos"
  | "atan"
  | "acot"
  | "atan2"
  | "sinh"
  | "cosh"
  | "tanh"
  | "asinh"
  | "acosh"
  | "atanh"
  | "log"
  | "ln"
  | "exp"
  | "sqrt"
  | "abs"
  | "sign"
  | "factorial"
  | "gamma"
  | "erf"
  | "floor"
  | "ceiling"
  | "bigfloat")
}

///|
/// Whether a value is a pole or an undefined result.
fn undefined_value(v : Expr) -> Bool {
  @expr.has(v, @expr.complex_infinity) ||
  @expr.has(v, @expr.nan) ||
  @expr.has(v, @expr.infinity) ||
  @expr.has(v, @expr.neg_infinity)
}

///|
/// Evaluates a closed expression (no free symbols). `complex` allows
/// complex values, as at a complex sample point.
pub fn evaluate(v : Expr, complex : Bool) -> Eval {
  @expr.principal_roots.val = true
  let r = evaluate_principal(v, complex)
  @expr.principal_roots.val = false
  r
}

///|
fn evaluate_principal(v : Expr, complex : Bool) -> Eval {
  if undefined_value(v) {
    return Undefined
  }
  if !evaluable(v) {
    return Opaque
  }
  match v {
    Num(r) =>
      return if r.is_zero() {
        Real(0, -2147483647)
      } else {
        let (s, m) = @expr.real_estimate(v, 30) catch { _ => (r.sign(), 0) }
        Real(s, m)
      }
    _ => ()
  }
  if !complex {
    try {
      let (s, m) = @expr.real_estimate(v, work_digits)
      return Real(s, m)
    } catch {
      @expr.BigFloatError(msg) =>
        if !msg.contains("not available at high precision") {
          // Not real, or a pole: outside the real domain.
          return Undefined
        }
    }
  }
  match @expr.complex_value(@expr.evalf(v)) {
    Some(z) => {
      if z.is_nan() || z.abs().is_inf() {
        return Undefined
      }
      if !complex && z.im.abs() > 1.0e-12 * (1.0 + z.re.abs()) {
        return Undefined
      }
      Approx(z.abs(), 1.0)
    }
    None => Opaque
  }
}

///|
/// Whether `d` vanishes at a point, given the sizes of the two sides
/// there: Some(true) if it does, Some(false) if not, None if undefined.
pub fn vanishes(d : Eval, left : Eval, right : Eval) -> Bool? {
  let scale_mag = fn(e : Eval) -> Int32 {
    match e {
      Real(s, m) if s != 0 => m
      _ => 0
    }
  }
  let scale_abs = fn(e : Eval) -> Double {
    match e {
      Approx(x, _) => x
      Real(s, m) if s != 0 => @math.pow(10.0, m.to_double())
      _ => 0.0
    }
  }
  match d {
    Undefined | Opaque => None
    Real(s, m) => {
      if left is Undefined || right is Undefined {
        return None
      }
      let scale = Int32::max(0, Int32::max(scale_mag(left), scale_mag(right)))
      Some(s == 0 || m < scale - zero_digits)
    }
    Approx(x, _) => {
      if left is Undefined || right is Undefined {
        return None
      }
      let scale = 1.0 +
        (if scale_abs(left) > scale_abs(right) {
          scale_abs(left)
        } else {
          scale_abs(right)
        })
      Some(x < 1.0e-9 * scale)
    }
  }
}

///|
/// The value of an expression at a point, for showing: exact when it is
/// a rational number, else to 10 digits.
pub fn shown_value(e : Expr, at : Map[String, Expr]) -> Expr {
  let v = @expr.subs_map(e, at)
  match v {
    Num(_) => v
    _ if undefined_value(v) => Str("undefined")
    _ =>
      if @expr.free_symbols(v).is_empty() && evaluable(v) {
        @expr.principal_roots.val = true
        let h = @expr.high_precision(v, 10) catch { _ => @expr.evalf(v) }
        @expr.principal_roots.val = false
        if h.is_number() || h is Fn("bigfloat", _) || h is Mul(_) {
          h
        } else {
          @expr.evalf(v)
        }
      } else {
        v
      }
  }
}

///|
fn show(e : Eval) -> String {
  match e {
    Real(s, m) => "Real(\{s}, \{m})"
    Approx(x, _) => "Approx(\{x})"
    Undefined => "Undefined"
    Opaque => "Opaque"
  }
}
