// Checking one step of a derivation.
//
// A step `a = b` holds when d = a - b is zero wherever both sides are
// defined. The checker tries, from strongest to weakest:
//
//   1. certificates: inert calculus forms are checked by reversing them
//      (an antiderivative by differentiating it, a sum by telescoping);
//   2. the canonical form together(expand(d)), exact for rational
//      functions;
//   3. rewrites that are always valid (trigonometric identities, the
//      exponential form of sin and cos) and the conditional rewrites the
//      assumptions allow;
//   4. evaluation at sample points with 120 digits.
//
// A proof from stage 3 is also checked numerically, so that a rewrite that
// silently assumed something cannot turn a wrong step into a proved one.

///|
#derive(Eq, Debug)
pub(all) enum Verdict {
  Proved
  Plausible
  Wrong
  Unknown
}

///|
pub fn Verdict::name(self : Verdict) -> String {
  match self {
    Proved => "proved"
    Plausible => "plausible"
    Wrong => "wrong"
    Unknown => "unknown"
  }
}

///|
/// A hint written after `by` on a step.
pub(all) enum Hint {
  /// by expand, by factor, by trigsimp, …
  Method(String)
  /// by parts(u = x): integration by parts with this u.
  Parts(Expr)
  /// by subs(u = g): the step changes variables, u standing for g.
  Substitution(String, Expr)
  /// by r: an earlier derivation, with its equation and side conditions.
  Fact(String, Expr, Array[Expr])
}

///|
/// The outcome of checking one step.
pub(all) struct StepResult {
  verdict : Verdict
  /// How the verdict was reached: "expand", "d/dx", "numeric", …
  how : String
  /// Sample points at which the difference vanished.
  points : Int32
  /// For a wrong step: a point where the sides differ, and their values.
  at : Array[(String, Expr)]
  left : Expr?
  right : Expr?
  /// The simplest form found of the difference of the two sides.
  diff : Expr?
  /// Side conditions: where the step holds, such as x - 1 != 0.
  conditions : Array[Expr]
  /// The assumptions the verdict relied on.
  used : Array[Expr]
  /// For a wrong step: conditions under which it would hold.
  suggest : Array[Expr]
  /// Why the verdict is unknown, or a note on how it was reached.
  reason : String
}

///|
fn result(verdict : Verdict, how : String) -> StepResult {
  {
    verdict,
    how,
    points: 0,
    at: [],
    left: None,
    right: None,
    diff: None,
    conditions: [],
    used: [],
    suggest: [],
    reason: "",
  }
}

///|
fn with_reason(r : StepResult, reason : String) -> StepResult {
  { ..r, reason, }
}

///|
/// Checks the step `a rel b` under the assumptions. `rel` is one of
/// =, <, <=, >, >= and <=> (between two equations).
pub fn check_step(
  rel : String,
  a : Expr,
  b : Expr,
  hint : Hint?,
  assumptions : Assumptions,
) -> StepResult {
  let assumptions = assumptions.copy()
  let r = match rel {
    "=" => check_equal(a, b, hint, assumptions)
    "<" | "<=" | ">" | ">=" => check_order(rel, a, b, assumptions)
    "<=>" => check_equivalent(a, b, assumptions)
    _ => with_reason(result(Unknown, ""), "unknown relation \{rel}")
  }
  let r = if rel == "=" {
    let conds = r.conditions.copy()
    for c in side_conditions(a, b, assumptions) {
      if !conds.contains(c) {
        conds.push(c)
      }
    }
    if r.verdict == Proved || r.verdict == Plausible {
      for c in domain_conditions(a, b, assumptions) {
        if !conds.contains(c) {
          conds.push(c)
        }
      }
    }
    { ..r, conditions: conds, }
  } else {
    r
  }
  let r = if r.verdict == Wrong {
    { ..r, suggest: suggestions(rel, a, b, hint, assumptions), }
  } else {
    r
  }
  let used = assumptions.facts_about(assumptions.used)
  { ..r, used, }
}

// ---------------------------------------------------------------------
// Equality

