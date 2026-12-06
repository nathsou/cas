// Conversion between expressions and polynomials, and the expression-level
// operations built on it: expand, cancel, together.

///|
using @expr {type Expr}

///|
/// Splits a non-polynomial factor into (generator, power).
fn gen_power(e : Expr) -> (Expr, Int32)? {
  match e {
    Pow(b, Num(q)) if !q.is_integer() =>
      match q.num().to_int() {
        Some(p) =>
          Some(
            (
              @expr.pow(
                b,
                Num(@num.Rational::new(@num.Integer::one(), q.den())),
              ),
              p,
            ),
          )
        None => None
      }
    Pow(b, ex) if !ex.is_number() => {
      // b^(k*rest) = (b^rest)^k for integer k
      let (c, rest) = ex.split_coef()
      match c {
        Q(r) if r.is_integer() && !r.is_one() =>
          match r.to_int() {
            Some(k) => Some((@expr.pow(b, rest), k))
            None => None
          }
        _ => None
      }
    }
    _ => None
  }
}

///|
/// Collects the polynomial generators of an expression.
pub fn find_gens(e : Expr) -> Array[Expr] {
  let out : Array[Expr] = []
  fn push(g : Expr) -> Unit {
    if !out.contains(g) {
      out.push(g)
    }
  }

  fn go(e : Expr) -> Unit {
    match e {
      Num(_) | Float(_) => ()
      Add(xs) | Mul(xs) =>
        for x in xs {
          go(x)
        }
      Pow(b, Num(q)) if q.is_integer() => go(b)
      Pow(_, _) =>
        match gen_power(e) {
          Some((g, _)) => push(g)
          None => push(e)
        }
      _ => push(e)
    }
  }

  go(e)
  out.sort_by(@expr.cmp)
  out
}

///|
fn gen_index(gens : Array[Expr], e : Expr) -> Int32? {
  gens.search(e)
}

///|
pub fn to_poly(e : Expr, gens : Array[Expr]) -> Poly? {
  match gen_index(gens, e) {
    Some(i) => return Some(Poly::variable(i))
    None => ()
  }
  match e {
    Num(r) => Some(C(r))
    Add(xs) => {
      let mut acc = pzero
      for x in xs {
        match to_poly(x, gens) {
          Some(p) => acc = acc.add(p)
          None => return None
        }
      }
      Some(acc)
    }
    Mul(xs) => {
      let mut acc = pone
      for x in xs {
        match to_poly(x, gens) {
          Some(p) => acc = acc.mul(p)
          None => return None
        }
      }
      Some(acc)
    }
    Pow(b, Num(q)) if q.is_integer() && !q.is_neg() =>
      match (q.to_int(), to_poly(b, gens)) {
        (Some(n), Some(p)) => Some(p.pow(n))
        _ => None
      }
    Pow(_, _) =>
      match gen_power(e) {
        Some((g, k)) if k > 0 =>
          match gen_index(gens, g) {
            Some(i) => Some(Poly::variable(i).pow(k))
            None => None
          }
        _ => None
      }
    _ => None
  }
}

///|
/// Converts to a fraction of polynomials (not necessarily reduced).
pub fn to_ratfunc(e : Expr, gens : Array[Expr]) -> (Poly, Poly)? {
  match gen_index(gens, e) {
    Some(i) => return Some((Poly::variable(i), pone))
    None => ()
  }
  match e {
    Num(r) => Some((C(r), pone))
    Add(xs) => {
      let mut n = pzero
      let mut d = pone
      for x in xs {
        match to_ratfunc(x, gens) {
          Some((a, b)) =>
            if b == d {
              n = n.add(a)
            } else if b.is_one() {
              n = n.add(a.mul(d))
            } else {
              let l = lcm(d, b)
              let fd = l.exact_div(d).unwrap()
              let fb = l.exact_div(b).unwrap()
              n = n.mul(fd).add(a.mul(fb))
              d = l
            }
          None => return None
        }
      }
      Some((n, d))
    }
    Mul(xs) => {
      let mut n = pone
      let mut d = pone
      for x in xs {
        match to_ratfunc(x, gens) {
          Some((a, b)) => {
            n = n.mul(a)
            d = d.mul(b)
          }
          None => return None
        }
      }
      Some((n, d))
    }
    Pow(b, Num(q)) if q.is_integer() =>
      match (q.to_int(), to_ratfunc(b, gens)) {
        (Some(k), Some((n, d))) =>
          if k >= 0 {
            Some((n.pow(k), d.pow(k)))
          } else if n.is_zero() {
            None
          } else {
            Some((d.pow(-k), n.pow(-k)))
          }
        _ => None
      }
    Pow(_, _) =>
      match gen_power(e) {
        Some((g, k)) =>
          match gen_index(gens, g) {
            Some(i) =>
              if k >= 0 {
                Some((Poly::variable(i).pow(k), pone))
              } else {
                Some((pone, Poly::variable(i).pow(-k)))
              }
            None => None
          }
        None => None
      }
    _ => None
  }
}

