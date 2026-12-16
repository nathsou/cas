// Builtin functions of the notebook language.

///|
/// Parses a decimal literal such as 1.25 or 3e-4 exactly, then rounds.
fn parse_decimal(s : String) -> Double? {
  let chars = s.to_array()
  let mut mant = @num.Integer::zero()
  let ten = @num.Integer::from_int(10)
  let mut scale = 0
  let mut i = 0
  let mut seen_dot = false
  let mut digits = 0
  while i < chars.length() && chars[i] != 'e' && chars[i] != 'E' {
    let c = chars[i]
    if c == '.' {
      if seen_dot {
        return None
      }
      seen_dot = true
    } else if c >= '0' && c <= '9' {
      mant = mant
        .mul(ten)
        .add(@num.Integer::from_int(c.to_int() - '0'.to_int()))
      digits += 1
      if seen_dot {
        scale -= 1
      }
    } else {
      return None
    }
    i += 1
  }
  if digits == 0 {
    return None
  }
  if i < chars.length() {
    i += 1
    let mut sign = 1
    if i < chars.length() && (chars[i] == '-' || chars[i] == '+') {
      if chars[i] == '-' {
        sign = -1
      }
      i += 1
    }
    let mut ex = 0
    let mut nd = 0
    while i < chars.length() && chars[i] >= '0' && chars[i] <= '9' {
      ex = ex * 10 + (chars[i].to_int() - '0'.to_int())
      if ex > 100000 {
        return None
      }
      nd += 1
      i += 1
    }
    if nd == 0 || i < chars.length() {
      return None
    }
    scale += sign * ex
  }
  if scale > 400 {
    return Some(if mant.is_zero() { 0.0 } else { @double.infinity })
  }
  if scale < -400 - digits {
    return Some(0.0)
  }
  let r = if scale >= 0 {
    @num.Rational::from_integer(mant.mul(ten.pow(scale)))
  } else {
    @num.Rational::new(mant, ten.pow(-scale))
  }
  Some(r.to_double())
}

///|
fn sym_name(e : Expr, what : String) -> String raise EvalError {
  match e {
    Sym(s) => s
    _ => raise EvalError("\{what} must be a symbol, got \{@expr.to_text(e)}")
  }
}

///|
fn int_arg(e : Expr, what : String) -> Int32 raise EvalError {
  match e.as_int() {
    Some(k) => k
    None =>
      raise EvalError("\{what} must be an integer, got \{@expr.to_text(e)}")
  }
}

///|
fn matrix_arg(e : Expr, fname : String) -> Array[Array[Expr]] raise EvalError {
  match @solve.as_matrix(e) {
    Some(m) => m
    None =>
      raise EvalError("\{fname} expects a matrix (a list of equal-length rows)")
  }
}

///|
fn square_arg(e : Expr, fname : String) -> Array[Array[Expr]] raise EvalError {
  let m = matrix_arg(e, fname)
  if m.length() != m[0].length() {
    raise EvalError("\{fname} expects a square matrix")
  }
  m
}

///|
fn arity(
  fname : String,
  args : Array[Expr],
  lo : Int32,
  hi : Int32,
) -> Unit raise EvalError {
  let n = args.length()
  if n < lo || n > hi {
    let want = if lo == hi {
      "\{lo}"
    } else if hi > 100 {
      "at least \{lo}"
    } else {
      "\{lo} to \{hi}"
    }
    raise EvalError("\{fname} expects \{want} argument(s), got \{n}")
  }
}

///|
/// Picks the variable: explicit argument, or the only free symbol.
fn main_var(
  e : Expr,
  args : Array[Expr],
  idx : Int32,
  fname : String,
) -> String raise EvalError {
  if args.length() > idx {
    return sym_name(args[idx], "the variable of \{fname}")
  }
  let fs = @expr.free_symbols(e)
  if fs.length() == 1 {
    fs[0]
  } else if fs.length() == 0 {
    "x"
  } else {
    raise EvalError(
      "\{fname}: several symbols (\{fs.join(", ")}); say which variable to use",
    )
  }
}

///|
/// Maps `f` over lists (so that functions thread over vectors/matrices).
fn thread(e : Expr, f : (Expr) -> Expr raise?) -> Expr raise? {
  match e {
    List(xs) => List(xs.map(x => thread(x, f)))
    Rel(op, a, b) => Rel(op, f(a), f(b))
    _ => f(e)
  }
}

///|
fn integer_of(e : Expr) -> @num.Integer? {
  match e {
    Num(r) if r.is_integer() => Some(r.num())
    _ => None
  }
}

///|
fn as_equation_zero(e : Expr) -> Expr {
  match e {
    Rel("=", a, b) => @expr.sub(a, b)
    _ => e
  }
}

///|
fn bool_of(e : Expr) -> Bool? {
  match e {
    Bool(b) => Some(b)
    // Lists are equal when they have the same length and equal elements.
    Rel("=", List(xs), List(ys)) => {
      if xs.length() != ys.length() {
        return Some(false)
      }
      let mut all = true
      for i, x in xs {
        match bool_of(Rel("=", x, ys[i])) {
          Some(false) => return Some(false)
          Some(true) => ()
          None => all = false
        }
      }
      if all { Some(true) } else { None }
    }
    Rel("=", List(_), _) | Rel("=", _, List(_)) => Some(false)
    Rel(op, a, b) =>
      match compare(op, a, b) {
        Bool(v) => Some(v)
        _ =>
          if op == "=" {
            let d = @calc.simplify(@expr.sub(a, b))
            if d.is_zero() {
              Some(true)
            } else if d.is_number() {
              Some(false)
            } else {
              None
            }
          } else {
            None
          }
      }
    _ =>
      match @expr.to_double(@expr.evalf(e)) {
        Some(v) => Some(v != 0.0)
        None => None
      }
  }
}

///|
/// Whether a value can be called: a lambda, or the name of a function.
fn Session::is_callable(self : Session, v : Expr) -> Bool {
  match v {
    Fn("Lambda", _) => true
    Sym(n) => self.funcs.contains(n) || is_call_name(n)
    _ => false
  }
}

