// Symbolic differentiation.

///|
using @expr {type Expr}

///|
fn ex_int(i : Int32) -> Expr {
  Expr::int(i)
}

///|
/// d/dx of e, where x is a symbol name.
pub fn diff(e : Expr, x : String) -> Expr {
  match e {
    Num(_) | Float(_) | Const(_) | Bool(_) | Str(_) => @expr.zero
    Sym(s) => if s == x { @expr.one } else { @expr.zero }
    Add(ts) => @expr.add(ts.map(t => diff(t, x)))
    Mul(fs) => {
      let terms : Array[Expr] = []
      for i, f in fs {
        let df = diff(f, x)
        if df.is_zero() {
          continue
        }
        let rest : Array[Expr] = [df]
        for j, g in fs {
          if j != i {
            rest.push(g)
          }
        }
        terms.push(@expr.mul(rest))
      }
      @expr.add(terms)
    }
    Pow(b, n) => {
      let db = diff(b, x)
      let dn = diff(n, x)
      if dn.is_zero() {
        if db.is_zero() {
          return @expr.zero
        }
        // n * b^(n-1) * b'
        @expr.mul([n, @expr.pow(b, @expr.sub(n, @expr.one)), db])
      } else if db.is_zero() {
        // b^n * log(b) * n'
        @expr.mul([e, @expr.log(b), dn])
      } else {
        // b^n * (n' log b + n b'/b)
        @expr.mul([
          e,
          @expr.add([
            @expr.mul([dn, @expr.log(b)]),
            @expr.mul([n, db, @expr.pow(b, @expr.minus_one)]),
          ]),
        ])
      }
    }
    Fn("Integral", [f, Sym(v)]) if v == x => f
    Fn("Derivative", args) =>
      if @expr.has_symbol(e, x) {
        let out = args.copy()
        out.push(Sym(x))
        Fn("Derivative", out)
      } else {
        @expr.zero
      }
    Fn(name, [u]) => {
      let du = diff(u, x)
      if du.is_zero() {
        return @expr.zero
      }
      match fn_derivative(name, u) {
        Some(d) => @expr.mul([d, du])
        None => Fn("Derivative", [e, Sym(x)])
      }
    }
    Fn("atan2", [y, w]) => {
      // d atan2(y, w) = (w dy - y dw)/(w^2 + y^2)
      let r2 = @expr.add([@expr.pow(w, ex_int(2)), @expr.pow(y, ex_int(2))])
      @expr.div(
        @expr.sub(@expr.mul([w, diff(y, x)]), @expr.mul([y, diff(w, x)])),
        r2,
      )
    }
    Fn("polygamma", [n, u]) if !@expr.has_symbol(n, x) =>
      @expr.mul([
        @expr.func("polygamma", [@expr.add([n, @expr.one]), u]),
        diff(u, x),
      ])
    Fn(("besselj" | "bessely" | "besseli" | "besselk") as name, [nu, u]) if !@expr.has_symbol(
        nu, x,
      ) => {
      // J' = (J_(ν-1) - J_(ν+1))/2, the same for Y; I' = (I_(ν-1) + I_(ν+1))/2;
      // K' = -(K_(ν-1) + K_(ν+1))/2.
      let lo = @expr.func(name, [@expr.sub(nu, @expr.one), u])
      let hi = @expr.func(name, [@expr.add([nu, @expr.one]), u])
      let d = match name {
        "besselj" | "bessely" => @expr.sub(lo, hi)
        "besseli" => @expr.add([lo, hi])
        _ => @expr.neg(@expr.add([lo, hi]))
      }
      @expr.mul([@expr.half, d, diff(u, x)])
    }
    Fn("beta", [p, q]) => {
      // B(p, q) ((ψ(p) - ψ(p + q)) p' + (ψ(q) - ψ(p + q)) q')
      let s = @expr.func("digamma", [@expr.add([p, q])])
      @expr.mul([
        e,
        @expr.add([
          @expr.mul([@expr.sub(@expr.func("digamma", [p]), s), diff(p, x)]),
          @expr.mul([@expr.sub(@expr.func("digamma", [q]), s), diff(q, x)]),
        ]),
      ])
    }
    Fn(_, args) =>
      if args.iter().any(a => @expr.has_symbol(a, x)) {
        Fn("Derivative", [e, Sym(x)])
      } else {
        @expr.zero
      }
    List(xs) => List(xs.map(t => diff(t, x)))
    Rel(op, a, b) => Rel(op, diff(a, x), diff(b, x))
  }
}

