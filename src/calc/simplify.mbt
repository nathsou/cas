// Simplification heuristics and rewriting between trig and exponential forms.

///|
/// Rewrites trigonometric and hyperbolic functions as complex exponentials.
pub fn trig_to_exp(e : Expr) -> Expr {
  @expr.transform(e, fn(t) {
    match t {
      Fn("sin", [u]) => {
        let iu = @expr.mul([@expr.imag, u])
        @expr.mul([
          @expr.div(@expr.one, @expr.mul([ex_int(2), @expr.imag])),
          @expr.sub(@expr.exp(iu), @expr.exp(@expr.neg(iu))),
        ])
      }
      Fn("cos", [u]) => {
        let iu = @expr.mul([@expr.imag, u])
        @expr.mul([
          @expr.half,
          @expr.add([@expr.exp(iu), @expr.exp(@expr.neg(iu))]),
        ])
      }
      Fn("tan", [u]) =>
        @expr.div(trig_to_exp(@expr.sin(u)), trig_to_exp(@expr.cos(u)))
      Fn("sinh", [u]) =>
        @expr.mul([@expr.half, @expr.sub(@expr.exp(u), @expr.exp(@expr.neg(u)))])
      Fn("cosh", [u]) =>
        @expr.mul([
          @expr.half,
          @expr.add([@expr.exp(u), @expr.exp(@expr.neg(u))]),
        ])
      Fn("tanh", [u]) =>
        @expr.div(
          @expr.sub(@expr.exp(u), @expr.exp(@expr.neg(u))),
          @expr.add([@expr.exp(u), @expr.exp(@expr.neg(u))]),
        )
      _ => t
    }
  })
}

///|
/// Splits an exponent into (real part, imaginary part) assuming all symbols
/// are real: imaginary terms are those carrying a factor I.
fn split_imag(g : Expr) -> (Expr, Expr) {
  let terms = match g {
    Add(ts) => ts
    _ => [g]
  }
  let re : Array[Expr] = []
  let im : Array[Expr] = []
  for t in terms {
    let fs = match t {
      Mul(fs) => fs
      _ => [t]
    }
    match fs.search(@expr.imag) {
      Some(i) => {
        let rest = fs.copy()
        rest.remove(i) |> ignore
        im.push(@expr.mul(rest))
      }
      None => re.push(t)
    }
  }
  (@expr.add(re), @expr.add(im))
}

///|
/// Converts sums of complex exponentials back into sin/cos (symbols are
/// assumed real).
pub fn exp_to_trig(e : Expr) -> Expr {
  let e = @poly.expand(e)
  let terms = match e {
    Add(ts) => ts
    _ => [e]
  }
  // Group by (real exponent, |imaginary exponent|).
  let others : Array[Expr] = []
  let groups : Array[(Expr, Expr, Array[Expr], Array[Expr])] = []
  for t in terms {
    let fs = match t {
      Mul(fs) => fs
      _ => [t]
    }
    let mut found = -1
    for i, f in fs {
      if f is Pow(Const("E"), _) {
        found = i
        break
      }
    }
    if found < 0 {
      others.push(t)
      continue
    }
    guard fs[found] is Pow(_, g) else { continue }
    let (re, im) = split_imag(g)
    if im.is_zero() {
      others.push(t)
      continue
    }
    let rest = fs.copy()
    rest.remove(found) |> ignore
    let coef = @expr.mul(rest)
    // Normalize the sign of the imaginary part.
    let (key_im, positive) = if im.is_negative_term() {
      (@expr.neg(im), false)
    } else {
      (im, true)
    }
    let mut idx = -1
    for i, gr in groups {
      if gr.0 == re && gr.1 == key_im {
        idx = i
        break
      }
    }
    if idx < 0 {
      groups.push((re, key_im, [], []))
      idx = groups.length() - 1
    }
    if positive {
      groups[idx].2.push(coef)
    } else {
      groups[idx].3.push(coef)
    }
  }
  // c1 e^{i t} + c2 e^{-i t} = (c1 + c2) cos t + i (c1 - c2) sin t
  let out = others
  for gr in groups {
    let (re, im, pos, negs) = gr
    let c1 = @expr.add(pos)
    let c2 = @expr.add(negs)
    let cpart = @poly.cancel(@poly.expand(@expr.add([c1, c2])))
    let spart = @poly.cancel(
      @poly.expand(@expr.mul([@expr.imag, @expr.sub(c1, c2)])),
    )
    let scale = @expr.exp(re)
    out.push(@expr.mul([cpart, @expr.cos(im), scale]))
    out.push(@expr.mul([spart, @expr.sin(im), scale]))
  }
  @expr.add(out)
}

