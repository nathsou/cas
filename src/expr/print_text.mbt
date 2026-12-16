// Plain-text printer. Output parses back with the input language.

///|
let prec_rel = 1

///|
let prec_add = 10

///|
let prec_mul = 20

///|
let prec_pow = 30

///|
let prec_atom = 100

///|
/// When set, sums are shown with their terms in the order given, as for a
/// step of a derivation shown as it was written.
pub let keep_term_order : Ref[Bool] = Ref::new(false)

///|
/// Orders the terms of a sum for display: higher degree first, constants last.
pub fn display_terms(ts : Array[Expr]) -> Array[Expr] {
  let out = ts.copy()
  if keep_term_order.val {
    return out
  }
  // Series: ascending powers with the order term last.
  if out.iter().any(t => t is Fn("O", _)) {
    out.sort_by((a, b) => {
      let oa = a is Fn("O", _)
      let ob = b is Fn("O", _)
      if oa != ob {
        return if oa { 1 } else { -1 }
      }
      let da = term_degree(a)
      let db = term_degree(b)
      if da != db {
        return da.compare(db)
      }
      cmp(a, b)
    })
    return out
  }
  // Numbers and imaginary numbers (c*I) go last, real part first.
  let numeric_rank = fn(t : Expr) -> Int32 {
    match t {
      Num(_) | Float(_) => 1
      _ => if has(t, Const("I")) { 2 } else { 0 }
    }
  }
  out.sort_by((a, b) => {
    let na = numeric_rank(a)
    let nb = numeric_rank(b)
    if na != nb {
      return na.compare(nb)
    }
    let da = term_degree(a)
    let db = term_degree(b)
    if da != db {
      return db.compare(da)
    }
    cmp(a, b)
  })
  // `1 - sqrt(2)` reads better than `-sqrt(2) + 1`.
  if out.length() == 2 &&
    out[0].is_negative_term() &&
    (out[1] is (Num(_) | Float(_)) && !out[1].is_negative_term()) {
    return [out[1], out[0]]
  }
  out
}

///|
/// Splits a product into numerator and denominator factor lists and a sign.
/// Returns (negative?, numerator factors, denominator factors).
pub fn split_fraction(e : Expr) -> (Bool, Array[Expr], Array[Expr]) {
  let fs = match e {
    Mul(fs) => fs
    _ => [e]
  }
  let nums : Array[Expr] = []
  let dens : Array[Expr] = []
  let mut negative = false
  for f in fs {
    match f {
      Num(r) => {
        let r = if r.is_neg() {
          negative = !negative
          r.neg()
        } else {
          r
        }
        if !r.num().is_one() {
          nums.push(Expr::integer(r.num()))
        }
        if !r.den().is_one() {
          dens.push(Expr::integer(r.den()))
        }
      }
      Float(x) if x < 0.0 => {
        negative = !negative
        if x != -1.0 {
          nums.push(Float(-x))
        }
      }
      Pow(b, ex) if ex.is_negative_term() => dens.push(pow(b, neg(ex)))
      _ => nums.push(f)
    }
  }
  (negative, nums, dens)
}

///|
pub fn to_text(e : Expr) -> String {
  text_prec(e, 0)
}

///|
fn paren_if(s : String, cond : Bool) -> String {
  if cond {
    "(" + s + ")"
  } else {
    s
  }
}

///|
fn text_prec(e : Expr, ctx : Int32) -> String {
  match e {
    Num(r) =>
      if r.is_integer() {
        paren_if(r.to_string(), r.is_neg() && ctx > prec_add)
      } else {
        paren_if(r.to_string(), ctx >= prec_mul)
      }
    Float(f) => paren_if(format_double(f), f < 0.0 && ctx > prec_add)
    Sym(s) => s
    Const(c) =>
      match c {
        "E" => "e"
        "-oo" => paren_if("-oo", ctx > prec_add)
        _ => c
      }
    Add(ts) => {
      let sb = StringBuilder()
      let terms = display_terms(ts)
      for i, t in terms {
        if i == 0 {
          // A series term (x - a) that leads keeps its parentheses.
          let c = if t is Add(_) { prec_add + 1 } else { prec_add }
          sb.write_string(text_prec(t, c))
        } else if t.is_negative_term() {
          sb.write_string(" - ")
          sb.write_string(text_prec(neg_display(t), prec_add + 1))
        } else {
          sb.write_string(" + ")
          sb.write_string(text_prec(t, prec_add + 1))
        }
      }
      paren_if(sb.to_string(), ctx > prec_add)
    }
    Mul(_) => {
      let (negative, nums, dens) = split_fraction(e)
      let num_s = if nums.length() == 0 {
        "1"
      } else {
        nums.map(f => text_prec(f, prec_mul)).join("*")
      }
      let body = if dens.length() == 0 {
        num_s
      } else {
        let den_s = if dens.length() == 1 {
          text_prec(dens[0], prec_pow)
        } else {
          "(" + dens.map(f => text_prec(f, prec_mul)).join("*") + ")"
        }
        let num_s = if nums.length() > 1 && ctx >= prec_mul {
          num_s
        } else {
          num_s
        }
        num_s + "/" + den_s
      }
      if negative {
        paren_if("-" + body, ctx > prec_add)
      } else {
        paren_if(body, ctx > prec_mul)
      }
    }
    Pow(Const("E"), x) => "exp(" + text_prec(x, 0) + ")"
    Pow(b, Num(r)) if r == @num.Rational::frac(1, 2) =>
      "sqrt(" + text_prec(b, 0) + ")"
    Pow(b, x) if x.is_negative_term() =>
      paren_if("1/" + text_prec(pow(b, neg(x)), prec_pow), ctx >= prec_mul)
    Pow(b, x) => {
      let bs = text_prec(b, prec_pow + 1)
      let xs = text_prec(x, prec_pow + 1)
      paren_if(bs + "^" + xs, ctx > prec_pow)
    }
    Fn("bigfloat", [Num(m), Num(k)]) =>
      match k.to_int() {
        Some(k) => format_bigfloat(m.num(), k)
        None => "bigfloat"
      }
    Fn("factorial", [x]) => text_prec(x, prec_atom) + "!"
    Fn("Lambda", [List(ps), body, ..]) => {
      let head = if ps.length() == 1 {
        text_prec(ps[0], 0)
      } else {
        "(" + ps.map(a => text_prec(a, 0)).join(", ") + ")"
      }
      paren_if(head + " -> " + text_prec(body, 0), ctx > prec_rel + 1)
    }
    // An index into a value that is not known yet, as in p -> p[1].
    Fn("index", [a, Fn("span", [lo, hi])]) =>
      text_prec(a, prec_atom) + "[" + text_prec(lo, 0) + ".." + text_prec(hi, 0) + "]"
    Fn("index", [a, i]) => text_prec(a, prec_atom) + "[" + text_prec(i, 0) + "]"
    Fn(name, args) =>
      name + "(" + args.map(a => text_prec(a, 0)).join(", ") + ")"
    List(xs) => "[" + xs.map(a => text_prec(a, 0)).join(", ") + "]"
    Rel(op, a, b) =>
      paren_if(
        text_prec(a, prec_rel + 1) + " " + op + " " + text_prec(b, prec_rel + 1),
        ctx > prec_rel,
      )
    Bool(b) => b.to_string()
    Str(s) => s
  }
}

///|
pub impl Show for Expr with fn output(self, logger) {
  logger.write_string(to_text(self))
}
