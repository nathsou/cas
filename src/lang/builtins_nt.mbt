// Number theory builtins.

///|
fn big_arg(e : Expr, what : String) -> @num.Integer raise EvalError {
  match integer_of(e) {
    Some(i) => i
    None => raise EvalError("\{what} must be an integer, got \{@expr.to_text(e)}")
  }
}

///|
fn pos_arg(e : Expr, what : String) -> @num.Integer raise EvalError {
  let n = big_arg(e, what)
  if n.sign() <= 0 {
    raise EvalError("\{what} must be positive")
  }
  n
}

///|
fn double_of_int(n : @num.Integer, what : String, limit : Double) -> Double raise EvalError {
  let d = n.to_double()
  if d > limit {
    raise EvalError("\{what} is too large (limit \{@expr.format_double(limit)})")
  }
  d
}

///|
fn ints(xs : Array[@num.Integer]) -> Expr {
  List(xs.map(Expr::integer))
}

///|
fn num_of_double(d : Double) -> Expr {
  Expr::integer(@num.Integer::parse(d.to_int64().to_string()).unwrap())
}

///|
fn nt_builtin(name : String, a : Array[Expr]) -> Expr? raise EvalError {
  let r = match name {
    "primepi" | "prime_pi" => {
      arity(name, a, 1, 1)
      let n = big_arg(a[0], "n")
      if n.sign() <= 0 {
        return Some(@expr.zero)
      }
      num_of_double(@num.prime_pi(double_of_int(n, "primepi: n", 1.0e11)))
    }
    "prime" | "nthprime" => {
      arity(name, a, 1, 1)
      let n = pos_arg(a[0], "prime: n")
      num_of_double(@num.nth_prime(double_of_int(n, "prime: n", 2.0e9)))
    }
    "primes" => {
      arity(name, a, 1, 2)
      let (lo, hi) = if a.length() == 1 {
        (@num.Integer::from_int(2), big_arg(a[0], "the bound"))
      } else {
        (big_arg(a[0], "the lower bound"), big_arg(a[1], "the upper bound"))
      }
      let lo_d = Double::max(lo.to_double(), 0.0)
      let hi_d = double_of_int(hi, "primes: the upper bound", 1.0e15)
      if hi_d - lo_d > 2.0e7 {
        raise EvalError("primes: the range is too wide (at most 20 million numbers)")
      }
      List(@num.primes_between(lo_d, hi_d).map(num_of_double))
    }
    "prevprime" => {
      arity(name, a, 1, 1)
      match big_arg(a[0], "n").prev_prime() {
        Some(p) => Expr::integer(p)
        None => raise EvalError("prevprime: there is no prime below \{@expr.to_text(a[0])}")
      }
    }
    "primefactors" => {
      arity(name, a, 1, 1)
      let (fs, _) = pos_arg(a[0], "n").factor()
      ints(fs.map(pk => pk.0))
    }
    "totient" | "phi" | "eulerphi" => {
      arity(name, a, 1, 1)
      Expr::integer(pos_arg(a[0], "n").totient())
    }
    "carmichael" => {
      arity(name, a, 1, 1)
      Expr::integer(pos_arg(a[0], "n").carmichael())
    }
    "divisors" => {
      arity(name, a, 1, 1)
      let n = pos_arg(a[0], "n")
      if n.bit_length() > 200 {
        raise EvalError("divisors: n is too large")
      }
      let ds = n.divisors()
      if ds.length() > 100000 {
        raise EvalError("divisors: too many divisors to list (\{ds.length()})")
      }
      ints(ds)
    }
    "sigma" | "divisor_sigma" => {
      arity(name, a, 1, 2)
      let k = if a.length() == 2 { int_arg(a[1], "k") } else { 1 }
      if k < 0 {
        raise EvalError("sigma: k must be non-negative")
      }
      Expr::integer(pos_arg(a[0], "n").divisor_sigma(k))
    }
    "numdivisors" | "tau" => {
      arity(name, a, 1, 1)
      Expr::integer(pos_arg(a[0], "n").divisor_sigma(0))
    }
    "mobius" | "moebius" => {
      arity(name, a, 1, 1)
      Expr::int(pos_arg(a[0], "n").mobius())
    }
    "jacobi" | "legendre" => {
      arity(name, a, 2, 2)
      let n = big_arg(a[1], "the modulus")
      if name == "legendre" && (!n.is_prime() || n.is_even()) {
        raise EvalError("legendre: the modulus must be an odd prime")
      }
      match @num.Integer::jacobi(big_arg(a[0], "a"), n) {
        Some(v) => Expr::int(v)
        None => raise EvalError("jacobi: the modulus must be odd and positive")
      }
    }
    "modinv" | "invmod" => {
      arity(name, a, 2, 2)
      let m = big_arg(a[1], "the modulus")
      if m.is_zero() {
        raise EvalError("modinv: the modulus must not be zero")
      }
      match big_arg(a[0], "a").modinv(m) {
        Some(v) => Expr::integer(v)
        None => raise EvalError("modinv: \{@expr.to_text(a[0])} has no inverse modulo \{@expr.to_text(a[1])}")
      }
    }
    "gcdex" | "xgcd" | "egcd" => {
      arity(name, a, 2, 2)
      let x = big_arg(a[0], "a")
      let y = big_arg(a[1], "b")
      let (g, s, t) = @num.Integer::xgcd(x, y)
      if g.is_neg() {
        ints([g.neg(), s.neg(), t.neg()])
      } else {
        ints([g, s, t])
      }
    }
    "crt" | "chinese" => {
      arity(name, a, 2, 2)
      guard (a[0], a[1]) is (List(rs), List(ms)) && rs.length() == ms.length() && rs.length() > 0 else {
        raise EvalError("crt expects two lists of the same length: remainders and moduli")
      }
      let ri = rs.map(x => big_arg(x, "each remainder"))
      let mi = ms.map(x => {
        let m = big_arg(x, "each modulus")
        if m.is_zero() {
          raise EvalError("crt: moduli must not be zero")
        }
        m
      })
      match @num.crt(ri, mi) {
        Some((x, _)) => Expr::integer(x)
        None => raise EvalError("crt: the congruences have no common solution")
      }
    }
    "order" | "multiplicative_order" | "ordermod" => {
      arity(name, a, 2, 2)
      let n = pos_arg(a[1], "the modulus")
      match big_arg(a[0], "a").mult_order(n) {
        Some(o) => Expr::integer(o)
        None => raise EvalError("order: a and n must be coprime")
      }
    }
    "primitive_root" | "primroot" => {
      arity(name, a, 1, 1)
      match pos_arg(a[0], "n").primitive_root() {
        Some(g) => Expr::integer(g)
        None => raise EvalError("primitive_root: \{@expr.to_text(a[0])} has no primitive root")
      }
    }
    "discrete_log" | "dlog" => {
      arity(name, a, 3, 3)
      let n = pos_arg(a[2], "the modulus")
      let r = @num.Integer::discrete_log(big_arg(a[0], "the base"), big_arg(a[1], "b"), n) catch {
        Failure(msg) => raise EvalError(msg)
        e => raise EvalError("\{e}")
      }
      match r {
        Some(x) => Expr::integer(x)
        None => raise EvalError("discrete_log: no solution")
      }
    }
    "sqrtmod" | "sqrt_mod" => {
      arity(name, a, 2, 2)
      let p = pos_arg(a[1], "the modulus")
      if !p.is_prime() {
        raise EvalError("sqrtmod: the modulus must be prime")
      }
      ints(big_arg(a[0], "a").sqrt_mod_prime(p))
    }
    "fibonacci" | "fib" | "lucas" => {
      arity(name, a, 1, 1)
      let n = int_arg(a[0], "n")
      if n.abs() > 1000000 {
        raise EvalError("\{name}: n is too large")
      }
      Expr::integer(if name == "lucas" { @num.lucas(n) } else { @num.fibonacci(n) })
    }
    "digits" => {
      arity(name, a, 1, 2)
      let b = if a.length() == 2 { int_arg(a[1], "the base") } else { 10 }
      if b < 2 {
        raise EvalError("digits: the base must be at least 2")
      }
      List(big_arg(a[0], "n").digits(b).map(d => Expr::int(d)))
    }
    "primorial" => {
      arity(name, a, 1, 1)
      let n = int_arg(a[0], "n")
      if n > 1000000 {
        raise EvalError("primorial: n is too large")
      }
      Expr::integer(@num.primorial(Int::max(n, 0)))
    }
    "isqrt" => {
      arity(name, a, 1, 1)
      let n = big_arg(a[0], "n")
      if n.is_neg() {
        raise EvalError("isqrt: n must be non-negative")
      }
      Expr::integer(n.isqrt())
    }
    "iroot" => {
      arity(name, a, 2, 2)
      let n = big_arg(a[0], "n")
      let k = int_arg(a[1], "k")
      if n.is_neg() || k < 1 {
        raise EvalError("iroot: needs n >= 0 and k >= 1")
      }
      Expr::integer(n.iroot(k))
    }
    "issquare" => {
      arity(name, a, 1, 1)
      let n = big_arg(a[0], "n")
      Bool(!n.is_neg() && n.isqrt().pow(2) == n)
    }
    "listplot" | "scatter" => {
      arity(name, a, 1, 1)
      guard a[0] is List(items) && items.length() > 0 else {
        raise EvalError("listplot expects a non-empty list of values, [x, y] pairs or complex numbers")
      }
      // A list with a non-real number in it is a list of points of the
      // complex plane: z is drawn at (re z, im z).
      fn non_real(v : Expr) -> Bool {
        match v {
          List(_) => false
          _ =>
            @expr.free_symbols(v).length() == 0 &&
            (match @expr.complex_value(v) {
              Some(z) => z.im != 0.0
              None => false
            })
        }
      }

      let plane = items.iter().any(non_real)
      let pts : Array[Expr] = items.mapi((i, v : Expr) => {
        match v {
          List([x, y]) => Expr::List([x, y])
          z if plane =>
            match @expr.complex_value(z) {
              Some(c) => Expr::List([Float(c.re), Float(c.im)])
              None => Expr::List([z, Expr::int(0)])
            }
          y => Expr::List([Expr::int(i + 1), y])
        }
      })
      for p in pts {
        guard p is List([x, y]) &&
          @expr.to_double(@expr.evalf(x)) is Some(_) &&
          @expr.to_double(@expr.evalf(y)) is Some(_) else {
          raise EvalError("listplot: every point must be numeric")
        }
      }
      if plane {
        Fn("ListPlot", [List(pts), Bool(true)])
      } else {
        Fn("ListPlot", [List(pts)])
      }
    }
    _ => return None
  }
  Some(r)
}
