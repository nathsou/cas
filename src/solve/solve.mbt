// Equation solving.

///|
fn ex_int(i : Int32) -> Expr {
  Expr::int(i)
}

///|
/// Turns an equation into an expression equal to zero.
pub fn to_zero_form(eq : Expr) -> Expr {
  match eq {
    Rel("=", a, b) => @expr.sub(a, b)
    _ => eq
  }
}

///|
fn push_unique(out : Array[Expr], v : Expr) -> Unit {
  let c = @poly.cancel(v)
  for o in out {
    if o == c || @poly.cancel(@expr.sub(o, c)).is_zero() {
      return
    }
  }
  out.push(c)
}

///|
/// Solutions of eq for x (a list, possibly empty). Returns None when no
/// method applies.
pub fn solve(eq : Expr, x : String) -> Array[Expr]? {
  let f = to_zero_form(eq)
  let xs = Expr::Sym(x)
  let c = @poly.cancel(f)
  let (num, den) = c.numer_denom()
  if !@expr.has_symbol(num, x) {
    return if num.is_zero() { None } else { Some([]) }
  }
  let sols = match solve_zero(num, x, 0) {
    Some(s) => s
    None => return None
  }
  // Discard solutions where the denominator vanishes.
  let out : Array[Expr] = []
  for s in sols {
    if @expr.has_symbol(den, x) {
      let dv = @poly.cancel(@expr.subs(den, xs, s))
      if dv.is_zero() {
        continue
      }
    }
    push_unique(out, s)
  }
  Some(sort_solutions(out))
}

///|
/// Real numeric solutions first in ascending order, then the rest.
pub fn sort_solutions(vs : Array[Expr]) -> Array[Expr] {
  let keyed = vs.map(v => {
    let k = match @expr.to_double(@expr.evalf(v)) {
      Some(d) => d
      None => @double.not_a_number
    }
    (k, v)
  })
  keyed.sort_by((a, b) => {
    match (a.0.is_nan(), b.0.is_nan()) {
      (false, false) => a.0.compare(b.0)
      (false, true) => -1
      (true, false) => 1
      _ => 0
    }
  })
  keyed.map(kv => kv.1)
}

///|
fn solve_zero(f : Expr, x : String, depth : Int32) -> Array[Expr]? {
  if depth > 6 {
    return None
  }
  let xs = Expr::Sym(x)
  // Products: solve each factor.
  match @poly.factor(f) {
    Mul(fs) if fs.length() > 1 => {
      let out : Array[Expr] = []
      let mut any = false
      for g in fs {
        let base = match g {
          Pow(b, Num(q)) if !q.is_neg() => b
          _ => g
        }
        if !@expr.has_symbol(base, x) {
          continue
        }
        match solve_zero_single(base, x, depth) {
          Some(s) => {
            any = true
            for v in s {
              push_unique(out, v)
            }
          }
          None => return None
        }
      }
      return if any { Some(out) } else { None }
    }
    Pow(b, Num(q)) if !q.is_neg() => return solve_zero_single(b, x, depth)
    _ => ()
  }
  ignore(xs)
  solve_zero_single(f, x, depth)
}

///|
fn solve_zero_single(f : Expr, x : String, depth : Int32) -> Array[Expr]? {
  let xs = Expr::Sym(x)
  // Polynomial in x.
  match @poly.coeffs_in(f, xs) {
    Some(cs) => return solve_poly(cs, x)
    None => ()
  }
  // Polynomial in a single kernel g(x).
  let gens = @poly.find_gens(f).filter(g => @expr.has_symbol(g, x))
  if gens.length() == 1 && gens[0] != xs {
    let g = gens[0]
    let t = "_s\{depth}"
    let ft = @expr.subs(f, g, Expr::Sym(t))
    if !@expr.has_symbol(ft, x) {
      match solve_zero(ft, t, depth + 1) {
        Some(ts) => {
          let out : Array[Expr] = []
          for tv in ts {
            match invert(g, tv, x, depth) {
              Some(vs) =>
                for v in vs {
                  push_unique(out, v)
                }
              None => return None
            }
          }
          return Some(out)
        }
        None => ()
      }
    }
  }
  // Isolation when x occurs in a single subterm.
  match isolate(f, @expr.zero, x, depth) {
    Some(s) => Some(s)
    None => None
  }
}

