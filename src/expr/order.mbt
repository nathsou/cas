// A total order on expressions, used to sort the operands of canonical sums
// and products. Powers compare by base first so that x, x^2 and x^3 sit
// next to each other.

///|
fn kind_rank(e : Expr) -> Int32 {
  match e {
    Num(_) | Float(_) => 0
    // High-precision numbers sort with the numbers: 3.14…*x.
    Fn("bigfloat", _) => 1
    Const(_) => 1
    Sym(_) => 2
    Pow(_, _) => 2
    Fn(_, _) => 3
    Mul(_) => 4
    Add(_) => 5
    List(_) => 6
    Rel(_, _, _) => 7
    Bool(_) => 8
    Str(_) => 9
  }
}

///|
fn cmp_arrays(a : Array[Expr], b : Array[Expr]) -> Int32 {
  let n = Int32::min(a.length(), b.length())
  for i in 0..<n {
    let c = cmp(a[i], b[i])
    if c != 0 {
      return c
    }
  }
  a.length().compare(b.length())
}

///|
pub fn cmp(a : Expr, b : Expr) -> Int32 {
  if physical_equal(a, b) {
    return 0
  }
  // Exponentials sort like the function exp(g), after plain symbols.
  match (a, b) {
    (Pow(Const("E"), g), _) => return cmp(Fn("exp", [g]), b)
    (_, Pow(Const("E"), g)) => return cmp(a, Fn("exp", [g]))
    _ => ()
  }
  // Powers order by (base, exponent).
  if a is Pow(_, _) || b is Pow(_, _) {
    let (ab, ae) = a.base_exp()
    let (bb, be) = b.base_exp()
    let c = cmp(ab, bb)
    if c != 0 {
      return c
    }
    return cmp(ae, be)
  }
  let ra = kind_rank(a)
  let rb = kind_rank(b)
  if ra != rb {
    return ra.compare(rb)
  }
  match (a, b) {
    (Num(x), Num(y)) => x.compare(y)
    (Float(x), Float(y)) => x.compare(y)
    (Num(x), Float(y)) => {
      let c = x.to_double().compare(y)
      if c == 0 {
        -1
      } else {
        c
      }
    }
    (Float(x), Num(y)) => {
      let c = x.compare(y.to_double())
      if c == 0 {
        1
      } else {
        c
      }
    }
    (Const(x), Const(y)) => x.compare(y)
    (Sym(x), Sym(y)) => x.compare(y)
    (Fn(f, xs), Fn(g, ys)) => {
      let c = f.compare(g)
      if c != 0 {
        c
      } else {
        cmp_arrays(xs, ys)
      }
    }
    (Mul(xs), Mul(ys)) | (Add(xs), Add(ys)) | (List(xs), List(ys)) => {
      // Compare from the most significant (last) operand.
      let n = Int32::min(xs.length(), ys.length())
      for i in 1..<=n {
        let c = cmp(xs[xs.length() - i], ys[ys.length() - i])
        if c != 0 {
          return c
        }
      }
      xs.length().compare(ys.length())
    }
    (Rel(o1, a1, b1), Rel(o2, a2, b2)) => {
      let c = o1.compare(o2)
      if c != 0 {
        return c
      }
      let c2 = cmp(a1, a2)
      if c2 != 0 {
        c2
      } else {
        cmp(b1, b2)
      }
    }
    (Bool(x), Bool(y)) => x.compare(y)
    (Str(x), Str(y)) => x.compare(y)
    _ => 0
  }
}

///|
pub impl Compare for Expr with fn compare(a, b) {
  cmp(a, b)
}
