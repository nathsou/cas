// Number utilities: continued fractions, rational approximation and
// conversion between bases.

///|
/// floor(n / d) and n - d floor(n / d), for d > 0.
fn floor_divrem(
  n : @num.Integer,
  d : @num.Integer,
) -> (@num.Integer, @num.Integer) {
  let (q, r) = n.tdivrem(d)
  if r.is_neg() {
    (q - @num.Integer::one(), r + d)
  } else {
    (q, r)
  }
}

///|
/// The continued fraction of a rational, at most `limit` terms.
fn cf_of_rational(r : @num.Rational, limit : Int) -> Array[@num.Integer] {
  let out = []
  let mut n = r.num()
  let mut d = r.den()
  while !d.is_zero() && out.length() < limit {
    let (q, rem) = floor_divrem(n, d)
    out.push(q)
    n = d
    d = rem
  }
  out
}

///|
fn is_real_closed(e : Expr) -> Bool {
  @expr.free_symbols(e).length() == 0 &&
  !@expr.has(e, Const("I")) &&
  !(e is (List(_) | Rel(_, _, _) | Str(_) | Bool(_)))
}

///|
/// The first n terms of the continued fraction of a closed real expression:
/// those that agree for two precisions, more if need be.
fn cf_of_value(e : Expr, n : Int, name : String) -> Array[@num.Integer] raise EvalError {
  let approx = (d : Int) => @expr.decimal_approximation(e, d) catch {
    @expr.BigFloatError(msg) => raise EvalError("\{name}: \{msg}")
  }
  match e {
    Num(r) => return cf_of_rational(r, n)
    // A float, as shown: 0.1 is 1/10.
    Float(_) => return cf_of_rational(approx(20), n)
    _ => ()
  }
  let mut p = n + 30
  while p <= 40000 {
    let t1 = cf_of_rational(approx(p), n + 1)
    let t2 = cf_of_rational(approx(2 * p), n + 1)
    let mut k = 0
    while k < t1.length() && k < t2.length() && t1[k] == t2[k] {
      k += 1
    }
    if k >= n {
      return t1[0:n].to_owned()
    }
    // Both end early and agree: the number is rational to 2p digits, as
    // a float is.
    if k == t1.length() && k == t2.length() {
      return t1
    }
    p = 2 * p
  }
  raise EvalError("\{name}: could not compute \{n} terms")
}

///|
/// The terms n of continued_fraction(x, n): at most 2000 for an irrational
/// number, all of them for a rational.
fn cf_terms(a : Array[Expr], name : String) -> Array[@num.Integer]? raise EvalError {
  let x = a[0]
  if !is_real_closed(x) {
    if @expr.has(x, Const("I")) {
      raise EvalError("\{name}: \{@expr.to_text(x)} is not a real number")
    }
    return None
  }
  let n = if a.length() == 2 {
    match count_of(a[1], name, 2000) {
      Some(k) => k
      None => raise EvalError("\{name}: the number of terms must be an integer")
    }
  } else {
    match x {
      Num(_) | Float(_) => 100000
      _ => 20
    }
  }
  Some(cf_of_value(x, n, name))
}

///|
/// The simplest rational in [lo, hi]: the one with the smallest
/// denominator, then the smallest numerator in absolute value.
fn simplest_between(lo : @num.Rational, hi : @num.Rational) -> @num.Rational {
  if lo.sign() <= 0 && hi.sign() >= 0 {
    return @num.Rational::zero()
  }
  if hi.sign() < 0 {
    return simplest_between(hi.neg(), lo.neg()).neg()
  }
  let fl = lo.floor()
  let f = @num.Rational::from_integer(fl)
  if f == lo {
    return lo
  }
  let next = @num.Rational::from_integer(fl + @num.Integer::one())
  if next.compare(hi) <= 0 {
    return next
  }
  f + simplest_between((hi - f).inv(), (lo - f).inv()).inv()
}

///|
fn rationalize(x : Expr, dx : Expr?) -> Expr raise EvalError {
  if !is_real_closed(x) {
    return match dx {
      Some(d) => Fn("rationalize", [x, d])
      None => Fn("rationalize", [x])
    }
  }
  let approx = (e : Expr, d : Int) => @expr.decimal_approximation(e, d) catch {
    @expr.BigFloatError(msg) => raise EvalError("rationalize: \{msg}")
  }
  match dx {
    None =>
      match x {
        Num(_) => x
        Float(_) => {
          // The simplest rational that the float, as shown, approximates
          // to its 15 digits, if it is a simple one.
          let r = approx(x, 20)
          if r.is_zero() {
            return @expr.zero
          }
          let tol = r.abs() * @num.Rational::new(
              @num.Integer::one(),
              @num.Integer::from_int(10).pow(14),
            )
          let s = simplest_between(r - tol, r + tol)
          if s.den().compare(@num.Integer::from_int(1000000)) <= 0 {
            Num(s)
          } else {
            x
          }
        }
        _ => x
      }
    Some(d) => {
      guard is_real_closed(d) else {
        raise EvalError("rationalize: the tolerance must be a number")
      }
      let t = approx(d, 30).abs()
      let r = match x {
        Num(r) => r
        _ => approx(x, 40)
      }
      Num(simplest_between(r - t, r + t))
    }
  }
}

