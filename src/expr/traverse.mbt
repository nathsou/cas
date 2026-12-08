// Generic traversal, substitution and structural queries.

///|
/// Rebuilds `e` from new children through the canonical constructors.
pub fn rebuild(e : Expr, children : Array[Expr]) -> Expr {
  match e {
    Add(_) => add(children)
    Mul(_) => mul(children)
    Pow(_, _) => pow(children[0], children[1])
    Fn(name, _) => func(name, children)
    List(_) => List(children)
    Rel(op, _, _) => Rel(op, children[0], children[1])
    _ => e
  }
}

///|
/// Applies `f` to every child and rebuilds canonically.
pub fn map_children(e : Expr, f : (Expr) -> Expr) -> Expr {
  let args = e.args()
  if args.length() == 0 {
    return e
  }
  let mut changed = false
  let out = args.map(a => {
    let b = f(a)
    if !physical_equal(a, b) {
      changed = true
    }
    b
  })
  if changed {
    rebuild(e, out)
  } else {
    e
  }
}

///|
/// Bottom-up rewrite: children first, then `f` on the rebuilt node.
pub fn transform(e : Expr, f : (Expr) -> Expr) -> Expr {
  f(map_children(e, c => transform(c, f)))
}

///|
/// Replaces every occurrence of `old` (structurally) by `new`.
pub fn subs(e : Expr, old : Expr, new : Expr) -> Expr {
  if e == old {
    return new
  }
  // Allow substituting inside sums/products: x+y+z with old=x+y.
  match (e, old) {
    (Add(ts), Add(os)) if os.length() < ts.length() =>
      match remove_all(ts, os) {
        Some(rest) => return add([new, subs(add(rest), old, new)])
        None => ()
      }
    (Mul(ts), Mul(os)) if os.length() < ts.length() =>
      match remove_all(ts, os) {
        Some(rest) => return mul([new, subs(mul(rest), old, new)])
        None => ()
      }
    _ => ()
  }
  map_children(e, c => subs(c, old, new))
}

///|
fn remove_all(ts : Array[Expr], os : Array[Expr]) -> Array[Expr]? {
  let rest = ts.copy()
  for o in os {
    match rest.search(o) {
      Some(i) => rest.remove(i) |> ignore
      None => return None
    }
  }
  Some(rest)
}

///|
/// Simultaneous substitution of symbols.
pub fn subs_map(e : Expr, m : Map[String, Expr]) -> Expr {
  match e {
    Sym(s) =>
      match m.get(s) {
        Some(v) => v
        None => e
      }
    _ => map_children(e, c => subs_map(c, m))
  }
}

///|
pub fn has(e : Expr, x : Expr) -> Bool {
  if e == x {
    return true
  }
  e.args().iter().any(a => has(a, x))
}

///|
pub fn has_symbol(e : Expr, name : String) -> Bool {
  match e {
    Sym(s) => s == name
    _ => e.args().iter().any(a => has_symbol(a, name))
  }
}

///|
pub fn is_free_of(e : Expr, x : Expr) -> Bool {
  !has(e, x)
}

///|
pub fn has_fn(e : Expr, name : String) -> Bool {
  match e {
    Fn(f, _) if f == name => true
    _ => e.args().iter().any(a => has_fn(a, name))
  }
}

///|
/// Free symbols in order of first appearance.
pub fn free_symbols(e : Expr) -> Array[String] {
  let out : Array[String] = []
  fn go(e : Expr) -> Unit {
    match e {
      Sym(s) => if !out.contains(s) { out.push(s) }
      Fn("Integral" | "Sum" | "Limit" | "Derivative", args) if args.length() >=
        2 => {
        // The integration variable is bound.
        go(args[0])
        for i in 2..<args.length() {
          go(args[i])
        }
      }
      _ =>
        for a in e.args() {
          go(a)
        }
    }
  }

  go(e)
  out.sort()
  out
}

///|
pub fn size(e : Expr) -> Int32 {
  let mut n = 1
  for a in e.args() {
    n += size(a)
  }
  n
}

///|
/// A complexity measure used to pick the simplest equivalent form.
pub fn complexity(e : Expr) -> Int32 {
  match e {
    Num(r) => if r.is_integer() { 1 } else { 2 }
    Float(_) | Sym(_) | Const(_) => 1
    Pow(b, Num(r)) if r == @num.Rational::frac(1, 2) => 1 + complexity(b)
    Pow(b, Num(r)) if r.is_minus_one() => 1 + complexity(b)
    Mul([Num(r), x]) if r.is_minus_one() => complexity(x)
    _ => {
      let mut n = 1
      for a in e.args() {
        n += complexity(a)
      }
      n
    }
  }
}

///|
/// Collects all subexpressions satisfying `pred` (no duplicates).
pub fn collect(e : Expr, pred : (Expr) -> Bool) -> Array[Expr] {
  let out : Array[Expr] = []
  fn go(e : Expr) -> Unit {
    if pred(e) {
      if !out.contains(e) {
        out.push(e)
      }
    }
    for a in e.args() {
      go(a)
    }
  }

  go(e)
  out
}

///|
/// Polynomial-style degree of `e` in symbol x when e is a monomial-like
/// term; used by printers to order sums naturally.
/// -t for display. Keeps a sum inside a product whole (series terms such as
/// -(x - 1)/2 are built without canonicalization).
pub fn neg_display(t : Expr) -> Expr {
  match t {
    Mul([Num(r), f]) if r == @num.Rational::from_int(-1) => f
    Mul([Num(r), .. rest]) if rest.iter().any(f => f is Add(_)) =>
      Mul([Num(r.neg()), ..rest])
    _ => neg(t)
  }
}

///|
pub fn term_degree(e : Expr) -> Double {
  match e {
    Sym(_) => 1.0
    Pow(Sym(_), Num(r)) => r.to_double()
    Pow(b, Num(r)) if !(b is Num(_)) => r.to_double() * term_degree(b)
    Mul(fs) => {
      let mut d = 0.0
      for f in fs {
        d = d + term_degree(f)
      }
      d
    }
    Add(ts) => {
      let mut d = 0.0
      for t in ts {
        d = Double::max(d, term_degree(t))
      }
      d
    }
    Fn(_, _) | Pow(_, _) => 0.5
    _ => 0.0
  }
}