///|
fn check_equal(
  a : Expr,
  b : Expr,
  hint : Hint?,
  ctx : Assumptions,
) -> StepResult {
  let mut a = a
  let mut b = b
  let mut extra_conditions : Array[Expr] = []
  match hint {
    Some(Fact(name, Rel("=", l, r), conds)) => {
      // The step rewrites with an earlier result, in either direction.
      for dir in [(l, r), (r, l)] {
        let d = @expr.sub(
          rewrite_with(a, dir.0, dir.1),
          rewrite_with(b, dir.0, dir.1),
        )
        let z = zero_test(d, ctx, Some("by " + name), true)
        if z.verdict == Proved || z.verdict == Plausible {
          return { ..z, conditions: conds, }
        }
      }
      // Otherwise the fact eliminates a variable it is linear in: solved
      // for it, and substituted on both sides.
      match eliminate_with(a, b, l, r, ctx, name) {
        Some(z) => return { ..z, conditions: conds + z.conditions }
        None => ()
      }
      extra_conditions = conds
    }
    Some(Substitution(u, g)) => {
      a = substitute_var(a, u, g)
      b = substitute_var(b, u, g)
    }
    _ => ()
  }
  let label = match hint {
    Some(Method(m)) => Some(m)
    Some(Parts(_)) => Some("by parts")
    Some(Substitution(u, _)) => Some("substitution \{u}")
    _ => None
  }
  let d = @expr.sub(a, b)
  // The operation named by the hint, applied first.
  match hint {
    Some(Method(m)) =>
      match apply_method(m, d, ctx) {
        Some(e) if e.is_zero() => {
          let r = result(Proved, m)
          if safe_method(m) || numeric_confirms(d, a, b, ctx) {
            return r
          }
        }
        _ => ()
      }
    _ => ()
  }
  let z = zero_test_sides(d, a, b, ctx, label)
  if extra_conditions.is_empty() {
    z
  } else {
    { ..z, conditions: extra_conditions, }
  }
}

///|
/// Replaces `l` by `r` in `e`, as a subexpression or, for a sum, as part
/// of one.
fn rewrite_with(e : Expr, l : Expr, r : Expr) -> Expr {
  @expr.subs(e, l, r)
}

///|
/// Whether a = b follows from the equation l = r by solving it for a
/// variable it is linear in, v = -c0/c1, and substituting that on both
/// sides. Dividing by c1 adds the condition c1 != 0.
fn eliminate_with(
  a : Expr,
  b : Expr,
  l : Expr,
  r : Expr,
  ctx : Assumptions,
  name : String,
) -> StepResult? {
  let e = @expr.sub(l, r)
  let in_step = step_symbols(Expr::List([a, b]))
  // The variables e is linear in, those with a numeric coefficient first.
  let cands : Array[(String, Expr, Expr)] = []
  for v in step_symbols(e) {
    guard in_step.contains(v) && !has_inert(e) else { continue }
    guard @poly.coeffs_in(e, Sym(v)) is Some([c0, c1]) else { continue }
    if c1.is_zero() || @expr.free_symbols(c1).contains(v) {
      continue
    }
    cands.push((v, c0, c1))
  }
  cands.sort_by_key(t => if t.2.is_number() { 0 } else { 1 })
  for t in cands {
    let (v, c0, c1) = t
    let value = @expr.neg(@expr.div(c0, c1))
    let m : Map[String, Expr] = Map([(v, value)])
    let sa = @expr.subs_map(a, m)
    let sb = @expr.subs_map(b, m)
    let z = zero_test_sides(@expr.sub(sa, sb), sa, sb, ctx, Some("by " + name))
    if z.verdict == Proved {
      let conditions = if c1.is_number() ||
        (ctx.sign_of(c1) is (Pos | Neg | NonZero)) {
        []
      } else {
        [Expr::Rel("!=", c1, @expr.zero)]
      }
      return Some({ ..z, conditions, })
    }
  }
  None
}

///|
/// The operations a `by` hint may name, applied to an expression.
fn apply_method(m : String, d : Expr, ctx : Assumptions) -> Expr? {
  let positive = fn(e : Expr) { ctx.sign_of(e) == Pos }
  match m {
    "expand" => Some(@poly.expand(d))
    "factor" => Some(@poly.factor(d))
    "cancel" => Some(@poly.cancel(d))
    "together" => Some(@poly.together(d))
    "apart" => Some(@poly.expand(@poly.together(d)))
    "simplify" => Some(@calc.simplify(d))
    "trigsimp" => Some(@calc.trigsimp(@poly.cancel(d)))
    "expand_trig" | "trigexpand" => Some(@calc.expand_trig(d))
    "powsimp" => Some(@calc.powsimp(d))
    "expand_log" | "logexpand" =>
      Some(@poly.expand(@calc.expand_log(ctx.rewrite(d), positive~)))
    "logcombine" => Some(@calc.logcombine(ctx.rewrite(d), positive~))
    "assumptions" => Some(canonical(ctx.rewrite(d)))
    _ => None
  }
}

///|
/// Whether a how's rewrites hold everywhere (or only under conditions
/// the assumptions establish), so that its proof needs no numeric check.
fn safe_method(m : String) -> Bool {
  m is ("expand" | "factor" | "cancel" | "together" | "apart")
}

///|
fn canonical(e : Expr) -> Expr {
  @poly.together(@poly.expand(e))
}

///|
/// Inert calculus forms in an expression.
fn has_inert(e : Expr) -> Bool {
  @expr.has_fn(e, "Integral") ||
  @expr.has_fn(e, "Sum") ||
  @expr.has_fn(e, "Limit") ||
  @expr.has_fn(e, "Derivative") ||
  @expr.has_fn(e, "Product")
}