///|
fn convergents_of(terms : Array[Expr]) -> Array[Expr] {
  // p_k = a_k p_(k-1) + p_(k-2), q_k likewise.
  let out = []
  let mut p0 = @expr.one
  let mut q0 = @expr.zero
  let mut p1 = @expr.zero
  let mut q1 = @expr.one
  for t in terms {
    let p = @expr.add([@expr.mul([t, p0]), p1])
    let q = @expr.add([@expr.mul([t, q0]), q1])
    out.push(@expr.div(p, q))
    p1 = p0
    q1 = q0
    p0 = p
    q0 = q
  }
  out
}

///|
let digit_chars : String = "0123456789abcdefghijklmnopqrstuvwxyz"

///|
fn base_arg(e : Expr, name : String) -> Int raise EvalError {
  let b = int_arg(e, "the base")
  if b < 2 || b > 36 {
    raise EvalError("\{name}: the base must be between 2 and 36")
  }
  b
}

///|
fn numutil_builtin(name : String, a : Array[Expr]) -> Expr? raise EvalError {
  let r : Expr = match name {
    "continued_fraction" | "contfrac" => {
      arity(name, a, 1, 2)
      match cf_terms(a, name) {
        Some(ts) => List(ts.map(Expr::integer))
        None => Fn(name, a)
      }
    }
    "convergents" => {
      arity(name, a, 1, 2)
      match a[0] {
        List(ts) => {
          if a.length() == 2 {
            raise EvalError("convergents: give the terms or a number, not both")
          }
          List(convergents_of(ts))
        }
        _ =>
          match cf_terms(a, name) {
            Some(ts) => List(convergents_of(ts.map(Expr::integer)))
            None => Fn(name, a)
          }
      }
    }
    "from_continued_fraction" | "from_contfrac" => {
      arity(name, a, 1, 1)
      let ts = list_arg(a[0], name)
      if ts.is_empty() {
        raise EvalError("\{name}: the list is empty")
      }
      // From the last term back: a_k + 1/(…).
      let mut v = ts[ts.length() - 1]
      for i = ts.length() - 2; i >= 0; i = i - 1 {
        if v is Num(z) && z.is_zero() {
          raise EvalError("\{name}: division by zero")
        }
        v = @expr.add([ts[i], @expr.div(@expr.one, v)])
      }
      v
    }
    "rationalize" => {
      arity(name, a, 1, 2)
      let dx = if a.length() == 2 { Some(a[1]) } else { None }
      thread(a[0], x => rationalize(x, dx))
    }
    "from_digits" => {
      arity(name, a, 1, 2)
      let ds = list_arg(a[0], name)
      let b = if a.length() == 2 { a[1] } else { Expr::int(10) }
      // Sum of d_i b^(k - i), so that a symbolic base gives a polynomial.
      let k = ds.length()
      @expr.add(
        Array::makei(k, i => @expr.mul([ds[i], @expr.pow(b, Expr::int(k - 1 - i))])),
      )
    }
    "to_base" => {
      arity(name, a, 2, 2)
      let n = big_arg(a[0], "n")
      let b = base_arg(a[1], name)
      let ds = n.abs().digits(b)
      let sb = StringBuilder()
      if n.is_neg() {
        sb.write_char('-')
      }
      for d in ds {
        sb.write_char(digit_chars[d].to_int().unsafe_to_char())
      }
      Str(sb.to_string())
    }
    "from_base" => {
      arity(name, a, 2, 2)
      let s = match a[0] {
        Str(s) => s
        _ => raise EvalError("from_base expects a string of digits, such as \"ff\"")
      }
      let b = base_arg(a[1], name)
      let bb = @num.Integer::from_int(b)
      let mut v = @num.Integer::zero()
      let mut neg = false
      let mut any = false
      for i, c in s {
        if i == 0 && c == '-' {
          neg = true
          continue
        }
        if c == '_' {
          continue
        }
        let lc = if c >= 'A' && c <= 'Z' {
          (c.to_int() + 32).unsafe_to_char()
        } else {
          c
        }
        let d = match digit_chars.find(lc.to_string()) {
          Some(d) if d < b => d
          _ => raise EvalError("from_base: '\{c}' is not a digit in base \{b}")
        }
        v = v * bb + @num.Integer::from_int(d)
        any = true
      }
      if !any {
        raise EvalError("from_base: no digits")
      }
      Expr::integer(if neg { v.neg() } else { v })
    }
    _ => return None
  }
  Some(r)
}