///|
pub fn from_poly(p : Poly, gens : Array[Expr]) -> Expr {
  let terms : Array[Expr] = []
  p.each_term(gens.length(), (exps, c) => {
    let fs : Array[Expr] = [Num(c)]
    for i, k in exps {
      if k > 0 {
        fs.push(@expr.pow(gens[i], Expr::int(k)))
      }
    }
    terms.push(@expr.mul(fs))
  })
  @expr.add(terms)
}

///|
fn has_float(e : Expr) -> Bool {
  match e {
    Float(_) => true
    _ => e.args().iter().any(has_float)
  }
}

///|
/// Expands products and integer powers of sums. Function arguments are
/// expanded too; denominators are expanded separately.
pub fn expand(e : Expr) -> Expr {
  match e {
    Add(ts) => @expr.add(ts.map(expand))
    Mul(_) | Pow(_, _) => {
      let (n, d) = e.numer_denom()
      let n = expand_numerator(n)
      if d.is_one() {
        return n
      }
      let d = expand_numerator(d)
      let dinv = @expr.pow(d, @expr.minus_one)
      match n {
        Add(ts) => @expr.add(ts.map(t => @expr.mul([t, dinv])))
        _ => @expr.mul([n, dinv])
      }
    }
    Fn(name, args) => @expr.func(name, args.map(expand))
    List(xs) => List(xs.map(expand))
    Rel(op, a, b) => Rel(op, expand(a), expand(b))
    _ => e
  }
}

///|
fn expand_args(e : Expr) -> Expr {
  match e {
    Fn(name, args) => @expr.func(name, args.map(expand))
    Pow(b, ex) if !ex.is_integer_num() => @expr.pow(expand_args(b), expand(ex))
    _ => @expr.map_children(e, expand_args)
  }
}

///|
/// Expands an expression without denominators.
fn expand_numerator(e : Expr) -> Expr {
  let e = expand_args(e)
  if !has_float(e) {
    let gens = find_gens(e)
    match to_poly(e, gens) {
      Some(p) => return from_poly(p, gens)
      None => ()
    }
  }
  distribute(e)
}

///|
/// Generic distribution for expressions the polynomial path cannot handle.
fn distribute(e : Expr) -> Expr {
  match e {
    Add(ts) => @expr.add(ts.map(distribute))
    Mul(fs) => {
      let mut acc = @expr.one
      for f in fs {
        acc = mul_sums(acc, distribute(f))
      }
      acc
    }
    Pow(b, Num(q)) if q.is_integer() && !q.is_neg() && b is Add(_) =>
      match q.to_int() {
        Some(n) if n <= 64 => {
          let b = distribute(b)
          let mut acc = @expr.one
          for _ in 0..<n {
            acc = mul_sums(acc, b)
          }
          acc
        }
        _ => e
      }
    _ => e
  }
}

///|
/// Product of two sums, term by term (never re-forms a power of a sum).
fn mul_sums(a : Expr, b : Expr) -> Expr {
  let ta = match a {
    Add(ts) => ts
    _ => [a]
  }
  let tb = match b {
    Add(ts) => ts
    _ => [b]
  }
  let out : Array[Expr] = []
  for x in ta {
    for y in tb {
      out.push(@expr.mul([x, y]))
    }
  }
  @expr.add(out)
}

///|
/// Reduced numerator and denominator, with an integer-primitive denominator
/// whose leading coefficient is positive.
pub fn ratfunc_reduce(n : Poly, d : Poly) -> (Poly, Poly) {
  if n.is_zero() {
    return (pzero, pone)
  }
  let g = gcd(n, d)
  let n = if g.is_one() { n } else { n.exact_div(g).unwrap() }
  let d = if g.is_one() { d } else { d.exact_div(g).unwrap() }
  let dp = d.primitive_z()
  // d = c * dp
  let c = match d.exact_div(dp) {
    Some(C(r)) => r
    _ => @num.Rational::one()
  }
  (n.scale(c.inv()), dp)
}

///|
/// Cancels common factors between numerator and denominator.
pub fn cancel(e : Expr) -> Expr {
  match e {
    List(xs) => return List(xs.map(cancel))
    Rel(op, a, b) => return Rel(op, cancel(a), cancel(b))
    _ => ()
  }
  let e = cancel_args(e)
  if has_float(e) {
    return e
  }
  let gens = find_gens(e)
  match to_ratfunc(e, gens) {
    Some((n, d)) => {
      let (n, d) = ratfunc_reduce(n, d)
      ratfunc_to_expr(n, d, gens)
    }
    None => e
  }
}

///|
fn cancel_args(e : Expr) -> Expr {
  match e {
    Fn(name, args) => @expr.func(name, args.map(cancel))
    Pow(b, ex) if !ex.is_integer_num() => @expr.pow(cancel_args(b), cancel(ex))
    _ => @expr.map_children(e, cancel_args)
  }
}