///|
/// The variables of the indefinite integrals in an expression.
fn indefinite_vars(e : Expr) -> Array[String] {
  let out : Array[String] = []
  for t in @expr.collect(e, t => t is Fn("Integral", [_, Sym(_)])) {
    if t is Fn("Integral", [_, Sym(x)]) && !out.contains(x) {
      out.push(x)
    }
  }
  out
}

///|
/// The free symbols of an expression, counting the variable of an
/// indefinite integral, which the integral depends on.
pub fn step_symbols(e : Expr) -> Array[String] {
  let out = @expr.free_symbols(e)
  for x in indefinite_vars(e) {
    if !out.contains(x) {
      out.push(x)
    }
  }
  out.sort()
  out
}

///|
/// Whether d is zero, when d = a - b and the sides are known (to show
/// their values at a counterexample).
fn zero_test_sides(
  d : Expr,
  a : Expr,
  b : Expr,
  ctx : Assumptions,
  label : String?,
) -> StepResult {
  // Indefinite integrals are equal up to a constant: compare derivatives.
  let ivars = indefinite_vars(d)
  if ivars.length() == 1 {
    let x = ivars[0]
    let dd = @calc.diff(d, x)
    let z = zero_test_sides(dd, @calc.diff(a, x), @calc.diff(b, x), ctx, None)
    let how = match label {
      Some(l) => "\{l} · d/d\{x}"
      None => "d/d\{x}, up to a constant"
    }
    return match z.verdict {
      Proved | Plausible => { ..z, how, }
      Wrong =>
        {
          ..z,
          how,
          reason: "the derivatives in \{x} differ, so the sides differ by more than a constant",
        }
      Unknown => z
    }
  }
  if ivars.length() > 1 {
    return with_reason(
      result(Unknown, ""),
      "indefinite integrals in several variables",
    )
  }
  // Other inert forms: evaluated, with a certificate where there is one.
  if has_inert(d) {
    // Equal inert forms on both sides may cancel without evaluating.
    if canonical(d).is_zero() {
      return result(Proved, label.unwrap_or("algebra"))
    }
    // A sum against a closed form: telescoping proves it, even when the
    // CAS finds no closed form itself.
    for pair in [(a, b), (b, a)] {
      if pair.0 is Fn("Sum", [f, Sym(k), lo, hi]) &&
        !has_inert(pair.1) &&
        telescopes(pair.1, f, k, lo, hi, ctx) {
        return result(Proved, label.unwrap_or("telescoping"))
      }
    }
    let (ra, ca, ma) = release(a, ctx)
    let (rb, cb, mb) = release(b, ctx)
    let rd = @expr.sub(ra, rb)
    // What could not be evaluated stays inert: compared as it is.
    let z = if has_inert(rd) {
      zero_test_full(rd, ra, rb, ctx, label)
    } else {
      zero_test_sides(rd, ra, rb, ctx, label)
    }
    let methods = (ma + mb).filter(m => m != "")
    let note = if methods.is_empty() { "" } else { methods.join(", ") }
    if !(ca && cb) && z.verdict == Proved {
      return {
        ..z,
        verdict: Plausible,
        how: if note == "" {
          "computed"
        } else {
          note
        },
        reason: "computed by the CAS, with no certificate",
      }
    }
    return if note == "" { z } else { { ..z, how: note + " · " + z.how, } }
  }
  zero_test_full(d, a, b, ctx, label)
}

///|
/// zero_test for a difference whose sides are not at hand.
fn zero_test(
  d : Expr,
  ctx : Assumptions,
  label : String?,
  _sides : Bool,
) -> StepResult {
  zero_test_sides(d, d, @expr.zero, ctx, label)
}

///|
/// Whether an expression is a rational function of its symbols with
/// rational coefficients, for which the canonical form decides equality.
fn is_rational_function(e : Expr) -> Bool {
  match e {
    Num(_) | Sym(_) => true
    Add(ts) | Mul(ts) => ts.iter().all(is_rational_function)
    Pow(b, Num(q)) => q.is_integer() && is_rational_function(b)
    _ => false
  }
}