///|
/// The arguments of a function that takes a function first, given with
/// the data first, as `xs |> map(f)` and `xs.map(f)` give them: put back in
/// order. map(xs, f) is map(f, xs), nest(x, f, n) is nest(f, x, n) and
/// while(x, test, f) is while(test, f, x).
fn Session::data_first(
  self : Session,
  name : String,
  a : Array[Expr],
) -> Array[Expr] {
  match name {
    "map"
    | "select"
    | "filter"
    | "fold"
    | "reduce"
    | "foldlist"
    | "scan"
    | "any"
    | "all"
    | "takewhile" =>
      if a.length() >= 2 &&
        (a[0] is List(_) || is_iterator(a[0])) &&
        self.is_callable(a[1]) {
        [a[1], a[0], ..a[2:]]
      } else {
        a
      }
    "nest" | "nestlist" =>
      if a.length() == 3 && !self.is_callable(a[0]) && self.is_callable(a[1]) {
        [a[1], a[0], a[2]]
      } else {
        a
      }
    "while" | "nestwhile" =>
      if a.length() >= 3 &&
        !self.is_callable(a[0]) &&
        self.is_callable(a[1]) &&
        self.is_callable(a[2]) {
        [a[1], a[2], a[0], ..a[3:]]
      } else {
        a
      }
    _ => a
  }
}

///|
/// Applies a callable value (lambda, or the name of a user/builtin function).
pub fn Session::apply(
  self : Session,
  f : Expr,
  args : Array[Expr],
) -> Expr raise EvalError {
  match f {
    Fn("Lambda", _) => self.invoke("lambda", Some(f), args)
    Sym(name) =>
      if self.funcs.contains(name) {
        self.invoke(name, None, args)
      } else {
        self.builtin_call(name, args)
      }
    _ => raise EvalError("\{@expr.to_text(f)} is not a function")
  }
}

///|
fn integer_range(a : Expr, b : Expr) -> (Int32, Int32)? {
  match (a.as_int(), b.as_int()) {
    (Some(x), Some(y)) if y - x < 100000 => Some((x, y))
    _ => None
  }
}

///|
/// Builtins that must see their arguments unevaluated.
fn Session::lazy_builtin(
  self : Session,
  name : String,
  args : Array[Ast],
  env : Map[String, Expr],
) -> Expr? raise EvalError {
  if self.funcs.contains(name) {
    return None
  }
  match name {
    "hold" => {
      if args.length() != 1 {
        raise EvalError("hold expects one expression, as in hold(integrate(x^2, x))")
      }
      let before = self.hold
      self.hold = true
      let v = match args[0] {
        // The call itself stays inert, whatever it is.
        ACall(n, xs) if !self.funcs.contains(n) && n != "if" =>
          Expr::Fn(
            n,
            self.eval_args(xs, env) catch {
              e => {
                self.hold = before
                raise e
              }
            },
          )
        a =>
          self.eval(a, env) catch {
            e => {
              self.hold = before
              raise e
            }
          }
      }
      self.hold = before
      return Some(v)
    }
    "help" => {
      if args.length() == 0 {
        let groups : Array[String] = []
        for d in docs {
          if !groups.contains(d.group) {
            groups.push(d.group)
          }
        }
        let sb = StringBuilder::new()
        sb.write_string("help(name) describes a function. Functions by topic:")
        for g in groups {
          let names = docs.filter(d => d.group == g).map(d => d.name)
          sb.write_string("\n\n" + g + ": " + names.join(", "))
        }
        return Some(Str(sb.to_string()))
      }
      if args.length() != 1 {
        raise EvalError("help expects one name, as in help(series)")
      }
      let n = match args[0] {
        AIdent(n) => n
        AStr(n) => n
        ACall(n, _) => n
        _ => raise EvalError("help expects a function name, as in help(series)")
      }
      match self.funcs.get(n) {
        Some((ps, _)) =>
          return Some(Str("\{n}(\{ps.join(", ")}) is a function you defined."))
        None => ()
      }
      match find_doc(n) {
        Some(d) => Some(Str(help_text(d)))
        None =>
          raise EvalError("no function named '\{n}'; help() lists them all")
      }
    }
    "clear" | "unset" => {
      let names : Array[Expr] = []
      for a in args {
        guard a is AIdent(n) else {
          raise EvalError("clear expects variable or function names")
        }
        self.vars.remove(n)
        self.funcs.remove(n)
        self.defs_version += 1
        names.push(Sym(n))
      }
      Some(Fn("Cleared", names))
    }
    "seq" | "table" => {
      if args.length() != 4 && args.length() != 5 {
        raise EvalError("seq expects (expr, k, from, to[, step])")
      }
      guard args[1] is AIdent(k) else {
        raise EvalError("seq: the second argument must be a variable name")
      }
      let a = self.eval(args[2], env)
      let b = self.eval(args[3], env)
      let step = if args.length() == 5 {
        self.eval(args[4], env)
      } else {
        @expr.one
      }
      let out : Array[Expr] = []
      let mut v = a
      let inner = env.copy()
      for count = 0; ; count = count + 1 {
        let (d, sd) = match (b, v, step) {
          // Exact bounds: the remaining distance without symbolic arithmetic.
          (Num(bb), Num(vv), Num(ss)) =>
            (Some((bb - vv).to_double()), Some(ss.to_double()))
          _ =>
            (
              @expr.to_double(@expr.evalf(@expr.sub(b, v))),
              @expr.to_double(@expr.evalf(step)),
            )
        }
        match (d, sd) {
          (Some(dd), Some(s)) => {
            if s == 0.0 {
              raise EvalError("seq: step must not be zero")
            }
            if (s > 0.0 && dd < -1.0e-12) || (s < 0.0 && dd > 1.0e-12) {
              break
            }
          }
          _ => raise EvalError("seq: bounds must be numbers")
        }
        if count >= 100000 {
          raise EvalError("seq: too many elements")
        }
        inner[k] = v
        out.push(self.eval(args[0], inner))
        v = match (v, step) {
          (Num(x), Num(s)) => Num(x + s)
          _ => @expr.add([v, step])
        }
      }
      Some(List(out))
    }
    "sum" | "product" => {
      if args.length() != 4 {
        return None
      }
      guard args[1] is AIdent(k) else { return None }
      let a = self.eval(args[2], env)
      let b = self.eval(args[3], env)
      match integer_range(a, b) {
        Some((lo, hi)) if hi - lo <= 2000 => {
          let inner = env.copy()
          let terms : Array[Expr] = []
          for i = lo; i <= hi; i = i + 1 {
            inner[k] = Expr::int(i)
            terms.push(self.eval(args[0], inner))
          }
          Some(if name == "sum" { @expr.add(terms) } else { @expr.mul(terms) })
        }
        _ => {
          let inner = env.copy()
          inner[k] = Sym(k)
          let body = self.eval(args[0], inner)
          if name == "sum" {
            Some(@calc.summation(body, k, a, b))
          } else {
            Some(Fn("product", [body, Sym(k), a, b]))
          }
        }
      }
    }
    _ => None
  }
}