///|
/// Solves g(x) = v for x.
fn invert(g : Expr, v : Expr, x : String, depth : Int32) -> Array[Expr]? {
  let xs = Expr::Sym(x)
  if g == xs {
    return Some([v])
  }
  let sub = fn(h : Expr, w : Expr) -> Array[Expr]? {
    solve_zero(@expr.sub(h, w), x, depth + 1)
  }
  match g {
    Pow(Const("E"), h) => sub(h, @expr.log(v))
    Pow(b, n) if !@expr.has_symbol(n, x) => {
      // b^n = v -> b = v^(1/n); for even integer n also -v^(1/n)
      let r = @expr.pow(v, @expr.pow(n, @expr.minus_one))
      let out : Array[Expr] = []
      match sub(b, r) {
        Some(s) => out.push_iter(s.iter())
        None => return None
      }
      match n {
        Num(q) if q.is_integer() && q.num().is_even() =>
          match sub(b, @expr.neg(r)) {
            Some(s) => out.push_iter(s.iter())
            None => ()
          }
        _ => ()
      }
      Some(out)
    }
    Pow(c, h) if !@expr.has_symbol(c, x) =>
      sub(h, @expr.div(@expr.log(v), @expr.log(c)))
    Fn("log", [h]) => sub(h, @expr.exp(v))
    Fn("sin", [h]) => {
      let a = @expr.func("asin", [v])
      let out : Array[Expr] = []
      match sub(h, a) {
        Some(s) => out.push_iter(s.iter())
        None => return None
      }
      match sub(h, @expr.sub(@expr.pi, a)) {
        Some(s) => out.push_iter(s.iter())
        None => ()
      }
      Some(out)
    }
    Fn("cos", [h]) => {
      let a = @expr.func("acos", [v])
      let out : Array[Expr] = []
      match sub(h, a) {
        Some(s) => out.push_iter(s.iter())
        None => return None
      }
      match sub(h, @expr.sub(@expr.mul([ex_int(2), @expr.pi]), a)) {
        Some(s) => out.push_iter(s.iter())
        None => ()
      }
      Some(out)
    }
    Fn("tan", [h]) => sub(h, @expr.func("atan", [v]))
    Fn("asin", [h]) => sub(h, @expr.sin(v))
    Fn("acos", [h]) => sub(h, @expr.cos(v))
    Fn("atan", [h]) => sub(h, @expr.tan(v))
    Fn("sinh", [h]) => sub(h, @expr.func("asinh", [v]))
    Fn("cosh", [h]) => sub(h, @expr.func("acosh", [v]))
    Fn("tanh", [h]) => sub(h, @expr.func("atanh", [v]))
    Fn("abs", [h]) => {
      let out : Array[Expr] = []
      match sub(h, v) {
        Some(s) => out.push_iter(s.iter())
        None => return None
      }
      match sub(h, @expr.neg(v)) {
        Some(s) => out.push_iter(s.iter())
        None => ()
      }
      Some(out)
    }
    _ => None
  }
}

///|
/// Moves everything free of x to the right and inverts outer operations.
fn isolate(lhs : Expr, rhs : Expr, x : String, depth : Int32) -> Array[Expr]? {
  if depth > 8 {
    return None
  }
  let xs = Expr::Sym(x)
  if lhs == xs {
    return Some([rhs])
  }
  match lhs {
    Add(ts) => {
      let dep = ts.filter(t => @expr.has_symbol(t, x))
      let indep = ts.filter(t => !@expr.has_symbol(t, x))
      if dep.length() != 1 {
        return None
      }
      isolate(dep[0], @expr.sub(rhs, @expr.add(indep)), x, depth + 1)
    }
    Mul(fs) => {
      let dep = fs.filter(t => @expr.has_symbol(t, x))
      let indep = fs.filter(t => !@expr.has_symbol(t, x))
      if dep.length() != 1 {
        return None
      }
      isolate(dep[0], @expr.div(rhs, @expr.mul(indep)), x, depth + 1)
    }
    _ => invert(lhs, rhs, x, depth)
  }
}