///|
fn zero_test_full(
  d : Expr,
  a : Expr,
  b : Expr,
  ctx : Assumptions,
  label : String?,
) -> StepResult {
  if d.is_zero() {
    return result(Proved, label.unwrap_or("algebra"))
  }
  // Stage 2: the canonical form.
  let c = canonical(d)
  if c.is_zero() {
    return result(Proved, label.unwrap_or("algebra"))
  }
  if is_rational_function(d) {
    // Decided: the step is wrong. Find a point that shows it.
    let n = numeric(d, a, b, ctx)
    return if n.verdict == Wrong {
      { ..n, diff: Some(nicer(c)), }
    } else {
      {
        ..result(Wrong, "algebra"),
        diff: Some(nicer(c)),
        reason: "the sides differ by " + @expr.to_text(nicer(c)),
      }
    }
  }
  // Stage 3: rewrites.
  let positive = fn(e : Expr) { ctx.sign_of(e) == Pos }
  let candidates : Array[(String, () -> Expr)] = [
    ("trigsimp", () => @calc.trigsimp(c)),
    ("exponential form", () => canonical(@calc.trig_to_exp(d))),
    ("powsimp", () => canonical(@calc.powsimp(d))),
    ("expand_trig", () => canonical(@calc.expand_trig(d))),
    (
      "exponential form",
      () => canonical(@calc.trig_to_exp(@calc.expand_trig(d))),
    ),
  ]
  if !ctx.is_empty() || @expr.has_fn(d, "log") || @expr.has_fn(d, "abs") {
    candidates.push(("using assumptions", () => canonical(ctx.rewrite(d))))
    candidates.push(
      ("using assumptions", () => canonical(@calc.trig_to_exp(ctx.rewrite(d)))),
    )
    candidates.push(
      (
        "using assumptions",
        () => canonical(@calc.expand_log(ctx.rewrite(d), positive~)),
      ),
    )
  }
  let mut simplest = c
  let mark = ctx.used.length()
  for cand in candidates {
    let before = ctx.used.length()
    let r = (cand.1)()
    if r.is_zero() {
      // Confirm numerically: a rewrite that assumed too much is caught.
      let n = numeric(d, a, b, ctx)
      if n.verdict == Wrong {
        return {
          ..n,
          reason: "a rewrite (\{cand.0}) suggested the sides are equal, but they differ at this point",
        }
      }
      let how = match label {
        Some(l) => l
        None => cand.0
      }
      return result(Proved, how)
    }
    // Keep only the symbols consulted by a rewrite that proved the step.
    while ctx.used.length() > before {
      ctx.used.pop() |> ignore
    }
    if @expr.complexity(r) < @expr.complexity(simplest) {
      simplest = r
    }
  }
  while ctx.used.length() > mark {
    ctx.used.pop() |> ignore
  }
  // Stage 4: numeric.
  let n = numeric(d, a, b, ctx)
  match n.verdict {
    Wrong => { ..n, diff: Some(nicer(simplest)), }
    _ => n
  }
}

///|
/// A difference as shown: factored when that is simpler.
fn nicer(e : Expr) -> Expr {
  let f = @poly.factor(e)
  if @expr.complexity(f) < @expr.complexity(e) {
    f
  } else {
    e
  }
}

///|
/// Whether numeric evaluation finds no point where the sides differ.
fn numeric_confirms(d : Expr, a : Expr, b : Expr, ctx : Assumptions) -> Bool {
  numeric(d, a, b, ctx).verdict != Wrong
}

///|
/// The fewest points of agreement for a plausible step.
let min_points = 3

///|
/// Stage 4: d evaluated at sample points.
fn numeric(d : Expr, a : Expr, b : Expr, ctx : Assumptions) -> StepResult {
  let vars = step_symbols(Expr::List([d, a, b]))
  let complex = vars.iter().any(x => ctx.is_complex(x))
  let points = sample_points_for(ctx, vars, max_candidates)
  if points.is_empty() {
    return with_reason(
      result(Unknown, "numeric"),
      "no value satisfies the assumptions",
    )
  }
  let mut good = 0
  let mut unevaluable = false
  for m in points {
    let ev = fn(e : Expr) { evaluate(@expr.subs_map(e, m), complex) }
    let dv = ev(d)
    if dv is Opaque {
      unevaluable = true
      break
    }
    match vanishes(dv, ev(a), ev(b)) {
      None => continue
      Some(true) => {
        good += 1
        if good >= sample_points {
          break
        }
      }
      Some(false) => {
        let at : Array[(String, Expr)] = vars.map(x => (x, m.get(x).unwrap()))
        return {
          ..result(Wrong, "numeric"),
          at,
          left: Some(shown_value(a, m)),
          right: Some(shown_value(b, m)),
        }
      }
    }
  }
  if unevaluable {
    return with_reason(
      result(Unknown, "numeric"),
      "cannot evaluate it numerically",
    )
  }
  if good == 0 {
    return with_reason(
      result(Unknown, "numeric"),
      "undefined at every sample point",
    )
  }
  // Agreement at one or two points, where the sides are defined, says
  // little.
  if good < min_points {
    return {
      ..with_reason(
        result(Unknown, "numeric"),
        "defined at only \{good} sample \{if good == 1 { "point" } else { "points" }}",
      ),
      points: good,
    }
  }
  { ..result(Plausible, "numeric"), points: good, }
}

// ---------------------------------------------------------------------
// Certificates for inert forms