///|
/// Derivative of a one-argument function evaluated at u.
fn fn_derivative(name : String, u : Expr) -> Expr? {
  let one = @expr.one
  let sq = @expr.pow(u, ex_int(2))
  let r = match name {
    "sin" => @expr.cos(u)
    "cos" => @expr.neg(@expr.sin(u))
    "tan" => @expr.add([one, @expr.pow(@expr.tan(u), ex_int(2))])
    "cot" =>
      @expr.neg(@expr.add([one, @expr.pow(@expr.func("cot", [u]), ex_int(2))]))
    "sec" => @expr.mul([@expr.func("sec", [u]), @expr.tan(u)])
    "csc" =>
      @expr.neg(@expr.mul([@expr.func("csc", [u]), @expr.func("cot", [u])]))
    "asin" => @expr.pow(@expr.sub(one, sq), Expr::rat(-1, 2))
    "acos" => @expr.neg(@expr.pow(@expr.sub(one, sq), Expr::rat(-1, 2)))
    "atan" => @expr.pow(@expr.add([one, sq]), @expr.minus_one)
    "sinh" => @expr.func("cosh", [u])
    "cosh" => @expr.func("sinh", [u])
    "tanh" => @expr.sub(one, @expr.pow(@expr.func("tanh", [u]), ex_int(2)))
    "asinh" => @expr.pow(@expr.add([sq, one]), Expr::rat(-1, 2))
    "acosh" => @expr.pow(@expr.sub(sq, one), Expr::rat(-1, 2))
    "atanh" => @expr.pow(@expr.sub(one, sq), @expr.minus_one)
    "log" => @expr.pow(u, @expr.minus_one)
    "abs" => @expr.func("sign", [u])
    "sign" | "floor" | "ceil" | "round" | "trunc" => @expr.zero
    "erf" =>
      @expr.mul([
        ex_int(2),
        @expr.pow(@expr.pi, Expr::rat(-1, 2)),
        @expr.exp(@expr.neg(sq)),
      ])
    "gamma" => @expr.mul([@expr.func("gamma", [u]), @expr.func("digamma", [u])])
    "factorial" =>
      @expr.mul([
        @expr.func("factorial", [u]),
        @expr.func("digamma", [@expr.add([u, one])]),
      ])
    "erfc" =>
      @expr.mul([
        ex_int(-2),
        @expr.pow(@expr.pi, Expr::rat(-1, 2)),
        @expr.exp(@expr.neg(sq)),
      ])
    "digamma" => @expr.func("polygamma", [one, u])
    "lambertw" => {
      let w = @expr.func("lambertw", [u])
      @expr.div(w, @expr.mul([u, @expr.add([one, w])]))
    }
    "Si" => @expr.div(@expr.sin(u), u)
    "Ci" => @expr.div(@expr.cos(u), u)
    "Ei" => @expr.div(@expr.exp(u), u)
    "li" => @expr.pow(@expr.log(u), @expr.minus_one)
    "elliptic_k" => {
      let k = @expr.func("elliptic_k", [u])
      let e = @expr.func("elliptic_e", [u])
      let um = @expr.sub(one, u)
      @expr.div(
        @expr.sub(e, @expr.mul([um, k])),
        @expr.mul([ex_int(2), u, um]),
      )
    }
    "elliptic_e" =>
      @expr.div(
        @expr.sub(@expr.func("elliptic_e", [u]), @expr.func("elliptic_k", [u])),
        @expr.mul([ex_int(2), u]),
      )
    _ => return None
  }
  Some(r)
}

///|
/// n-th derivative.
pub fn diff_n(e : Expr, x : String, n : Int32) -> Expr {
  let mut r = e
  for _ in 0..<n {
    r = diff(r, x)
  }
  r
}