///|
/// Replaces even powers of f(u) using f(u)^2 = repl(u).
fn replace_squares(e : Expr, fname : String, repl : (Expr) -> Expr) -> Expr {
  @expr.transform(e, fn(t) {
    match t {
      Pow(Fn(f, [u]), Num(q)) if f == fname && q.is_integer() && !q.is_neg() =>
        match q.to_int() {
          Some(k) if k >= 2 => {
            let sq = repl(u)
            let base = @expr.pow(sq, ex_int(k / 2))
            if k % 2 == 1 {
              @expr.mul([base, Fn(f, [u])])
            } else {
              base
            }
          }
          _ => t
        }
      _ => t
    }
  })
}

///|
/// Trigonometric simplification based on the Pythagorean identities.
pub fn trigsimp(e : Expr) -> Expr {
  let candidates : Array[Expr] = [e]
  let ce = @poly.cancel(e)
  candidates.push(ce)
  if @expr.has_fn(e, "cos") || @expr.has_fn(e, "sin") {
    let a = replace_squares(e, "cos", u => {
      @expr.sub(@expr.one, @expr.pow(@expr.sin(u), ex_int(2)))
    })
    candidates.push(@poly.cancel(@poly.expand(a)))
    let b = replace_squares(e, "sin", u => {
      @expr.sub(@expr.one, @expr.pow(@expr.cos(u), ex_int(2)))
    })
    candidates.push(@poly.cancel(@poly.expand(b)))
  }
  if @expr.has_fn(e, "tan") ||
    @expr.has_fn(e, "sec") ||
    @expr.has_fn(e, "cot") ||
    @expr.has_fn(e, "csc") {
    let r = @expr.transform(e, fn(t) {
      match t {
        Fn("tan", [u]) => @expr.div(@expr.sin(u), @expr.cos(u))
        Fn("cot", [u]) => @expr.div(@expr.cos(u), @expr.sin(u))
        Fn("sec", [u]) => @expr.div(@expr.one, @expr.cos(u))
        Fn("csc", [u]) => @expr.div(@expr.one, @expr.sin(u))
        _ => t
      }
    })
    if r != e {
      candidates.push(trigsimp(r))
    }
  }
  if @expr.has_fn(e, "cosh") || @expr.has_fn(e, "sinh") {
    let a = replace_squares(e, "cosh", u => {
      @expr.add([@expr.one, @expr.pow(@expr.func("sinh", [u]), ex_int(2))])
    })
    candidates.push(@poly.cancel(@poly.expand(a)))
  }
  pick_simplest(candidates)
}

///|
fn pick_simplest(cs : Array[Expr]) -> Expr {
  let mut best = cs[0]
  let mut best_c = @expr.complexity(best)
  for c in cs {
    let k = @expr.complexity(c)
    if k < best_c {
      best = c
      best_c = k
    }
  }
  best
}

///|
/// Combines powers and exponentials: exp(a)*exp(b) is already automatic,
/// this also rewrites exp(n*log(x)) and log sums.
pub fn powsimp(e : Expr) -> Expr {
  @expr.transform(e, fn(t) {
    match t {
      Pow(Const("E"), g) => {
        let (c, rest) = g.split_coef()
        match (c, rest) {
          (Q(r), Fn("log", [x])) if r.is_integer() => @expr.pow(x, Num(r))
          _ => t
        }
      }
      _ => t
    }
  })
}

///|
/// Expands logarithms of products and powers. The rules hold when the
/// arguments are positive: `positive` says which are, and by default every
/// argument is taken to be (the documented behaviour of expand_log). The
/// derivation checker passes a test that consults its assumptions.
pub fn expand_log(e : Expr, positive~ : (Expr) -> Bool = _ => true) -> Expr {
  @expr.transform(e, fn(t) {
    match t {
      Fn("log", [Mul(fs)]) if fs.iter().all(f => positive(f)) =>
        @expr.add(fs.map(f => expand_log(@expr.log(f), positive~)))
      Fn("log", [Pow(b, n)]) if positive(b) =>
        @expr.mul([n, expand_log(@expr.log(b), positive~)])
      Fn("log", [Num(r)]) if r.is_integer() && !r.is_neg() => {
        let (fs, complete) = r.num().factor()
        if !complete || fs.length() == 0 {
          t
        } else if fs.length() == 1 && fs[0].1 == 1 {
          t
        } else {
          @expr.add(
            fs.map(pk => {
              @expr.mul([ex_int(pk.1), Fn("log", [Expr::integer(pk.0)])])
            }),
          )
        }
      }
      _ => t
    }
  })
}