///|
/// Evaluates the inert forms in an expression. Returns the value, whether
/// every form had a certificate, and the methods used.
fn release(e : Expr, ctx : Assumptions) -> (Expr, Bool, Array[String]) {
  let mut certified = true
  let methods : Array[String] = []
  let note = fn(m : String) { if !methods.contains(m) { methods.push(m) } }
  let r = @expr.transform(e, fn(t) {
    match t {
      Fn("Derivative", [f, Sym(x)]) => @calc.diff(f, x)
      Fn("Derivative", [f, Sym(x), Num(n)]) if n.to_int() is Some(k) =>
        @calc.diff_n(f, x, k)
      Fn("Integral", [f, Sym(x), lo, hi]) =>
        match certified_antiderivative(f, x, ctx) {
          Some(big_f) =>
            match definite_from(big_f, f, x, lo, hi) {
              Some(v) => {
                note("antiderivative")
                v
              }
              None => {
                certified = false
                @calc.integrate_definite(f, x, lo, hi)
              }
            }
          None => {
            certified = false
            @calc.integrate_definite(f, x, lo, hi)
          }
        }
      Fn("Sum", [f, Sym(k), lo, hi]) => {
        let s = @calc.summation(f, k, lo, hi)
        if !telescopes(s, f, k, lo, hi, ctx) {
          certified = false
        } else {
          note("telescoping")
        }
        s
      }
      Fn("Limit", [f, Sym(x), p]) => {
        certified = false
        @calc.limit(f, x, p)
      }
      Fn("Product", [f, Sym(k), lo, hi]) => {
        certified = false
        Fn("product", [f, Sym(k), lo, hi])
      }
      _ => t
    }
  })
  (r, certified, methods)
}

///|
/// An antiderivative of f whose derivative is checked to be f.
fn certified_antiderivative(f : Expr, x : String, ctx : Assumptions) -> Expr? {
  let big_f = @calc.integrate(f, x)
  if @expr.has_fn(big_f, "Integral") {
    return None
  }
  let d = @expr.sub(@calc.diff(big_f, x), f)
  let z = zero_test_sides(d, d, @expr.zero, ctx, None)
  if z.verdict == Proved {
    Some(big_f)
  } else {
    None
  }
}

///|
/// F(hi) - F(lo), with limits at infinite ends, when the interval holds
/// no pole of f: checked by comparing with numeric integration when the
/// ends are numbers.
fn definite_from(
  big_f : Expr,
  f : Expr,
  x : String,
  lo : Expr,
  hi : Expr,
) -> Expr? {
  let at = fn(p : Expr, dir : String) -> Expr {
    if p.is_infinite() {
      @calc.limit(big_f, x, p, dir~)
    } else {
      @expr.subs_map(big_f, Map([(x, p)]))
    }
  }
  let v = @expr.sub(at(hi, "-"), at(lo, "+"))
  if undefined_value(v) || has_inert(v) {
    return None
  }
  // Numeric cross-check, which also catches a pole inside the interval.
  let others = @expr.free_symbols(f).filter(s => s != x)
  if others.is_empty() &&
    @expr.free_symbols(lo).is_empty() &&
    @expr.free_symbols(hi).is_empty() {
    let n = @calc.nintegrate(f, x, lo, hi)
    match @expr.to_double(@expr.evalf(v)) {
      Some(w) =>
        if n.is_nan() || (n - w).abs() > 1.0e-6 * (1.0 + w.abs()) {
          return None
        }
      None => return None
    }
  }
  Some(v)
}

///|
/// Whether S(hi) = sum of f(k) for k from lo to hi is shown by
/// telescoping: S(n) - S(n - 1) = f(n) and S at the first index is f(lo).
fn telescopes(
  s : Expr,
  f : Expr,
  k : String,
  lo : Expr,
  hi : Expr,
  ctx : Assumptions,
) -> Bool {
  guard hi is Sym(n) && !has_inert(s) else { return false }
  let s_at = fn(v : Expr) { @expr.subs_map(s, Map([(n, v)])) }
  let f_at = fn(v : Expr) { @expr.subs_map(f, Map([(k, v)])) }
  let step = @expr.sub(
    @expr.sub(s_at(Sym(n)), s_at(@expr.sub(Sym(n), @expr.one))),
    f_at(Sym(n)),
  )
  let base = @expr.sub(s_at(lo), f_at(lo))
  let ok = fn(e : Expr) {
    zero_test_sides(e, e, @expr.zero, ctx, None).verdict == Proved
  }
  ok(step) && ok(base)
}

///|
/// Rewrites an expression written in u, where u stands for g (a function
/// of one variable x), back in terms of x. An integral in u becomes one in
/// x, with du = g'(x) dx.
pub fn substitute_var(e : Expr, u : String, g : Expr) -> Expr {
  let xs = @expr.free_symbols(g)
  let r = @expr.transform(e, fn(t) {
    match t {
      Fn("Integral", [h, Sym(v)]) if v == u && xs.length() == 1 => {
        let x = xs[0]
        Fn("Integral", [
          @expr.mul([@expr.subs_map(h, Map([(u, g)])), @calc.diff(g, x)]),
          Sym(x),
        ])
      }
      _ => t
    }
  })
  @expr.subs_map(r, Map([(u, g)]))
}

// ---------------------------------------------------------------------
// Inequalities

