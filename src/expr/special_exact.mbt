// Exact values of the special functions.

///|
fn int_of(x : Expr) -> Int? {
  match x {
    Num(r) if r.is_integer() => r.to_int()
    _ => None
  }
}

///|
/// 1 + 1/2^r + … + 1/n^r, exactly.
fn harmonic_r(n : Int, r : Int) -> @num.Rational {
  let mut s = @num.Rational::zero()
  for k in 1..=n {
    s = s + @num.Rational::from_integer(@num.Integer::from_int(k).pow(r)).inv()
  }
  s
}

///|
/// ζ(n) for an integer n: rational multiples of π^n for even n > 0,
/// rationals for n <= 0.
fn zeta_integer(n : Int) -> Expr? {
  if n == 0 {
    return Some(Expr::rat(-1, 2))
  }
  if n == 1 {
    return Some(complex_infinity)
  }
  if n < 0 {
    // ζ(-m) = (-1)^m B_(m + 1)/(m + 1)
    let m = -n
    if m > 2000 {
      return None
    }
    let b = bernoulli_number(m + 1) / @num.Rational::from_int(m + 1)
    return Some(Num(if m % 2 == 0 { b } else { b.neg() }))
  }
  if n % 2 == 1 || n > 2000 {
    return None
  }
  // ζ(2k) = (-1)^(k+1) B_2k (2π)^2k / (2 (2k)!)
  let k = n / 2
  let mut c = bernoulli_number(n) *
    @num.Rational::from_integer(@num.Integer::from_int(2).pow(n - 1)) /
    @num.Rational::from_integer(@num.Integer::factorial(n))
  if k % 2 == 0 {
    c = c.neg()
  }
  Some(mul([Num(c), pow(pi, Expr::int(n))]))
}

///|
fn special_value1(name : String, x : Expr) -> Expr? {
  let euler = Const("euler_gamma")
  match (name, x) {
    ("erfc", Num(r)) if r.is_zero() => Some(one)
    ("erfc", Const("oo")) => Some(zero)
    ("erfc", Const("-oo")) => Some(Expr::int(2))
    ("zeta", Const("oo")) => Some(one)
    ("zeta", _) => int_of(x).bind(zeta_integer)
    ("digamma", Const("oo")) => Some(infinity)
    ("digamma", Num(r)) =>
      match int_of(x) {
        Some(n) if n <= 0 => Some(complex_infinity)
        Some(n) if n <= 10000 => Some(add([Num(harmonic_r(n - 1, 1)), neg(euler)]))
        Some(_) => None
        None =>
          if r.den() == @num.Integer::from_int(2) && !r.is_neg() {
            // ψ(m + 1/2) = -γ - 2 log 2 + sum_(k <= m) 2/(2k - 1)
            match (r - half_q).to_int() {
              Some(m) if m <= 10000 => {
                let mut s = @num.Rational::zero()
                for k in 1..=m {
                  s = s + @num.Rational::frac(2, 2 * k - 1)
                }
                Some(
                  add([
                    Num(s),
                    neg(euler),
                    mul([Expr::int(-2), log(Expr::int(2))]),
                  ]),
                )
              }
              _ => None
            }
          } else {
            None
          }
      }
    ("lambertw", Num(r)) if r.is_zero() => Some(zero)
    ("lambertw", Const("E")) => Some(one)
    ("lambertw", Const("oo")) => Some(infinity)
    // W(c e^c) = c for c >= -1.
    ("lambertw", Mul([Num(c), Pow(Const("E"), Num(c2))])) if c == c2 &&
      c.compare(@num.Rational::from_int(-1)) >= 0 => Some(Num(c))
    ("Si", Num(r)) if r.is_zero() => Some(zero)
    ("Si", Const("oo")) => Some(mul([half, pi]))
    ("Si", Const("-oo")) => Some(mul([Expr::rat(-1, 2), pi]))
    ("Ci", Const("oo")) => Some(zero)
    ("Ci", Num(r)) if r.is_zero() => Some(neg_infinity)
    ("Ei", Num(r)) if r.is_zero() => Some(neg_infinity)
    ("Ei", Const("oo")) => Some(infinity)
    ("Ei", Const("-oo")) => Some(zero)
    ("li", Num(r)) if r.is_zero() => Some(zero)
    ("li", Num(r)) if r.is_one() => Some(neg_infinity)
    ("li", Const("oo")) => Some(infinity)
    ("elliptic_k", Num(r)) if r.is_zero() => Some(mul([half, pi]))
    ("elliptic_k", Num(r)) if r.is_one() => Some(infinity)
    ("elliptic_e", Num(r)) if r.is_zero() => Some(mul([half, pi]))
    ("elliptic_e", Num(r)) if r.is_one() => Some(one)
    _ => None
  }
}