///|
/// Roots of sum cs[i] x^i (coefficients free of x).
fn solve_poly(cs : Array[Expr], x : String) -> Array[Expr]? {
  let n = cs.length() - 1
  if n < 1 {
    return Some([])
  }
  match n {
    1 => Some([@poly.cancel(@expr.neg(@expr.div(cs[0], cs[1])))])
    2 => {
      let a = cs[2]
      let b = cs[1]
      let c = cs[0]
      let d = @poly.cancel(
        @expr.sub(@expr.pow(b, ex_int(2)), @expr.mul([ex_int(4), a, c])),
      )
      let fd = @poly.factor(d)
      let sd = @expr.sqrt(
        if @expr.complexity(fd) < @expr.complexity(d) {
          fd
        } else {
          d
        },
      )
      let two_a = @expr.mul([ex_int(2), a])
      let r1 = @expr.div(@expr.sub(@expr.neg(b), sd), two_a)
      let r2 = @expr.div(@expr.add([@expr.neg(b), sd]), two_a)
      let out : Array[Expr] = []
      push_unique(out, @poly.expand(r1))
      push_unique(out, @poly.expand(r2))
      Some(out)
    }
    _ => {
      // Binomial x^n = c.
      let middle_zero = cs[1:n].iter().all(c => c.is_zero())
      if middle_zero && cs.iter().all(c => !@expr.has_symbol(c, x)) {
        let r = @expr.neg(@expr.div(cs[0], cs[n]))
        let out : Array[Expr] = []
        // n-th roots: r^(1/n) * exp(2 pi i k / n)
        for k in 0..<n {
          let w = @expr.exp(
            @expr.mul([Expr::rat(2 * k, n), @expr.pi, @expr.imag]),
          )
          let root = @expr.mul([@expr.pow(r, Expr::rat(1, n)), w])
          push_unique(out, numeric_if_messy(root))
        }
        return Some(out)
      }
      // Numeric roots for numeric coefficients.
      numeric_roots(cs)
    }
  }
}

///|
fn numeric_if_messy(e : Expr) -> Expr {
  if @expr.has(e, @expr.e_const) {
    let c = @calc.exp_to_trig(e)
    if @expr.complexity(c) < 30 {
      return @poly.expand(c)
    }
    @expr.evalf(e)
  } else {
    e
  }
}

///|
/// Solves a system of equations for the given variables. Each solution is a
/// list of Rel("=", var, value).
pub fn solve_system(
  eqs : Array[Expr],
  vars : Array[String],
) -> Array[Array[Expr]]? {
  let fs = eqs
    .map(e => @poly.cancel(to_zero_form(e)).numer_denom().0)
    .filter(f => !f.is_zero())
  match linear_system(fs, vars) {
    Some(r) => return Some(r)
    None => ()
  }
  match system_rec(fs, vars, 0) {
    Some(sols) =>
      Some(
        sols.map(m => {
          vars.filter(v => m.contains(v)).map(v => Rel("=", Expr::Sym(v), m[v]))
        }),
      )
    None => None
  }
}