///|
/// Checks `a rel b` for rel among <, <=, >, >=.
fn check_order(
  rel : String,
  a : Expr,
  b : Expr,
  ctx : Assumptions,
) -> StepResult {
  // g >= 0 (or > 0) is what has to hold.
  let g = if rel is ("<" | "<=") { @expr.sub(b, a) } else { @expr.sub(a, b) }
  let strict = rel is ("<" | ">")
  let forms = [g, canonical(g), @poly.factor(canonical(g))]
  let rewritten = ctx.rewrite(g)
  forms.push(canonical(rewritten))
  forms.push(@poly.factor(canonical(rewritten)))
  forms.push(@calc.trigsimp(canonical(g)))
  for f in forms {
    let s = ctx.sign_of(f)
    if s == Pos || (!strict && s.nonneg()) {
      return result(Proved, "sign")
    }
    if s == Neg || (strict && s == Zero) || (s == NonPos && strict) {
      // Never true; a sample point shows it.
      break
    }
  }
  // Numeric.
  let vars = step_symbols(Expr::List([g, a, b]))
  if vars.iter().any(x => ctx.is_complex(x)) {
    return with_reason(
      result(Unknown, ""),
      "an inequality between complex values",
    )
  }
  let points = sample_points_for(ctx, vars, max_candidates)
  let mut good = 0
  for m in points {
    let gv = evaluate(@expr.subs_map(g, m), false)
    let av = evaluate(@expr.subs_map(a, m), false)
    let bv = evaluate(@expr.subs_map(b, m), false)
    let zero = vanishes(gv, av, bv)
    let bad = match (gv, zero) {
      (_, None) => continue
      (_, Some(true)) => strict
      (Real(s, _), Some(false)) => s < 0
      (Approx(_, _), Some(false)) =>
        match @expr.to_double(@expr.evalf(@expr.subs_map(g, m))) {
          Some(x) => x < 0.0
          None => continue
        }
      _ => continue
    }
    if bad {
      let at : Array[(String, Expr)] = vars.map(x => (x, m.get(x).unwrap()))
      return {
        ..result(Wrong, "numeric"),
        at,
        left: Some(shown_value(a, m)),
        right: Some(shown_value(b, m)),
      }
    }
    good += 1
    if good >= sample_points {
      break
    }
  }
  if good == 0 {
    return with_reason(
      result(Unknown, "numeric"),
      "cannot evaluate it at any sample point",
    )
  }
  { ..result(Plausible, "numeric"), points: good, }
}

// ---------------------------------------------------------------------
// Equations

///|
/// An equation, or a disjunction of equations, as one expression that
/// vanishes exactly on its solutions.
fn as_zero_form(e : Expr) -> Expr? {
  match e {
    Rel("=", l, r) => Some(@expr.sub(l, r))
    Fn("or", parts) => {
      let fs : Array[Expr] = []
      for p in parts {
        match as_zero_form(p) {
          Some(f) => fs.push(f)
          None => return None
        }
      }
      Some(@expr.mul(fs))
    }
    _ => None
  }
}

///|
/// The distinct irreducible factors of a polynomial, up to sign and
/// constant factors.
fn factor_set(p : Expr) -> Array[Expr]? {
  let (num, _) = canonical(p).numer_denom()
  match @poly.factor_list(num) {
    Some((_, fs)) => {
      let out : Array[Expr] = []
      for f in fs {
        let g = f.0
        if !g.is_number() &&
          !out.iter().any(h => h == g || canonical(@expr.add([h, g])).is_zero()) {
          out.push(g)
        }
      }
      Some(out)
    }
    None => None
  }
}

///|
/// Checks that two equations have the same solutions.
fn check_equivalent(a : Expr, b : Expr, ctx : Assumptions) -> StepResult {
  guard as_zero_form(a) is Some(p) && as_zero_form(b) is Some(q) else {
    return with_reason(
      result(Unknown, ""),
      "<=> compares equations, such as x^2 = 1 <=> x = 1 or x = -1",
    )
  }
  if canonical(@expr.sub(p, q)).is_zero() ||
    canonical(@expr.add([p, q])).is_zero() {
    return result(Proved, "algebra")
  }
  // The same equation up to a nonzero constant factor.
  let ratio = @poly.cancel(@expr.div(p, q))
  if ratio.is_number() && !ratio.is_zero() {
    return result(Proved, "algebra")
  }
  // A factor that is never zero, such as a with a != 0 assumed, or
  // x^2 + 1: multiplying by it keeps the solutions.
  if !has_inert(ratio) &&
    (ctx.sign_of(ratio) is (Pos | Neg | NonZero)) &&
    (ctx.sign_of(@expr.div(@expr.one, ratio)) is (Pos | Neg | NonZero)) {
    return result(Proved, "nonzero factor")
  }
  let (_, dp) = canonical(p).numer_denom()
  let (_, dq) = canonical(q).numer_denom()
  if dp.is_number() &&
    dq.is_number() &&
    is_rational_function(p) &&
    is_rational_function(q) {
    match (factor_set(p), factor_set(q)) {
      (Some(fp), Some(fq)) => {
        let same = fn(xs : Array[Expr], ys : Array[Expr]) {
          xs
          .iter()
          .all(x => {
            ys.iter().any(y => y == x || canonical(@expr.add([x, y])).is_zero())
          })
        }
        if same(fp, fq) && same(fq, fp) {
          return result(Proved, "same factors")
        }
        // A factor of one with a rational root the other lacks.
        for f in fp + fq {
          let vars = @expr.free_symbols(f)
          if vars.length() == 1 && @poly.degree(f, Sym(vars[0])) is Some(1) {
            let x = vars[0]
            let root = match @poly.coeffs_in(f, Sym(x)) {
              Some([c0, c1]) => Some(@expr.neg(@expr.div(c0, c1)))
              _ => None
            }
            match root {
              Some(r) => {
                let m : Map[String, Expr] = Map([(x, r)])
                let zp = @expr.subs_map(p, m).is_zero()
                let zq = @expr.subs_map(q, m).is_zero()
                if zp != zq {
                  return {
                    ..result(Wrong, "solutions"),
                    at: [(x, r)],
                    reason: if zp {
                      "\{x} = \{@expr.to_text(r)} solves the first equation but not the second"
                    } else {
                      "\{x} = \{@expr.to_text(r)} solves the second equation but not the first"
                    },
                  }
                }
              }
              None => ()
            }
          }
        }
      }
      _ => ()
    }
  }
  with_reason(result(Unknown, ""), "could not compare the solution sets")
}