///|
fn special_value2(name : String, a : Expr, x : Expr) -> Expr? {
  match name {
    "beta" =>
      if a is Num(_) && x is Num(_) {
        let g1 = func("gamma", [a])
        let g2 = func("gamma", [x])
        let g3 = func("gamma", [add([a, x])])
        let ok = (g : Expr) => !(g is Fn(_, _)) && g != complex_infinity
        if ok(g1) && ok(g2) && ok(g3) {
          Some(div(mul([g1, g2]), g3))
        } else {
          None
        }
      } else {
        None
      }
    "polygamma" =>
      match int_of(a) {
        Some(0) => Some(func("digamma", [x]))
        Some(n) if n > 0 =>
          match x {
            Const("oo") => Some(zero)
            Num(_) =>
              match int_of(x) {
                Some(m) if m <= 0 => Some(complex_infinity)
                Some(m) if m <= 10000 && n <= 1000 => {
                  // (-1)^(n+1) n! (ζ(n + 1) - H_(m-1)^(n+1))
                  let f = Num(
                    @num.Rational::from_integer(@num.Integer::factorial(n)),
                  )
                  let z = func("zeta", [Expr::int(n + 1)])
                  let v = mul([
                    f,
                    sub(z, Num(harmonic_r(m - 1, n + 1))),
                  ])
                  Some(if n % 2 == 0 { neg(v) } else { v })
                }
                _ => None
              }
            _ => None
          }
        _ => None
      }
    _ => bessel_value(name, a, x)
  }
}

///|
fn bessel_value(name : String, nu : Expr, x : Expr) -> Expr? {
  guard nu is Num(r) else { return None }
  // Negative integer orders.
  if r.is_integer() && r.is_neg() {
    let m = Num(r.neg())
    let odd = !r.num().is_even()
    return match name {
      "besselj" | "bessely" => {
        let v = func(name, [m, x])
        Some(if odd { neg(v) } else { v })
      }
      "besseli" => Some(func(name, [m, x]))
      _ => Some(func(name, [m, x]))
    }
  }
  if name == "besselk" && r.is_neg() {
    return Some(func(name, [Num(r.neg()), x]))
  }
  if x is Num(z) && z.is_zero() {
    return match name {
      "besselj" | "besseli" =>
        if r.is_zero() {
          Some(one)
        } else if !r.is_neg() {
          Some(zero)
        } else {
          None
        }
      "bessely" => if !r.is_neg() { Some(neg_infinity) } else { None }
      _ => Some(infinity)
    }
  }
  // Half-integer orders ±1/2 are elementary.
  let h = r == half_q
  let mh = r == @num.Rational::frac(-1, 2)
  if !(h || mh) {
    return None
  }
  let c = sqrt(div(Expr::int(2), mul([pi, x])))
  match name {
    "besselj" => Some(mul([c, if h { sin(x) } else { cos(x) }]))
    "bessely" => Some(if h { neg(mul([c, cos(x)])) } else { mul([c, sin(x)]) })
    "besseli" =>
      Some(mul([c, func(if h { "sinh" } else { "cosh" }, [x])]))
    _ =>
      Some(mul([sqrt(div(pi, mul([Expr::int(2), x]))), exp(neg(x))]))
  }
}