///|
/// A definite integral, split at the poles of the integrand inside the
/// interval: the antiderivative is not continuous across them.
fn definite_integral(
  f : Expr,
  x : String,
  lo : Expr,
  hi : Expr,
) -> Expr raise EvalError {
  let real = (e : Expr) => match @expr.to_double(@expr.evalf(e)) {
    Some(v) if !v.is_nan() && !v.is_inf() => Some(v)
    _ => None
  }
  guard real(lo) is Some(l) && real(hi) is Some(h) && l < h else {
    return @calc.integrate_definite(f, x, lo, hi)
  }
  let (_, d) = @poly.together(f).numer_denom()
  let inside : Array[(Double, Expr)] = []
  if @expr.has_symbol(d, x) {
    let points = match @solve.solve(d, x) {
      Some(rs) => rs
      None =>
        match @poly.coeffs_in(@poly.expand(d), Sym(x)) {
          Some(cs) => @solve.numeric_roots(cs).unwrap_or([])
          None => []
        }
    }
    for p in points {
      match real(p) {
        Some(v) if v > l && v < h && !inside.iter().any(q => q.0 == v) =>
          inside.push((v, p))
        _ => ()
      }
    }
  }
  if inside.length() == 0 {
    return @calc.integrate_definite(f, x, lo, hi)
  }
  inside.sort_by((p, q) => p.0.compare(q.0))
  let cuts = [lo, ..inside.map(p => p.1), hi]
  let parts : Array[Expr] = []
  for i in 0..<(cuts.length() - 1) {
    let part = @calc.integrate_definite(f, x, cuts[i], cuts[i + 1])
    if @expr.has_fn(part, "Integral") {
      return Fn("Integral", [f, Sym(x), lo, hi])
    }
    parts.push(part)
  }
  let total = @expr.add(parts)
  if total.is_nan() {
    raise EvalError(
      "integrate: the integral does not converge: the integrand has a pole at \{x} = \{@expr.to_text(inside[0].1)} inside the interval",
    )
  }
  total
}

///|
fn solutions_list(xs : Array[Expr]) -> Expr {
  List(xs)
}

///|
/// `mod(x, m)` of two values that are not lists.
fn mod_of(x : Expr, m : Expr) -> Expr {
  match (integer_of(x), integer_of(m)) {
    (Some(i), Some(n)) if !n.is_zero() => Expr::integer(i.fmod(n))
    _ if x is Num(p) && m is Num(q) && !q.is_zero() =>
      // Exact for fractions: x - m floor(x/m).
      Num(p - q * @num.Rational::from_integer((p / q).floor()))
    _ =>
      match (@expr.to_double(@expr.evalf(x)), @expr.to_double(@expr.evalf(m))) {
        (Some(p), Some(q)) if q != 0.0 => Float(p - q * (p / q).floor())
        _ => Fn("mod", [x, m])
      }
  }
}

///|
/// The common builtins applied to plain numbers, ahead of the long dispatch
/// of `Session::builtin`: loops such as `nest(x -> mod(a x + c, m), …)` call
/// them millions of times. Each case gives what the general one would.
fn fast_builtin(name : String, a : Array[Expr]) -> Expr? {
  match a {
    [(Num(_) | Float(_)) as v] =>
      match name {
        "sqrt"
        | "exp"
        | "sin"
        | "cos"
        | "tan"
        | "cot"
        | "sec"
        | "csc"
        | "asin"
        | "acos"
        | "atan"
        | "sinh"
        | "cosh"
        | "tanh"
        | "asinh"
        | "acosh"
        | "atanh"
        | "log"
        | "floor"
        | "ceil"
        | "round"
        | "trunc"
        | "sign"
        | "gamma"
        | "erf" => Some(@expr.func(name, [v]))
        "N" | "evalf" | "float" | "numeric" => Some(@expr.evalf(v))
        "abs" =>
          match v {
            Num(r) => Some(Num(r.abs()))
            _ => None
          }
        _ => None
      }
    [(Num(_) | Float(_)) as x, (Num(_) | Float(_)) as m] =>
      match name {
        "mod" => Some(mod_of(x, m))
        "max" =>
          match (@expr.to_double(@expr.evalf(x)), @expr.to_double(@expr.evalf(m))) {
            (Some(p), Some(q)) => Some(if q > p { m } else { x })
            _ => None
          }
        "min" =>
          match (@expr.to_double(@expr.evalf(x)), @expr.to_double(@expr.evalf(m))) {
            (Some(p), Some(q)) => Some(if q < p { m } else { x })
            _ => None
          }
        _ => None
      }
    _ => None
  }
}