// ---------------------------------------------------------------------
// Side conditions and suggestions

///|
/// The denominators of an expression, outside inert forms.
fn denominators(e : Expr) -> Array[Expr] {
  let out : Array[Expr] = []
  fn go(e : Expr) -> Unit {
    match e {
      Fn("Integral" | "Sum" | "Limit" | "Derivative" | "Product", _) => ()
      Pow(b, Num(q)) if q.is_neg() => {
        out.push(b)
        go(b)
      }
      Fn("tan", [u]) => {
        out.push(@expr.cos(u))
        go(u)
      }
      _ => e.args().each(go)
    }
  }
  go(e)
  out
}

///|
/// The irreducible factors of the denominators of an expression.
fn pole_factors(e : Expr) -> Array[Expr] {
  let out : Array[Expr] = []
  for d in denominators(e) {
    let fs = match @poly.factor_list(d) {
      Some((_, fs)) => fs.map(p => p.0)
      None => [d]
    }
    for f in fs {
      if !f.is_number() && !contains_factor(out, f) {
        out.push(f)
      }
    }
  }
  out
}

///|
fn contains_factor(xs : Array[Expr], f : Expr) -> Bool {
  xs.iter().any(g => g == f || canonical(@expr.add([g, f])).is_zero())
}

///|
/// Points where one side has a pole and the other does not: the step
/// holds only away from them. Each gives a condition f != 0.
fn side_conditions(a : Expr, b : Expr, ctx : Assumptions) -> Array[Expr] {
  let pa = pole_factors(a)
  let pb = pole_factors(b)
  let out : Array[Expr] = []
  for f in pa + pb {
    if contains_factor(pa, f) && contains_factor(pb, f) {
      continue
    }
    if ctx.sign_of(f).nonzero() {
      continue
    }
    let c = Expr::Rel("!=", f, @expr.zero)
    if !out.contains(c) {
      out.push(c)
    }
  }
  out
}

///|
/// Whether an expression has functions defined only on part of the real
/// line: logarithms, roots, inverse trigonometric functions.
fn restricts_domain(e : Expr) -> Bool {
  match e {
    Fn("log" | "ln" | "asin" | "acos" | "acosh" | "atanh" | "sqrt", _) => true
    Pow(_, Num(q)) if !q.is_integer() => true
    // A power with a variable exponent, such as (-1)^n.
    Pow(b, x) if !(x is Num(_)) && !(b is Const("E")) => true
    _ => e.args().iter().any(restricts_domain)
  }
}

///|
/// Sample points where one side is defined and the other is not.
fn domain_mismatches(
  a : Expr,
  b : Expr,
  ctx : Assumptions,
) -> Array[Map[String, Expr]] {
  let vars = step_symbols(Expr::List([a, b]))
  let out : Array[Map[String, Expr]] = []
  for m in sample_points_for(ctx, vars, 24) {
    let da = !(evaluate(@expr.subs_map(a, m), false) is (Undefined | Opaque))
    let db = !(evaluate(@expr.subs_map(b, m), false) is (Undefined | Opaque))
    if da != db {
      out.push(m)
    }
  }
  out
}