///|
/// Substitution-based elimination. Returns assignments per solution.
fn system_rec(
  fs : Array[Expr],
  vars : Array[String],
  depth : Int32,
) -> Array[Map[String, Expr]]? {
  if depth > 6 {
    return None
  }
  // Substitution can leave fractions: keep their numerators.
  let fs = fs
    .map(f => @poly.cancel(f).numer_denom().0)
    .filter(f => !f.is_zero())
  if fs.length() == 0 {
    return Some([Map([])])
  }
  // Inconsistent constant equation.
  if fs.iter().any(f => vars.iter().all(v => !@expr.has_symbol(f, v))) {
    return Some([])
  }
  // Pick the (equation, variable) pair of lowest degree.
  let mut best_i = -1
  let mut best_v = ""
  let mut best_d = 1000
  for i, f in fs {
    for v in vars {
      if !@expr.has_symbol(f, v) {
        continue
      }
      match @poly.degree(f, Expr::Sym(v)) {
        Some(d) if d < best_d => {
          best_i = i
          best_v = v
          best_d = d
        }
        _ => ()
      }
    }
  }
  if best_i < 0 {
    return None
  }
  // Eliminate with a resultant when only high degrees remain.
  if best_d > 2 && fs.length() >= 2 {
    let v = best_v
    match @poly.resultant_expr(fs[0], fs[1], Expr::Sym(v)) {
      Some(r) if !r.is_zero() => {
        let others = vars.filter(w => w != v)
        let rest = [r]
        for i in 2..<fs.length() {
          rest.push(fs[i])
        }
        guard system_rec(rest, others, depth + 1) is Some(partials) else {
          return None
        }
        let out : Array[Map[String, Expr]] = []
        for p in partials {
          let f0 = @expr.subs_map(fs[0], p)
          guard solve(f0, v) is Some(vs) else { continue }
          for val in vs {
            let f1 = @poly.cancel(
              @expr.subs_map(@expr.subs(fs[1], Expr::Sym(v), val), p),
            )
            if f1.is_zero() || is_numerically_zero(f1) {
              let m = p.copy()
              m[v] = val
              out.push(m)
            }
          }
        }
        return Some(out)
      }
      _ => ()
    }
  }
  guard solve(fs[best_i], best_v) is Some(vals) else { return None }
  let others = vars.filter(w => w != best_v)
  let rest : Array[Expr] = []
  for i, f in fs {
    if i != best_i {
      rest.push(f)
    }
  }
  let out : Array[Map[String, Expr]] = []
  for val in vals {
    let sub_fs = rest.map(f => @expr.subs(f, Expr::Sym(best_v), val))
    guard system_rec(sub_fs, others, depth + 1) is Some(partials) else {
      return None
    }
    for p in partials {
      let m = p.copy()
      // Back-substitute into this variable's value.
      m[best_v] = @poly.cancel(@expr.subs_map(val, p))
      out.push(m)
    }
  }
  Some(out)
}

///|
fn is_numerically_zero(e : Expr) -> Bool {
  match to_complex(e) {
    Some(z) => cabs(z) < 1.0e-9
    None => false
  }
}

///|
/// Gaussian elimination when every equation is linear in the variables.
fn linear_system(fs : Array[Expr], vars : Array[String]) -> Array[Array[Expr]]? {
  let n = vars.length()
  let rows : Array[Array[Expr]] = []
  for f in fs {
    let ex = @poly.expand(f)
    let row = Array::make(n + 1, @expr.zero)
    let terms = match ex {
      Add(ts) => ts
      _ => [ex]
    }
    for t in terms {
      let mut placed = false
      for j, v in vars {
        if @expr.has_symbol(t, v) {
          let c = @poly.cancel(@expr.div(t, Expr::Sym(v)))
          if vars.iter().any(w => @expr.has_symbol(c, w)) {
            return None
          }
          row[j] = @expr.add([row[j], c])
          placed = true
          break
        }
      }
      if !placed {
        row[n] = @expr.sub(row[n], t)
      }
    }
    rows.push(row)
  }
  let (r, pivots) = rref_rows(rows, n)
  // Inconsistency: 0 = nonzero.
  for row in r {
    if row[:n].iter().all(c => c.is_zero()) && !row[n].is_zero() {
      return Some([])
    }
  }
  // Free variables stay symbolic.
  let sol : Array[Expr] = []
  for j, v in vars {
    match pivots.search(j) {
      Some(i) => {
        let mut val = r[i][n]
        for k in 0..<n {
          if k != j && !r[i][k].is_zero() && !pivots.contains(k) {
            val = @expr.sub(val, @expr.mul([r[i][k], Expr::Sym(vars[k])]))
          }
        }
        sol.push(Rel("=", Expr::Sym(v), @poly.cancel(val)))
      }
      None => ()
    }
  }
  Some([sol])
}