///|
pub fn ratfunc_to_expr(n : Poly, d : Poly, gens : Array[Expr]) -> Expr {
  let ne = from_poly(n, gens)
  if d.is_one() {
    return ne
  }
  let de = from_poly(d, gens)
  // Pull the numeric content of the numerator out front: (2x+2)/y = 2(x+1)/y
  let c = n.content_z()
  let c = if n.lnum().is_neg() { c.neg() } else { c }
  if !c.is_one() && n.nterms() > 1 {
    let inner = from_poly(n.scale(c.inv()), gens)
    return @expr.mul([Num(c), inner, @expr.pow(de, @expr.minus_one)])
  }
  @expr.mul([ne, @expr.pow(de, @expr.minus_one)])
}

///|
/// Combines a sum of fractions over a common denominator.
pub fn together(e : Expr) -> Expr {
  cancel(e)
}

///|
/// Coefficients of e as a polynomial in x (lowest degree first), with
/// coefficients free of x. None if e is not polynomial in x.
pub fn coeffs_in(e : Expr, x : Expr) -> Array[Expr]? {
  let ex = expand(e)
  let terms = match ex {
    Add(ts) => ts
    _ => [ex]
  }
  let out : Array[Expr] = []
  for t in terms {
    let (k, rest) = split_power_of(t, x)
    guard k >= 0 && @expr.is_free_of(rest, x) else { return None }
    while out.length() <= k {
      out.push(@expr.zero)
    }
    out[k] = @expr.add([out[k], rest])
  }
  while out.length() > 0 && out[out.length() - 1].is_zero() {
    out.pop() |> ignore
  }
  Some(out)
}

///|
/// Splits a term into (k, rest) with term = x^k * rest; k = -1 if the power
/// of x is not a non-negative integer.
fn split_power_of(t : Expr, x : Expr) -> (Int32, Expr) {
  if t == x {
    return (1, @expr.one)
  }
  match t {
    Pow(b, Num(q)) if b == x =>
      match q.to_int() {
        Some(k) if k >= 0 => (k, @expr.one)
        _ => (-1, t)
      }
    Mul(fs) => {
      let mut k = 0
      let rest : Array[Expr] = []
      for f in fs {
        let (kf, r) = split_power_of(f, x)
        if kf < 0 {
          return (-1, t)
        }
        k += kf
        rest.push(r)
      }
      (k, @expr.mul(rest))
    }
    _ => (0, t)
  }
}

///|
/// Degree of e in x, if e is a polynomial in x.
pub fn degree(e : Expr, x : Expr) -> Int32? {
  match coeffs_in(e, x) {
    Some(cs) => Some(cs.length() - 1)
    None => None
  }
}

///|
/// Builds sum c_i x^i.
pub fn from_coeffs(cs : Array[Expr], x : Expr) -> Expr {
  @expr.add(cs.mapi((i, c) => @expr.mul([c, @expr.pow(x, Expr::int(i))])))
}

///|
/// Polynomial division of a by b in x: (quotient, remainder).
pub fn poly_divide(a : Expr, b : Expr, x : Expr) -> (Expr, Expr)? {
  let gens = find_gens(@expr.add([a, b]))
  // Put x first so it is the main variable.
  let gens = reorder_main(gens, x)
  match (to_poly(a, gens), to_poly(b, gens)) {
    (Some(pa), Some(pb)) =>
      if pb.is_zero() {
        None
      } else if pb.main_var() == 0 && !(pb.lc() is C(_)) {
        None
      } else {
        let (q, r) = pa.divrem(pb)
        Some((from_poly(q, gens), from_poly(r, gens)))
      }
    _ => None
  }
}

///|
pub fn reorder_main(gens : Array[Expr], x : Expr) -> Array[Expr] {
  let out = [x]
  for g in gens {
    if g != x {
      out.push(g)
    }
  }
  out
}

///|
/// Gcd of two polynomial expressions.
pub fn gcd_expr(a : Expr, b : Expr) -> Expr {
  let gens = find_gens(@expr.add([a, b]))
  match (to_poly(a, gens), to_poly(b, gens)) {
    (Some(pa), Some(pb)) => from_poly(gcd(pa, pb), gens)
    _ => @expr.one
  }
}

///|
pub fn lcm_expr(a : Expr, b : Expr) -> Expr {
  let gens = find_gens(@expr.add([a, b]))
  match (to_poly(a, gens), to_poly(b, gens)) {
    (Some(pa), Some(pb)) => from_poly(lcm(pa, pb), gens)
    _ => @expr.mul([a, b])
  }
}

///|
pub fn resultant_expr(a : Expr, b : Expr, x : Expr) -> Expr? {
  let gens = reorder_main(find_gens(@expr.add([a, b, x])), x)
  match (to_poly(a, gens), to_poly(b, gens)) {
    (Some(pa), Some(pb)) => Some(from_poly(resultant(pa, pb, 0), gens))
    _ => None
  }
}