///|
/// A step between expressions with different real domains, such as
/// log(a b) = log(a) + log(b), holds only where both are defined. The
/// conditions returned restrict the symbols so that the two domains agree
/// at every sample point: a > 0 here.
fn domain_conditions(a : Expr, b : Expr, ctx : Assumptions) -> Array[Expr] {
  let vars = step_symbols(Expr::List([a, b]))
  if vars.iter().any(x => ctx.is_complex(x)) ||
    !(restricts_domain(a) || restricts_domain(b)) {
    return []
  }
  let mut count = domain_mismatches(a, b, ctx).length()
  if count == 0 {
    return []
  }
  let trial = ctx.copy()
  let out : Array[Expr] = []
  for x in vars {
    if count == 0 {
      break
    }
    let mut best : (Expr, Int32)? = None
    for
      c in [
        Expr::Rel(">", Sym(x), @expr.zero),
        Rel(">=", Sym(x), @expr.zero),
        Rel("!=", Sym(x), @expr.zero),
        Fn("member", [Sym(x), Sym("Integers")]),
      ] {
      let t = trial.copy()
      if t.add(c) is Some(_) {
        continue
      }
      let n = domain_mismatches(a, b, t).length()
      match best {
        Some((_, k)) if k <= n => ()
        _ => if n < count { best = Some((c, n)) }
      }
    }
    match best {
      Some((c, n)) => {
        trial.add(c) |> ignore
        out.push(c)
        count = n
      }
      None => ()
    }
  }
  if count == 0 {
    out
  } else {
    []
  }
}

///|
/// Conditions under which a wrong step would hold: for each symbol, a
/// sign, nonzero or integer assumption that makes it check.
fn suggestions(
  rel : String,
  a : Expr,
  b : Expr,
  hint : Hint?,
  ctx : Assumptions,
) -> Array[Expr] {
  let vars = step_symbols(Expr::List([a, b])).filter(x => !ctx.is_complex(x))
  if vars.length() > 3 {
    return []
  }
  for x in vars {
    let (lo, _, hi, _, nonzero) = ctx.bounds(x)
    let cands : Array[Expr] = []
    if lo is None && hi is None {
      cands.push(Rel(">=", Sym(x), @expr.zero))
      cands.push(Rel(">", Sym(x), @expr.zero))
      cands.push(Rel("<=", Sym(x), @expr.zero))
    }
    if !nonzero {
      cands.push(Rel("!=", Sym(x), @expr.zero))
    }
    if !ctx.is_integer_var(x) {
      cands.push(Fn("member", [Sym(x), Sym("Integers")]))
    }
    for c in cands {
      let trial = ctx.copy()
      if trial.add(c) is Some(_) {
        continue
      }
      let r = match rel {
        "=" => check_equal(a, b, hint, trial)
        "<" | "<=" | ">" | ">=" => check_order(rel, a, b, trial)
        _ => result(Unknown, "")
      }
      if r.verdict == Proved || r.verdict == Plausible {
        return [c]
      }
    }
  }
  []
}

// ---------------------------------------------------------------------
// Chains

///|
/// The relation a chain of steps establishes between its first and last
/// expressions: = when every step is =, < or <= when the steps go up
/// (with < if any step is strict), likewise > or >=, and None when the
/// steps go both ways.
pub fn compose(rels : Array[String]) -> String? {
  let mut up = false
  let mut down = false
  let mut strict = false
  let mut equiv = false
  for r in rels {
    match r {
      "=" => ()
      "<" => {
        up = true
        strict = true
      }
      "<=" => up = true
      ">" => {
        down = true
        strict = true
      }
      ">=" => down = true
      "<=>" => equiv = true
      _ => return None
    }
  }
  if equiv {
    return if up || down { None } else { Some("<=>") }
  }
  match (up, down) {
    (false, false) => Some("=")
    (true, false) => Some(if strict { "<" } else { "<=" })
    (false, true) => Some(if strict { ">" } else { ">=" })
    (true, true) => None
  }
}

///|
/// Whether a chain's relation proves a goal's relation.
pub fn implies(chain : String, goal : String) -> Bool {
  chain == goal ||
  (goal == "<=" && chain is ("<" | "=")) ||
  (goal == ">=" && chain is (">" | "="))
}

///|
/// The relation read backwards: a < b is b > a.
pub fn reverse_rel(r : String) -> String {
  match r {
    "<" => ">"
    "<=" => ">="
    ">" => "<"
    ">=" => "<="
    _ => r
  }
}

///|
/// Whether two expressions are the same up to the canonical form, which
/// is how a chain's end is matched with a goal's side.
pub fn same_expr(a : Expr, b : Expr) -> Bool {
  a == b || canonical(@expr.sub(a, b)).is_zero()
}

///|
/// The gap between the end of a chain and a goal's target: the simplest
/// form found of their difference (0 when they are equal but the chain
/// has not reached the target in writing).
pub fn gap(last : Expr, target : Expr, ctx : Assumptions) -> Expr {
  let d = @expr.sub(last, target)
  let r = zero_test_sides(d, last, target, ctx.copy(), None)
  if r.verdict == Proved {
    return @expr.zero
  }
  match r.diff {
    Some(g) => g
    None => {
      let c = canonical(d)
      let t = @calc.trigsimp(c)
      if @expr.complexity(t) < @expr.complexity(c) {
        t
      } else {
        c
      }
    }
  }
}