///|
fn Session::builtin(
  self : Session,
  name : String,
  a : Array[Expr],
) -> Expr raise EvalError {
  // Elementary functions of one float: straight to the double function.
  if a.length() == 1 && a[0] is Float(x) {
    let r = match name {
      "sin" => @math.sin(x)
      "cos" => @math.cos(x)
      "tan" => @math.tan(x)
      "exp" => @math.exp(x)
      "atan" => @math.atan(x)
      "sinh" => @math.sinh(x)
      "cosh" => @math.cosh(x)
      "tanh" => @math.tanh(x)
      "abs" => x.abs()
      "sqrt" if x >= 0.0 => x.sqrt()
      "log" | "ln" if x > 0.0 => @math.ln(x)
      _ => @double.not_a_number
    }
    if !r.is_nan() && !r.is_inf() {
      return Float(r)
    }
  }
  match fast_builtin(name, a) {
    Some(v) => return v
    None => ()
  }
  let a = self.data_first(name, a)
  if a.iter().any(is_iterator) {
    return self.iter_builtin(name, a)
  }
  match self.la_builtin(name, a) {
    Some(v) => return v
    None => ()
  }
  match self.random_builtin(name, a) {
    Some(v) => return v
    None => ()
  }
  match self.list_builtin(name, a) {
    Some(v) => return v
    None => ()
  }
  match self.comb_builtin(name, a) {
    Some(v) => return v
    None => ()
  }
  match numutil_builtin(name, a) {
    Some(v) => return v
    None => ()
  }
  match self.stats_builtin(name, a) {
    Some(v) => return v
    None => ()
  }
  match special_builtin(name, a) {
    Some(v) => return v
    None => ()
  }
  match name {
    // --- algebra -------------------------------------------------------
    "expand" => {
      arity(name, a, 1, 1)
      thread(a[0], @poly.expand)
    }
    "factor" => {
      arity(name, a, 1, 1)
      thread(a[0], @poly.factor)
    }
    "simplify" => {
      arity(name, a, 1, 1)
      thread(a[0], @calc.simplify)
    }
    "release" => {
      arity(name, a, 1, 1)
      self.release(a[0])
    }
    "cancel" => {
      arity(name, a, 1, 1)
      thread(a[0], @poly.cancel)
    }
    "together" => {
      arity(name, a, 1, 1)
      thread(a[0], @poly.together)
    }
    "apart" => {
      arity(name, a, 1, 2)
      let x = main_var(a[0], a, 1, name)
      thread(a[0], e => @poly.apart(e, Sym(x)))
    }
    "sqf" => {
      arity(name, a, 1, 1)
      thread(a[0], @poly.sqf)
    }
    "trigsimp" => {
      arity(name, a, 1, 1)
      thread(a[0], @calc.trigsimp)
    }
    "expand_trig" | "trigexpand" => {
      arity(name, a, 1, 1)
      thread(a[0], @calc.expand_trig)
    }
    "expand_log" | "logexpand" => {
      arity(name, a, 1, 1)
      thread(a[0], e => @calc.expand_log(e))
    }
    "logcombine" => {
      arity(name, a, 1, 1)
      thread(a[0], e => @calc.logcombine(e))
    }
    "powsimp" => {
      arity(name, a, 1, 1)
      thread(a[0], @calc.powsimp)
    }
    "trig_to_exp" | "exponentialize" => {
      arity(name, a, 1, 1)
      thread(a[0], @calc.trig_to_exp)
    }
    "exp_to_trig" => {
      arity(name, a, 1, 1)
      thread(a[0], @calc.exp_to_trig)
    }
    "numer" | "denom" => {
      arity(name, a, 1, 1)
      thread(a[0], e => {
        let (n, d) = @poly.together(e).numer_denom()
        if name == "numer" {
          n
        } else {
          d
        }
      })
    }
    "gcd" | "lcm" => {
      arity(name, a, 1, 1000)
      let items = match a {
        [List(xs)] => xs
        _ => a
      }
      if items.length() == 0 {
        raise EvalError("\{name} needs at least one argument")
      }
      let mut acc = items[0]
      for v in items[1:] {
        acc = match (integer_of(acc), integer_of(v)) {
          (Some(x), Some(y)) =>
            Expr::integer(if name == "gcd" { x.gcd(y) } else { x.lcm(y) })
          _ =>
            if name == "gcd" {
              @poly.gcd_expr(acc, v)
            } else {
              @poly.lcm_expr(acc, v)
            }
        }
      }
      acc
    }
    "degree" => {
      arity(name, a, 1, 2)
      let x = main_var(a[0], a, 1, name)
      match @poly.degree(a[0], Sym(x)) {
        Some(d) => Expr::int(d)
        None => raise EvalError("degree: not a polynomial in \{x}")
      }
    }
    "coeffs" => {
      arity(name, a, 1, 2)
      let x = main_var(a[0], a, 1, name)
      match @poly.coeffs_in(@poly.expand(a[0]), Sym(x)) {
        Some(cs) => List(cs)
        None => raise EvalError("coeffs: not a polynomial in \{x}")
      }
    }
    "coeff" => {
      arity(name, a, 3, 3)
      let x = sym_name(a[1], "the variable of coeff")
      let k = int_arg(a[2], "the power in coeff")
      match @poly.coeffs_in(@poly.expand(a[0]), Sym(x)) {
        Some(cs) => if k >= 0 && k < cs.length() { cs[k] } else { @expr.zero }
        None => raise EvalError("coeff: not a polynomial in \{x}")
      }
    }
    "quo" | "rem" | "divide" => {
      arity(name, a, 2, 3)
      match (integer_of(a[0]), integer_of(a[1])) {
        (Some(x), Some(y)) if !y.is_zero() => {
          let (q, r) = x.divmod(y)
          return match name {
            "quo" => Expr::integer(q)
            "rem" => Expr::integer(r)
            _ => List([Expr::integer(q), Expr::integer(r)])
          }
        }
        _ => ()
      }
      let x = main_var(@expr.add([a[0], a[1]]), a, 2, name)
      match @poly.poly_divide(a[0], a[1], Sym(x)) {
        Some((q, r)) =>
          match name {
            "quo" => q
            "rem" => r
            _ => List([q, r])
          }
        None =>
          raise EvalError("\{name}: arguments must be polynomials in \{x}")
      }
    }
    "resultant" => {
      arity(name, a, 2, 3)
      let x = main_var(@expr.add([a[0], a[1]]), a, 2, name)
      match @poly.resultant_expr(a[0], a[1], Sym(x)) {
        Some(r) => r
        None => raise EvalError("resultant: arguments must be polynomials")
      }
    }
    "discriminant" | "disc" => {
      arity(name, a, 1, 2)
      let x = main_var(a[0], a, 1, name)
      let p = @poly.expand(a[0])
      guard @poly.coeffs_in(p, Sym(x)) is Some(cs) && cs.length() >= 2 else {
        raise EvalError("discriminant: needs a polynomial of degree >= 1")
      }
      let n = cs.length() - 1
      guard @poly.resultant_expr(p, @calc.diff(p, x), Sym(x)) is Some(r) else {
        raise EvalError("discriminant: not a polynomial")
      }
      let sign = if n * (n - 1) / 2 % 2 == 1 { -1 } else { 1 }
      @poly.expand(@expr.div(@expr.mul([Expr::int(sign), r]), cs[n]))
    }
    // --- calculus ------------------------------------------------------
    "diff" | "D" | "derivative" => {
      arity(name, a, 1, 100)
      if a.length() == 1 {
        let x = main_var(a[0], a, 1, name)
        return thread(a[0], e => @calc.diff(e, x))
      }
      let mut e = a[0]
      let mut i = 1
      while i < a.length() {
        let x = sym_name(a[i], "the variable of diff")
        let n = if i + 1 < a.length() && a[i + 1].as_int() is Some(k) {
          i += 1
          k
        } else {
          1
        }
        if n < 0 {
          raise EvalError("diff: order must be non-negative")
        }
        e = thread(e, v => @calc.diff_n(v, x, n))
        i += 1
      }
      e
    }
    "integrate" | "int" | "integral" => {
      arity(name, a, 1, 4)
      let x = main_var(a[0], a, 1, name)
      match a.length() {
        1 | 2 => thread(a[0], e => @calc.integrate(e, x))
        4 => thread(a[0], e => definite_integral(e, x, a[2], a[3]))
        _ => raise EvalError("integrate expects (f, x) or (f, x, a, b)")
      }
    }
    "nintegrate" | "NIntegrate" | "quad" => {
      arity(name, a, 4, 4)
      let x = sym_name(a[1], "the variable of nintegrate")
      let others = @expr.free_symbols(a[0]).filter(s => s != x)
      if others.length() > 0 {
        raise EvalError(
          "nintegrate: the integrand depends on \{others.join(", ")} besides \{x}; give them values first",
        )
      }
      let v = @calc.nintegrate(a[0], x, a[2], a[3])
      if v.is_nan() {
        raise EvalError(
          "nintegrate: could not evaluate the integrand numerically",
        )
      }
      Float(v)
    }
    "limit" | "lim" => {
      arity(name, a, 1, 4)
      let x = main_var(a[0], a, 1, name)
      let point = if a.length() >= 3 { a[2] } else { @expr.zero }
      let dir = if a.length() == 4 {
        match a[3] {
          Str("+") | Str("right") => "+"
          Str("-") | Str("left") => "-"
          _ => raise EvalError("limit: direction must be \"+\" or \"-\"")
        }
      } else {
        "+-"
      }
      thread(a[0], e => @calc.limit(e, x, point, dir~))
    }
    "series" | "taylor" => {
      arity(name, a, 1, 4)
      let x = main_var(a[0], a, 1, name)
      let point = if a.length() >= 3 { a[2] } else { @expr.zero }
      let n = if a.length() == 4 {
        int_arg(a[3], "the order of series")
      } else {
        6
      }
      if n < 1 || n > 60 {
        raise EvalError("series: order must be between 1 and 60")
      }
      @calc.series(a[0], x, point, n)
    }
    "sum" | "product" if a is [List(xs)] =>
      // sum(xs), product(xs): of the elements of a list.
      if name == "sum" {
        @expr.add(xs)
      } else {
        @expr.mul(xs)
      }
    "sum" => {
      arity(name, a, 4, 4)
      let k = sym_name(a[1], "the index of sum")
      @calc.summation(a[0], k, a[2], a[3])
    }
    "product" => Fn("product", a)
    // --- solving -------------------------------------------------------
    "solve" => {
      arity(name, a, 1, 2)
      match a[0] {
        List(eqs) => {
          let vars = if a.length() == 2 {
            match a[1] {
              List(vs) => vs.map(v => sym_name(v, "each unknown"))
              v => [sym_name(v, "the unknown")]
            }
          } else {
            let fs : Array[String] = []
            for e in eqs {
              for s in @expr.free_symbols(e) {
                if !fs.contains(s) {
                  fs.push(s)
                }
              }
            }
            fs.sort()
            fs
          }
          match @solve.solve_system(eqs, vars) {
            Some(sols) => List(sols.map(s => List(s)))
            None => raise EvalError("solve: could not solve this system")
          }
        }
        eq => {
          let x = main_var(as_equation_zero(eq), a, 1, name)
          match @solve.solve(eq, x) {
            Some(vs) => solutions_list(vs.map(tidy_complex))
            None => raise EvalError("solve: could not solve for \{x}")
          }
        }
      }
    }
    "nsolve" | "findroot" => {
      arity(name, a, 1, 4)
      let f = as_equation_zero(a[0])
      let x = main_var(f, a, 1, name)
      let number = (e : Expr, what : String) => {
        match @expr.to_double(@expr.evalf(e)) {
          Some(v) if !v.is_nan() && !v.is_inf() => v
          _ => raise EvalError("\{name}: \{what} must be a number")
        }
      }
      let maxiter = if a.length() == 4 {
        match a[3].as_int() {
          Some(n) if n > 0 => n
          _ =>
            raise EvalError(
              "\{name}: the number of iterations must be a positive integer",
            )
        }
      } else {
        100
      }
      let res = if a.length() >= 3 && a[2] is List(ends) {
        guard ends is [p, q] else {
          raise EvalError("\{name}: a bracket is a list [a, b] of two numbers")
        }
        @solve.nsolve_bracket(
          f,
          x,
          number(p, "the bracket"),
          number(q, "the bracket"),
          maxiter~,
        )
      } else {
        let x0 = if a.length() >= 3 {
          number(a[2], "the starting point")
        } else {
          1.0
        }
        @solve.nsolve(f, x, x0, maxiter~)
      }
      match res {
        Ok(v) => Float(v)
        Err(msg) => raise EvalError("\{name}: \{msg}")
      }
    }
    "roots" | "nroots" => {
      arity(name, a, 1, 2)
      let f = as_equation_zero(a[0])
      let x = main_var(f, a, 1, name)
      match @poly.coeffs_in(@poly.expand(f), Sym(x)) {
        Some(cs) =>
          match @solve.numeric_roots(cs) {
            Some(rs) => List(rs)
            None => raise EvalError("roots: coefficients must be numeric")
          }
        None => raise EvalError("roots: not a polynomial in \{x}")
      }
    }
    "subs" | "substitute" => {
      arity(name, a, 2, 3)
      let pairs : Array[(Expr, Expr)] = []
      if a.length() == 3 {
        pairs.push((a[1], a[2]))
      } else {
        let eqs = match a[1] {
          List(xs) => xs
          e => [e]
        }
        for eq in eqs {
          match eq {
            Rel("=", l, r) => pairs.push((l, r))
            List(inner) =>
              for q in inner {
                match q {
                  Rel("=", l, r) => pairs.push((l, r))
                  _ => raise EvalError("subs: expected equations like x = 2")
                }
              }
            _ => raise EvalError("subs: expected equations like x = 2")
          }
        }
      }
      let m : Map[String, Expr] = Map([])
      let others : Array[(Expr, Expr)] = []
      for p in pairs {
        match p.0 {
          Sym(s) => m[s] = p.1
          _ => others.push(p)
        }
      }
      let mut e = a[0]
      for p in others {
        e = @expr.subs(e, p.0, p.1)
      }
      if m.length() > 0 {
        e = @expr.subs_map(e, m)
      }
      e
    }
    // --- numerics ------------------------------------------------------
    "N" | "evalf" | "float" | "numeric" => {
      arity(name, a, 1, 2)
      if a.length() == 2 {
        let d = match a[1].as_int() {
          Some(d) if d >= 1 && d <= 100000 => d
          _ =>
            raise EvalError(
              "\{name}: the number of digits must be an integer from 1 to 100000",
            )
        }
        return thread(a[0], v => high_precision_value(v, d))
      }
      thread(a[0], v => @expr.evalf(v))
    }
    "factorint" => {
      arity(name, a, 1, 1)
      match integer_of(a[0]) {
        Some(n) if !n.is_zero() => {
          let (fs, _) = n.abs().factor()
          List(fs.map(pk => List([Expr::integer(pk.0), Expr::int(pk.1)])))
        }
        _ => raise EvalError("factorint expects a non-zero integer")
      }
    }
    "isprime" | "is_prime" => {
      arity(name, a, 1, 1)
      match integer_of(a[0]) {
        Some(n) => Bool(n.is_prime())
        None => raise EvalError("isprime expects an integer")
      }
    }
    "nextprime" => {
      arity(name, a, 1, 1)
      match integer_of(a[0]) {
        Some(n) => Expr::integer(n.next_prime())
        None => raise EvalError("nextprime expects an integer")
      }
    }
    "mod" => {
      arity(name, a, 2, 2)
      match (a[0], a[1]) {
        (List(xs), List(ms)) if xs.length() == ms.length() =>
          return List(xs.mapi((i, x) => self.builtin("mod", [x, ms[i]])))
        (List(xs), m) => return List(xs.map(x => self.builtin("mod", [x, m])))
        (x, List(ms)) => return List(ms.map(m => self.builtin("mod", [x, m])))
        _ => ()
      }
      mod_of(a[0], a[1])
    }
    "powmod" => {
      arity(name, a, 3, 3)
      match (integer_of(a[0]), integer_of(a[1]), integer_of(a[2])) {
        (Some(b), Some(e), Some(m)) if !m.is_zero() =>
          if e.is_neg() {
            match b.modinv(m) {
              Some(inv) => Expr::integer(inv.powmod(e.neg(), m))
              None =>
                raise EvalError(
                  "powmod: \{b} has no inverse modulo \{m}, so negative powers are undefined",
                )
            }
          } else {
            Expr::integer(b.powmod(e, m))
          }
        _ => raise EvalError("powmod expects integers (base, exponent, modulus)")
      }
    }
    // --- logic -------------------------------------------------------
    "and" | "or" => {
      arity(name, a, 1, 1000)
      // Decided by any false (and) or true (or) argument; otherwise by all.
      let deciding = name == "or"
      let undecided : Array[Expr] = []
      for v in a {
        match bool_of(v) {
          Some(b) if b == deciding => return Bool(deciding)
          Some(_) => ()
          None => undecided.push(v)
        }
      }
      match undecided {
        [] => Bool(!deciding)
        [v] => v
        vs => Fn(name, vs)
      }
    }
    "not" => {
      arity(name, a, 1, 1)
      match bool_of(a[0]) {
        Some(b) => Bool(!b)
        None => Fn("not", a)
      }
    }
    // --- lists & equations --------------------------------------------
    "lhs" | "rhs" => {
      arity(name, a, 1, 1)
      thread(a[0], v => v) |> ignore
      match a[0] {
        Rel(_, l, r) => if name == "lhs" { l } else { r }
        _ => raise EvalError("\{name} expects an equation or inequality")
      }
    }
    "length" | "len" | "size" => {
      arity(name, a, 1, 1)
      match a[0] {
        List(xs) => Expr::int(xs.length())
        Str(s) => Expr::int(s.length())
        _ => raise EvalError("length expects a list")
      }
    }
    "map" => {
      arity(name, a, 2, 2)
      match a[1] {
        List(xs) => {
          let out : Array[Expr] = []
          for x in xs {
            out.push(self.apply(a[0], [x]))
          }
          List(out)
        }
        _ => raise EvalError("map expects (function, list)")
      }
    }
    "fold" | "reduce" | "foldlist" | "scan" => {
      arity(name, a, 2, 3)
      guard a[1] is List(xs) else {
        raise EvalError("\{name} expects (function, list, initial value?)")
      }
      let (start, from) = if a.length() == 3 {
        (a[2], 0)
      } else if xs.length() > 0 {
        (xs[0], 1)
      } else {
        raise EvalError("\{name}: an empty list needs an initial value")
      }
      let all = name == "foldlist" || name == "scan"
      let out = [start]
      let mut acc = start
      for i in from..<xs.length() {
        acc = self.apply(a[0], [acc, xs[i]])
        if all {
          out.push(acc)
        }
      }
      if all {
        List(out)
      } else {
        acc
      }
    }
    "nest" | "nestlist" => {
      arity(name, a, 3, 3)
      let n = match a[2].as_int() {
        Some(n) if n >= 0 => n
        _ =>
          raise EvalError("\{name}: the count must be a non-negative integer")
      }
      let out = [a[1]]
      let mut x = a[1]
      for _ in 0..<n {
        x = self.apply(a[0], [x])
        if name == "nestlist" {
          out.push(x)
        }
      }
      if name == "nestlist" {
        List(out)
      } else {
        x
      }
    }
    "while" | "nestwhile" => {
      arity(name, a, 3, 4)
      // At most `limit` steps, so that a loop that never ends says so; oo
      // removes the limit (the Stop button still interrupts).
      let limit = if a.length() == 4 {
        match a[3] {
          Const("oo") => -1
          v =>
            match v.as_int() {
              Some(k) if k >= 0 => k
              _ =>
                raise EvalError(
                  "while: the step limit must be a non-negative integer or oo",
                )
            }
        }
      } else {
        self.max_steps
      }
      let mut x = a[2]
      let mut steps = 0
      for ;; {
        match bool_of(self.apply(a[0], [x])) {
          Some(true) => ()
          Some(false) => break x
          None =>
            raise EvalError(
              "while: the condition is neither true nor false for \{@expr.to_text(x)}",
            )
        }
        if steps == limit {
          raise EvalError(
            "while: still running after \{limit} steps; give a larger limit as a fourth argument, or call maxsteps(oo) for none",
          )
        }
        x = self.apply(a[1], [x])
        steps += 1
      }
    }
    "maxsteps" => {
      arity(name, a, 0, 1)
      if a.length() == 1 {
        self.max_steps = match a[0] {
          Const("oo") => -1
          v =>
            match v.as_int() {
              Some(k) if k > 0 => k
              _ => raise EvalError("maxsteps expects a positive integer or oo")
            }
        }
      }
      if self.max_steps < 0 {
        @expr.infinity
      } else {
        Expr::int(self.max_steps)
      }
    }
    "select" | "filter" => {
      arity(name, a, 2, 2)
      match a[1] {
        List(xs) => {
          let out : Array[Expr] = []
          for x in xs {
            if bool_of(self.apply(a[0], [x])) is Some(true) {
              out.push(x)
            }
          }
          List(out)
        }
        _ => raise EvalError("select expects (predicate, list)")
      }
    }
    "range" if a.length() >= 2 && a[1] is Const("oo") => {
      // a..oo: an iterator, counted as it is gone through.
      arity(name, a, 2, 3)
      let step = if a.length() == 3 { a[2] } else { Expr::int(1) }
      if !(a[0] is (Num(_) | Float(_))) || !(step is (Num(_) | Float(_))) || bool_of(binop(">", step, Expr::int(0))) != Some(true) {
        raise EvalError("range: an infinite range needs a number to start from and a positive step")
      }
      Fn("iterator", [Str("range"), a[0], step])
    }
    "range" => {
      arity(name, a, 1, 3)
      let (lo, hi, st) = match a.length() {
        1 => (1, int_arg(a[0], "range bound"), 1)
        2 => (int_arg(a[0], "range bound"), int_arg(a[1], "range bound"), 1)
        _ =>
          (
            int_arg(a[0], "range bound"),
            int_arg(a[1], "range bound"),
            int_arg(a[2], "range step"),
          )
      }
      if st == 0 {
        raise EvalError("range: step must not be zero")
      }
      if (hi - lo) / st > 100000 {
        raise EvalError("range: too many elements")
      }
      let out : Array[Expr] = []
      let mut i = lo
      while (st > 0 && i <= hi) || (st < 0 && i >= hi) {
        out.push(Expr::int(i))
        i += st
      }
      List(out)
    }
    "total" => {
      arity(name, a, 1, 1)
      // A list of vectors (or matrices) is summed element by element.
      fn sum(xs : Array[Expr]) -> Expr {
        match xs {
          [List(first), ..] if xs.iter().all(x => x is List(ys) && ys.length() == first.length()) =>
            List(
              Array::makei(first.length(), i => {
                sum(xs.map(x => if x is List(ys) { ys[i] } else { x }))
              }),
            )
          _ => @expr.add(xs)
        }
      }
      match a[0] {
        List(xs) => sum(xs)
        _ => raise EvalError("total expects a list")
      }
    }
    "first" | "last" | "rest" | "reverse" | "sort" | "flatten" => {
      arity(name, a, 1, 1)
      guard a[0] is List(xs) else { raise EvalError("\{name} expects a list") }
      match name {
        "first" | "last" if xs.length() == 0 =>
          raise EvalError("\{name}: the list is empty")
        "first" => xs[0]
        "last" => xs[xs.length() - 1]
        "rest" => List(if xs.length() == 0 { [] } else { xs[1:].to_owned() })
        "reverse" => List(xs.rev())
        "sort" => {
          let ys = xs.copy()
          ys.sort_by(value_order)
          List(ys)
        }
        _ => {
          let out : Array[Expr] = []
          fn go(e : Expr) {
            match e {
              List(ys) =>
                for y in ys {
                  go(y)
                }
              _ => out.push(e)
            }
          }
          go(a[0])
          List(out)
        }
      }
    }
    "join" | "concat" => {
      let out : Array[Expr] = []
      for v in a {
        match v {
          List(xs) => out.push_iter(xs.iter())
          _ => out.push(v)
        }
      }
      List(out)
    }
    "max" | "min" => {
      arity(name, a, 1, 1000)
      let items = match a {
        [List(xs)] => xs
        _ => a
      }
      let mut best : (Expr, Double)? = None
      for v in items {
        match @expr.to_double(@expr.evalf(v)) {
          Some(d) =>
            match best {
              None => best = Some((v, d))
              Some((_, bd)) =>
                if (name == "max" && d > bd) || (name == "min" && d < bd) {
                  best = Some((v, d))
                }
            }
          None => return Fn(name, items)
        }
      }
      match best {
        Some((v, _)) => v
        None => raise EvalError("\{name} needs at least one value")
      }
    }
    // --- linear algebra -------------------------------------------------
    "det" | "determinant" => {
      arity(name, a, 1, 1)
      match @solve.det(square_arg(a[0], name)) {
        Some(d) => d
        None => raise EvalError("det expects a square matrix")
      }
    }
    "inv" | "inverse" => {
      arity(name, a, 1, 1)
      match @solve.inverse(square_arg(a[0], name)) {
        Some(m) => @solve.from_matrix(m)
        None => raise EvalError("inv: the matrix is singular")
      }
    }
    "transpose" => {
      arity(name, a, 1, 1)
      match a[0] {
        List(xs) if xs.iter().all(x => !(x is List(_))) =>
          List(xs.map(x => List([x])))
        v => @solve.from_matrix(@solve.transpose(matrix_arg(v, name)))
      }
    }
    "rref" => {
      arity(name, a, 1, 1)
      @solve.from_matrix(@solve.rref(matrix_arg(a[0], name)))
    }
    "rank" => {
      arity(name, a, 1, 1)
      Expr::int(@solve.rank(matrix_arg(a[0], name)))
    }
    "nullspace" | "kernel" => {
      arity(name, a, 1, 1)
      List(@solve.nullspace(matrix_arg(a[0], name)).map(v => List(v)))
    }
    "trace" | "tr" => {
      arity(name, a, 1, 1)
      @solve.trace(square_arg(a[0], name))
    }
    "charpoly" => {
      arity(name, a, 1, 2)
      let lam = if a.length() == 2 { a[1] } else { Sym("lambda") }
      match @solve.charpoly(square_arg(a[0], name), lam) {
        Some(p) => p
        None => raise EvalError("charpoly expects a square matrix")
      }
    }
    "eigenvals" | "eigenvalues" => {
      arity(name, a, 1, 1)
      match @solve.eigenvals(square_arg(a[0], name)) {
        Some(vs) => {
          let out : Array[Expr] = []
          for vk in vs {
            for _ in 0..<vk.1 {
              out.push(vk.0)
            }
          }
          List(out)
        }
        None => raise EvalError("eigenvals: could not find the eigenvalues")
      }
    }
    "eigenvects" | "eigenvectors" => {
      arity(name, a, 1, 1)
      match @solve.eigenvects(square_arg(a[0], name)) {
        Some(vs) =>
          List(
            vs.map(t => List([t.0, Expr::int(t.1), List(t.2.map(v => List(v)))])),
          )
        None => raise EvalError("eigenvects: could not find the eigenvalues")
      }
    }
    "identity" | "eye" => {
      arity(name, a, 1, 1)
      let n = int_arg(a[0], "the size")
      if n < 1 || n > 500 {
        raise EvalError("identity: size must be between 1 and 500")
      }
      @solve.from_matrix(@solve.identity(n))
    }
    "zeros" | "ones" => {
      arity(name, a, 1, 2)
      let r = int_arg(a[0], "the number of rows")
      let c = if a.length() == 2 {
        int_arg(a[1], "the number of columns")
      } else {
        r
      }
      if r < 1 || c < 1 || r * c > 250000 {
        raise EvalError("\{name}: bad size")
      }
      let v = if name == "zeros" { @expr.zero } else { @expr.one }
      @solve.from_matrix(Array::makei(r, _ => Array::make(c, v)))
    }
    "dot" => {
      arity(name, a, 2, 2)
      match (a[0], a[1]) {
        (List(u), List(v)) if u.length() == v.length() =>
          @expr.add(Array::makei(u.length(), i => @expr.mul([u[i], v[i]])))
        _ => raise EvalError("dot expects two vectors of the same length")
      }
    }
    "cross" => {
      arity(name, a, 2, 2)
      match (a[0], a[1]) {
        (List([u1, u2, u3]), List([v1, v2, v3])) =>
          List([
            @expr.sub(@expr.mul([u2, v3]), @expr.mul([u3, v2])),
            @expr.sub(@expr.mul([u3, v1]), @expr.mul([u1, v3])),
            @expr.sub(@expr.mul([u1, v2]), @expr.mul([u2, v1])),
          ])
        _ => raise EvalError("cross expects two 3-vectors")
      }
    }
    // --- output ---------------------------------------------------------
    "latex" | "tex" => {
      arity(name, a, 1, 1)
      Str(@expr.to_latex(a[0]))
    }
    "text" | "string" => {
      arity(name, a, 1, 1)
      Str(@expr.to_text(a[0]))
    }
    "plot" => {
      arity(name, a, 1, 4)
      let fs = match a[0] {
        List(xs) => xs
        f => [f]
      }
      let fs = fs.map(as_equation_zero)
      let x = if a.length() >= 2 {
        sym_name(a[1], "the variable of plot")
      } else {
        let all : Array[String] = []
        for f in fs {
          for s in @expr.free_symbols(f) {
            if !all.contains(s) {
              all.push(s)
            }
          }
        }
        if all.length() > 1 {
          raise EvalError(
            "plot: several symbols (\{all.join(", ")}); say which is the variable",
          )
        }
        if all.length() == 1 {
          all[0]
        } else {
          "x"
        }
      }
      let lo = if a.length() >= 3 { a[2] } else { Expr::int(-10) }
      let hi = if a.length() >= 4 { a[3] } else { Expr::int(10) }
      match
        (@expr.to_double(@expr.evalf(lo)), @expr.to_double(@expr.evalf(hi))) {
        (Some(l), Some(h)) if l < h => ()
        _ => raise EvalError("plot: the range must be two numbers, low < high")
      }
      Fn("Plot", [List(fs), Sym(x), lo, hi])
    }
    "factorial" => {
      arity(name, a, 1, 1)
      thread(a[0], v => @expr.func("factorial", [v]))
    }
    "log" if a.length() == 2 =>
      // log(x, base); exact when x is a power of the base.
      match (a[0].as_rational(), integer_of(a[1])) {
        (Some(x), Some(b)) if !x.is_zero() &&
          !x.is_neg() &&
          b.compare(@num.Integer::one()) > 0 => {
          let inv = x.num().is_one()
          let mut v = if inv { x.den() } else { x.num() }
          let mut k = 0
          while !v.is_one() && b.divides(v) {
            v = v.exact_div(b)
            k += 1
          }
          if v.is_one() && (inv || x.den().is_one()) {
            Expr::int(if inv { -k } else { k })
          } else {
            @expr.div(@expr.log(a[0]), @expr.log(a[1]))
          }
        }
        _ => @expr.div(@expr.log(a[0]), @expr.log(a[1]))
      }
    "ln" => {
      arity(name, a, 1, 1)
      thread(a[0], @expr.log)
    }
    "sqrt"
    | "exp"
    | "sin"
    | "cos"
    | "tan"
    | "cot"
    | "sec"
    | "csc"
    | "asin"
    | "acos"
    | "atan"
    | "sinh"
    | "cosh"
    | "tanh"
    | "asinh"
    | "acosh"
    | "atanh"
    | "log"
    | "floor"
    | "ceil"
    | "round"
    | "trunc"
    | "sign"
    | "gamma"
    | "erf" => {
      arity(name, a, 1, 1)
      thread(a[0], v => @expr.func(name, [v]))
    }
    "root" => {
      arity(name, a, 2, 2)
      if a[1].is_zero() {
        raise EvalError("root: the 0-th root is undefined")
      }
      @expr.pow(a[0], @expr.div(@expr.one, a[1]))
    }
    _ =>
      match nt_builtin(name, a) {
        Some(v) => v
        None =>
          match cx_builtin(name, a) {
            Some(v) => v
            None => @expr.func(name, a)
          }
      }
  }
}

///|
/// N(v, d), with complex values split into their real and imaginary parts.
fn high_precision_value(v : Expr, d : Int) -> Expr raise EvalError {
  let closed = @expr.free_symbols(v).length() == 0
  if closed && @expr.has(v, Const("I")) {
    match @calc.split_complex(v) {
      Some((re, im)) => {
        let r = high_precision_value(re, d)
        let i = high_precision_value(im, d)
        return @expr.add([r, @expr.mul([i, Const("I")])])
      }
      None =>
        raise EvalError(
          "N: \{@expr.to_text(v)} is complex; at high precision, only elementary functions take complex values. N without digits gives it as a double",
        )
    }
  }
  @expr.high_precision(v, d) catch {
    @expr.BigFloatError(msg) => raise EvalError("N: \{msg}")
  }
}