///|
/// Collects sums of logarithms into a single logarithm. As with expand_log,
/// this holds for positive arguments: `positive` says which are, and by
/// default all are.
pub fn logcombine(e : Expr, positive~ : (Expr) -> Bool = _ => true) -> Expr {
  @expr.transform(e, fn(t) {
    match t {
      Add(ts) => {
        let logs : Array[Expr] = []
        let rest : Array[Expr] = []
        for x in ts {
          let (c, r) = x.split_coef()
          match (c, r) {
            (Q(q), Fn("log", [arg])) if positive(arg) =>
              logs.push(@expr.pow(arg, Num(q)))
            _ => rest.push(x)
          }
        }
        if logs.length() >= 2 {
          rest.push(@expr.log(@expr.mul(logs)))
          @expr.add(rest)
        } else {
          t
        }
      }
      _ => t
    }
  })
}

///|
/// Expands trigonometric functions of sums and integer multiples.
pub fn expand_trig(e : Expr) -> Expr {
  let r = @expr.transform(e, fn(t) {
    match t {
      Fn("sin", [Add(ts)]) => {
        let a = ts[0]
        let b = @expr.add(ts[1:].to_owned())
        @expr.add([
          @expr.mul([expand_trig(@expr.sin(a)), expand_trig(@expr.cos(b))]),
          @expr.mul([expand_trig(@expr.cos(a)), expand_trig(@expr.sin(b))]),
        ])
      }
      Fn("cos", [Add(ts)]) => {
        let a = ts[0]
        let b = @expr.add(ts[1:].to_owned())
        @expr.sub(
          @expr.mul([expand_trig(@expr.cos(a)), expand_trig(@expr.cos(b))]),
          @expr.mul([expand_trig(@expr.sin(a)), expand_trig(@expr.sin(b))]),
        )
      }
      Fn("sin" | "cos" as f, [Mul([Num(q), u])]) if q.is_integer() &&
        !q.is_neg() =>
        match q.to_int() {
          Some(k) if k >= 2 && k <= 12 => {
            // Split k*u = u + (k-1)*u.
            let rest = @expr.mul([ex_int(k - 1), u])
            let s = @expr.add([
              @expr.mul([@expr.sin(u), expand_trig(@expr.cos(rest))]),
              @expr.mul([@expr.cos(u), expand_trig(@expr.sin(rest))]),
            ])
            let c = @expr.sub(
              @expr.mul([@expr.cos(u), expand_trig(@expr.cos(rest))]),
              @expr.mul([@expr.sin(u), expand_trig(@expr.sin(rest))]),
            )
            if f == "sin" {
              s
            } else {
              c
            }
          }
          _ => t
        }
      _ => t
    }
  })
  @poly.expand(r)
}

///|
/// General-purpose simplification: tries several strategies and keeps the
/// result with the lowest complexity.
pub fn simplify(e : Expr) -> Expr {
  match e {
    List(xs) => return List(xs.map(simplify))
    Rel(op, a, b) => return Rel(op, simplify(a), simplify(b))
    _ => ()
  }
  // Simplify function arguments first.
  let e = simplify_args(e)
  let candidates : Array[Expr] = [e]
  let c = @poly.cancel(e)
  candidates.push(c)
  let f = @poly.factor(c)
  candidates.push(f)
  candidates.push(@poly.expand(e))
  candidates.push(powsimp(c))
  if @expr.has_fn(e, "sin") ||
    @expr.has_fn(e, "cos") ||
    @expr.has_fn(e, "tan") ||
    @expr.has_fn(e, "sinh") ||
    @expr.has_fn(e, "cosh") {
    let t = trigsimp(c)
    candidates.push(t)
    candidates.push(@poly.factor(t))
    // Exponential round-trip collapses many identities.
    if @expr.size(e) < 60 {
      let rt = exp_to_trig(trig_to_exp(e))
      candidates.push(@poly.cancel(rt))
    }
  }
  if @expr.has_fn(e, "log") {
    candidates.push(logcombine(c))
  }
  pick_simplest(candidates)
}

///|
fn simplify_args(e : Expr) -> Expr {
  match e {
    Fn(name, args) => @expr.func(name, args.map(simplify))
    _ => @expr.map_children(e, simplify_args)
  }
}
