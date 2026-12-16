// JSON protocol between the notebook (JS) and the evaluator.
//
// kernel_eval(src)     -> {"ok":bool, "outputs":[...], "error":{...}?, "defs":[...]}
// kernel_reset()       -> clears every variable and function
// kernel_analyze(src)  -> {"defs":[...], "uses":[...]} or {"error":...}
// kernel_complete(pre) -> ["name", ...]
// kernel_docs() -> [{name, aliases, group, sig, short, params, types, desc, example}]
// kernel_doc_types() -> [[type, meaning], ...]

///|
using @expr {type Expr}

///|
let session : @lang.Session = @lang.Session::new()

///|
let plot_samples = 600

///|
fn str(s : String) -> Json {
  Json::string(s)
}

///|
fn num(d : Double) -> Json {
  if d.is_nan() || d.is_inf() {
    Json::null()
  } else {
    Json::number(d)
  }
}

///|
/// The number of entries of a value, counting into nested lists.
fn leaves(e : Expr) -> Int {
  match e {
    List(xs) => {
      let mut n = 0
      for x in xs {
        n = n + leaves(x)
        if n > 1000000 {
          break
        }
      }
      n
    }
    Rel(_, a, b) => leaves(a) + leaves(b)
    _ => 1
  }
}

///|
/// A long list as shown: its first and last entries around a note of how
/// many are left out. The value itself is kept whole; only its display is
/// shortened, so that a cell holding 10^5 numbers does not produce
/// megabytes of MathML.
fn shorten(e : Expr) -> Expr {
  match e {
    List(xs) if xs.length() > 100 => {
      let head = xs[:80].to_owned().map(shorten)
      let tail = xs[xs.length() - 10:].to_owned().map(shorten)
      List([..head, Str("⋯ \{xs.length() - 90} more ⋯"), ..tail])
    }
    List(xs) => List(xs.map(shorten))
    Rel(op, a, b) => Rel(op, shorten(a), shorten(b))
    _ => e
  }
}

///|
fn render(e : Expr) -> Map[String, Json] {
  let e = if leaves(e) > 2000 { shorten(e) } else { e }
  {
    "text": str(@expr.to_text(e)),
    "latex": str(@expr.to_latex(e)),
    "mathml": str(@expr.to_mathml(e)),
  }
}

///|
fn sample_plot(
  fs : Array[Expr],
  x : String,
  lo : Expr,
  hi : Expr,
) -> Json raise @lang.EvalError {
  let a = @expr.to_double(@expr.evalf(lo)).unwrap_or(-10.0)
  let b = @expr.to_double(@expr.evalf(hi)).unwrap_or(10.0)
  let series : Array[Json] = []
  for f in fs {
    let others = @expr.free_symbols(f).filter(s => s != x)
    if others.length() > 0 {
      raise @lang.EvalError(
        "plot: \{@expr.to_text(f)} depends on \{others.join(", ")} besides \{x}; give them values first",
      )
    }
    let g = @expr.compile_real(@expr.evalf(f), x)
    let ys : Array[Json] = []
    for i in 0..=plot_samples {
      let t = a + (b - a) * i.to_double() / plot_samples.to_double()
      ys.push(num(g(t)))
    }
    series.push({
      "label": str(@expr.to_text(f)),
      "mathml": str(@expr.to_mathml(f, display=false)),
      "ys": Json::array(ys),
    })
  }
  { "var": str(x), "x0": num(a), "x1": num(b), "series": Json::array(series) }
}

///|
fn output_for(stmt : @lang.Stmt, o : @lang.Outcome) -> Json? raise @lang.EvalError {
  let line = Json::number(stmt.line.to_double())
  match o {
    Value(Fn("Plot", [List(fs), Sym(x), lo, hi])) => {
      let p = sample_plot(fs, x, lo, hi)
      if stmt.silent {
        None
      } else {
        Some({ "kind": "plot", "line": line, "plot": p })
      }
    }
    Value(Fn("ListPlot", [List(pts), .. rest])) => {
      // A second argument marks points of the complex plane, drawn with
      // equal scales on both axes.
      let plane = rest is [Bool(true)]
      if stmt.silent {
        return None
      }
      let xs : Array[Double] = []
      let coords : Array[Json] = []
      for pt in pts {
        guard pt is List([x, y]) else { continue }
        let xv = @expr.to_double(@expr.evalf(x)).unwrap_or(@double.not_a_number)
        let yv = @expr.to_double(@expr.evalf(y)).unwrap_or(@double.not_a_number)
        xs.push(xv)
        coords.push(Json::array([num(xv), num(yv)]))
      }
      let mut lo = xs[0]
      let mut hi = xs[0]
      for v in xs {
        lo = Double::min(lo, v)
        hi = Double::max(hi, v)
      }
      let pad = if hi > lo { (hi - lo) * 0.04 } else { 1.0 }
      Some({
        "kind": "plot",
        "line": line,
        "plot": {
          "var": str("x"),
          "x0": num(lo - pad),
          "x1": num(hi + pad),
          "equal": Json::boolean(plane),
          "series": Json::array([
            { "label": str("points"), "mathml": str(""), "points": Json::array(coords) },
          ]),
        },
      })
    }
    Value(Fn("Histogram", [List(bars)])) => {
      if stmt.silent {
        return None
      }
      let coords : Array[Json] = []
      for b in bars {
        guard b is List([l, r, c]) else { continue }
        let d = fn(e : Expr) { @expr.to_double(@expr.evalf(e)).unwrap_or(0.0) }
        coords.push(Json::array([num(d(l)), num(d(r)), num(d(c))]))
      }
      let d = fn(e : Expr) { @expr.to_double(@expr.evalf(e)).unwrap_or(0.0) }
      let (lo, hi) = match (bars[0], bars[bars.length() - 1]) {
        (List([l, _, _]), List([_, r, _])) => (d(l), d(r))
        _ => (0.0, 1.0)
      }
      let pad = (hi - lo) * 0.04
      Some({
        "kind": "plot",
        "line": line,
        "plot": {
          "var": str("x"),
          "x0": num(lo - pad),
          "x1": num(hi + pad),
          "series": Json::array([
            { "label": str("histogram"), "mathml": str(""), "bars": Json::array(coords) },
          ]),
        },
      })
    }
    Value(Fn("ComplexPlot", [f, Sym(z), re0, re1, im0, im1])) => {
      if stmt.silent {
        return None
      }
      let d = fn(e : Expr) { @expr.to_double(@expr.evalf(e)).unwrap_or(0.0) }
      let (a, b, c, e) = (d(re0), d(re1), d(im0), d(im1))
      // Keep pixels square.
      let w = 360
      let h = Int::max(40, Int::min(720, (w.to_double() * (e - c) / (b - a)).round().to_int()))
      Some({ "kind": "cplot", "line": line, "cplot": cplot_json(f, z, a, b, c, e, w, h) })
    }
    _ if stmt.silent => None
    // Nothing to show: seed(n), or if(false, x) without an else.
    Value(Str("")) => None
    Value(Str(s)) => Some({ "kind": "string", "line": line, "text": str(s) })
    Value(Fn("Cleared", names)) =>
      Some({
        "kind": "string",
        "line": line,
        "text": str("cleared " + names.map(@expr.to_text).join(", ")),
      })
    Value(v) => {
      let m = render(v)
      m["kind"] = str("value")
      m["line"] = line
      Some(Json::object(m))
    }
    Assigned(name, v) => {
      let m = render(Rel("=", Sym(name), v))
      m["kind"] = str("assign")
      m["name"] = str(name)
      m["line"] = line
      Some(Json::object(m))
    }
    Defined(name, ps, body) => {
      let m = render(Rel("=", Fn(name, ps.map(p => Expr::Sym(p))), body))
      m["kind"] = str("define")
      m["name"] = str(name)
      m["line"] = line
      Some(Json::object(m))
    }
    Derived(d) => Some(derive_json(d, line))
    Assumed(fs) =>
      Some({
        "kind": "assume",
        "line": line,
        "facts": Json::array(fs.map(fact_json)),
        "text": str("assume " + fs.map(fact_source).join(", ")),
      })
    GoalStated(i) =>
      Some({
        "kind": "goal",
        "line": line,
        "goal": Json::number(i.to_double()),
        "text": str(goal_text(session.goal(i))),
      })
  }
}

///|
fn opt_render(e : Expr?) -> Json {
  match e {
    Some(v) => Json::object(render(v))
    None => Json::null()
  }
}

///|
/// An expression as written, unevaluated: sums keep their terms and
/// calculus calls show as their inert forms.
fn written(a : @lang.Ast) -> Expr {
  raw(@lang.quote_ast(a))
}

///|
/// Tidies a quoted expression without putting it in canonical form, which
/// would reorder and combine its terms.
fn raw(e : Expr) -> Expr {
  match e {
    // Flatten a + b + c, and a*b*c, which the syntax nests.
    Add(ts) => {
      let out : Array[Expr] = []
      for x in ts.map(raw) {
        match x {
          Add(inner) => out.push_iter(inner.iter())
          _ => out.push(x)
        }
      }
      Add(out)
    }
    Mul([Num(m), Num(b)]) => Num(m * b)
    Mul([Num(a), Pow(Num(b), Num(m))]) if m.is_minus_one() && !b.is_zero() =>
      Num(a / b)
    Mul(fs) => {
      let out : Array[Expr] = []
      for x in fs.map(raw) {
        match x {
          Mul(inner) if !(inner is [Num(_), ..]) || out.is_empty() =>
            out.push_iter(inner.iter())
          _ => out.push(x)
        }
      }
      match out {
        [Num(m), Num(b), .. rest] => Mul([Num(m * b), ..rest])
        _ => Mul(out)
      }
    }
    Pow(b, x) => Pow(raw(b), raw(x))
    Fn(name, args) => {
      let xs = args.map(raw)
      match name {
        "integrate" | "int" | "integral" => Fn("Integral", xs)
        "diff" | "D" | "derivative" => Fn("Derivative", xs)
        "sum" if xs.length() == 4 => Fn("Sum", xs)
        "product" if xs.length() == 4 => Fn("Product", xs)
        "limit" | "lim" => Fn("Limit", xs)
        "exp" if xs.length() == 1 => Pow(Const("E"), xs[0])
        "sqrt" if xs.length() == 1 => Pow(xs[0], @expr.half)
        _ => Fn(name, xs)
      }
    }
    Rel(op, l, r) => Rel(op, raw(l), raw(r))
    List(xs) => List(xs.map(raw))
    Sym("pi" | "π") => Const("pi")
    Sym("oo" | "∞") => @expr.infinity
    Sym("I") => @expr.imag
    _ => e
  }
}

///|
/// Renders an expression as written (see `written`).
fn render_written(a : @lang.Ast) -> Map[String, Json] {
  @expr.keep_term_order.val = true
  let m = render(written(a))
  @expr.keep_term_order.val = false
  m
}

///|
fn written_text(a : @lang.Ast) -> String {
  @expr.keep_term_order.val = true
  let t = @expr.to_text(written(a))
  @expr.keep_term_order.val = false
  t
}

///|
/// A fact as typed: n in Integers rather than member(n, Integers).
fn fact_source(f : Expr) -> String {
  match f {
    Fn("member", [x, set]) => @expr.to_text(x) + " in " + @expr.to_text(set)
    _ => @expr.to_text(f)
  }
}

///|
/// A fact as shown and as typed (for inserting an `assume` line).
fn fact_json(f : Expr) -> Json {
  let m = render(f)
  m["source"] = str(fact_source(f))
  Json::object(m)
}

///|
/// The mark of a verdict in the gutter.
fn verdict_mark(v : @check.Verdict) -> String {
  match v {
    Proved => "✓"
    Plausible => "≈"
    Wrong => "✗"
    Unknown => "?"
  }
}

///|
/// A step's verdict in words: "proved (expand)", "wrong: at x = 0, the
/// left side is 1 and the right side is 2".
fn step_note(c : @check.StepResult) -> String {
  let sb = StringBuilder::new()
  sb.write_string(c.verdict.name())
  match c.verdict {
    Plausible if c.points > 0 =>
      sb.write_string(" (equal at \{c.points} sample points)")
    _ =>
      if c.how != "" &&
        c.how != "numeric" &&
        !(c.how == "using assumptions" && c.used.length() > 0) {
        sb.write_string(" (" + c.how + ")")
      }
  }
  if c.at.length() > 0 {
    sb.write_string(": at " + c.at.map(p => p.0 + " = " + @expr.to_text(p.1)).join(", "))
    match (c.left, c.right) {
      (Some(l), Some(r)) =>
        sb.write_string(", left \{@expr.to_text(l)}, right \{@expr.to_text(r)}")
      _ => ()
    }
  }
  if c.reason != "" && c.verdict != Proved {
    sb.write_string("; " + c.reason)
  }
  if c.conditions.length() > 0 {
    sb.write_string("; if " + c.conditions.map(fact_source).join(", "))
  }
  if c.used.length() > 0 {
    sb.write_string("; using " + c.used.map(fact_source).join(", "))
  }
  if c.suggest.length() > 0 {
    sb.write_string("; holds if " + c.suggest.map(fact_source).join(", "))
  }
  sb.to_string()
}

///|
/// A derivation as text: the start, then a line per step with its mark.
fn derive_text(d : @lang.Derivation) -> String {
  let lines = ["  " + written_text(d.start_source)]
  for st in d.steps {
    let hint = if st.hint == "" { "" } else { "   by " + st.hint }
    lines.push(
      "\{verdict_mark(st.check.verdict)} \{st.rel} \{written_text(st.source)}\{hint}   [\{step_note(st.check)}]",
    )
  }
  if d.stored {
    match (d.name, d.relation) {
      (Some(n), Some(r)) =>
        lines.push(
          "\{n}: \{@expr.to_text(d.start)} \{r} \{@expr.to_text(d.steps[d.steps.length() - 1].expr)}",
        )
      _ => ()
    }
  }
  lines.join("\n")
}

///|
/// A goal and its status, as text.
fn goal_text(g : @lang.GoalState) -> String {
  let sb = StringBuilder::new()
  sb.write_string("goal " + written_text(g.source) + ": ")
  sb.write_string(
    match g.status {
      "reached" => "reached"
      "plausible" => "reached, with steps only checked numerically"
      _ => "open"
    },
  )
  if g.note != "" {
    sb.write_string(" (" + g.note + ")")
  }
  match (g.gap, g.close) {
    (_, Some(c)) => sb.write_string("; gap 0, close with = " + @expr.to_text(c))
    (Some(x), None) => sb.write_string("; gap " + @expr.to_text(x))
    _ => ()
  }
  if g.conditions.length() > 0 {
    sb.write_string("; if " + g.conditions.map(fact_source).join(", "))
  }
  sb.to_string()
}

///|
/// A derivation: its start, and each step with its verdict.
fn derive_json(d : @lang.Derivation, line : Json) -> Json {
  let steps = d.steps.map(st => {
    let c = st.check
    let m : Map[String, Json] = {
      "rel": str(st.rel),
      "line": Json::number(st.line.to_double()),
      "hint": str(st.hint),
      "expr": Json::object(render_written(st.source)),
      "value": Json::object(render(st.expr)),
      "verdict": str(c.verdict.name()),
      "how": str(c.how),
      "points": Json::number(c.points.to_double()),
      "at": Json::array(
        c.at.map(p => {
          Json::object({
            "name": str(p.0),
            "value": Json::object(render(p.1)),
            "text": str(p.0 + " = " + @expr.to_text(p.1)),
          })
        }),
      ),
      "left": opt_render(c.left),
      "right": opt_render(c.right),
      "diff": opt_render(c.diff),
      "conditions": Json::array(c.conditions.map(fact_json)),
      "used": Json::array(c.used.map(fact_json)),
      "suggest": Json::array(c.suggest.map(fact_json)),
      "reason": str(c.reason),
      "note": str(step_note(c)),
    }
    Json::object(m)
  })
  {
    "kind": "derive",
    "line": line,
    "text": str(derive_text(d)),
    "name": match d.name {
      Some(n) => str(n)
      None => Json::null()
    },
    "stored": Json::boolean(d.stored),
    "start": Json::object(render_written(d.start_source)),
    "relation": match d.relation {
      Some(r) => str(r)
      None => Json::null()
    },
    "steps": Json::array(steps),
    "goal": match d.goal {
      Some(i) => Json::number(i.to_double())
      None => Json::null()
    },
    "backward": Json::boolean(d.backward),
  }
}

///|
/// The goals of the cell just run, with their status.
fn goals_json() -> Json {
  Json::array(
    session
    .cell_goals()
    .map(g => {
      let m : Map[String, Json] = {
        "line": Json::number(g.line.to_double()),
        "target": Json::object(render_written(g.source)),
        "status": str(g.status),
        "gap": opt_render(g.gap),
        "close": opt_render(g.close),
        "close_text": match g.close {
          Some(c) => str(@expr.to_text(c))
          None => Json::null()
        },
        "note": str(g.note),
        "conditions": Json::array(g.conditions.map(fact_json)),
      }
      Json::object(m)
    }),
  )
}

///|
pub fn kernel_eval(src : String) -> String {
  eval_cell(src, false)
}

///|
/// Checks the derivations of a cell as it is typed: runs its derive, goal
/// and assume statements only, and stores no result, so that nothing in
/// the session changes.
pub fn kernel_check(src : String) -> String {
  eval_cell(src, true)
}

///|
fn eval_cell(src : String, check_only : Bool) -> String {
  let outputs : Array[Json] = []
  let result : Map[String, Json] = Map([])
  let mut ok = true
  // A computation cut short by the host (a stack overflow) leaves no trace.
  session.recover()
  session.begin_cell()
  try {
    let stmts = @lang.parse_program(src)
    let stmts = if check_only {
      stmts
      .filter(st => st.kind is (Derive(_, _, _) | Goal(_) | Assume(_)))
      .map(st => match st.kind {
        Derive(_, s, steps) =>
          ({ kind: Derive(None, s, steps), silent: st.silent, line: st.line } : @lang.Stmt)
        _ => st
      })
    } else {
      stmts
    }
    // Values given to print, shown before the statement's own output (and
    // also when it fails).
    let flush_printed = (st : @lang.Stmt) => for v in session.take_printed() {
      let shown : @lang.Stmt = { kind: st.kind, silent: false, line: st.line }
      match (try output_for(shown, Value(v)) catch { _ => None }) {
        Some(j) => outputs.push(j)
        None => ()
      }
    }
    for st in stmts {
      let mut res : Result[@lang.Outcome, @lang.EvalError]? = None
      let depth = Ref::new(0)
      if overflowed(fn() {
          res = Some(try Ok(session.run_stmt(st)) catch { e => Err(e) })
        }, fn() { depth.val = session.depth }) {
        flush_printed(st)
        result["error"] = {
          "message": str(
            "recursion too deep: the stack ran out \{depth.val} calls deep. A function whose recursive call is its last step (a tail call) can recurse without limit, and fold, nest and while loop without recursion.",
          ),
          "line": Json::number(st.line.to_double()),
        }
        session.recover()
        ok = false
        break
      }
      flush_printed(st)
      let o = res.unwrap().unwrap_or_error() catch {
        @lang.EvalError(msg) => {
          result["error"] = {
            "message": str(msg),
            "line": Json::number(st.line.to_double()),
          }
          ok = false
          break
        }
      }
      match output_for(st, o) {
        Some(j) => outputs.push(j)
        None => ()
      }
    }
  } catch {
    @lang.LangError(msg, l, c) => {
      result["error"] = {
        "message": str(msg),
        "line": Json::number(l.to_double()),
        "col": Json::number(c.to_double()),
        "syntax": Json::boolean(true),
      }
      ok = false
    }
    @lang.EvalError(msg) => {
      result["error"] = { "message": str(msg) }
      ok = false
    }
    e => {
      result["error"] = { "message": str("internal error: \{e}") }
      ok = false
    }
  }
  result["ok"] = Json::boolean(ok)
  // A goal's status is known once the cell has run: its output says it.
  // When the goal's output is hidden (goal …;), the text of the
  // derivation that works toward it says it instead.
  let shown_goals : Array[Double] = []
  for o in outputs {
    if o is Object(m) &&
      m.get("kind") == Some(Json::string("goal")) &&
      m.get("goal") is Some(Number(i, ..)) {
      shown_goals.push(i)
    }
  }
  let outputs = outputs.map(o => match o {
    Object(m) if m.get("kind") == Some(Json::string("derive")) &&
      m.get("goal") is Some(Number(i, ..)) &&
      !shown_goals.contains(i) => {
      let m = m.copy()
      match m.get("text") {
        Some(String(t)) =>
          m["text"] = str(t + "\n" + goal_text(session.goal(i.to_int())))
        _ => ()
      }
      Json::object(m)
    }
    Object(m) if m.get("kind") == Some(Json::string("goal")) => {
      let m = m.copy()
      match m.get("goal") {
        Some(Number(i, ..)) => {
          let g = session.goal(i.to_int())
          m["text"] = str(goal_text(g))
          m["status"] = str(g.status)
        }
        _ => ()
      }
      Json::object(m)
    }
    _ => o
  })
  result["outputs"] = Json::array(outputs)
  if session.cell_goals().length() > 0 {
    result["goals"] = goals_json()
  }
  Json::object(result).stringify()
}

///|
pub fn kernel_reset() -> Unit {
  session.reset()
}

///|
pub fn kernel_analyze(src : String) -> String {
  let j : Json = try {
    let (defs, uses) = @lang.analyze(src)
    { "defs": Json::array(defs.map(str)), "uses": Json::array(uses.map(str)) }
  } catch {
    @lang.LangError(msg, l, c) =>
      {
        "defs": Json::array([]),
        "uses": Json::array([]),
        "error": {
          "message": str(msg),
          "line": Json::number(l.to_double()),
          "col": Json::number(c.to_double()),
        },
      }
  }
  j.stringify()
}

///|
pub fn kernel_complete(prefix : String) -> String {
  let out : Array[Json] = []
  let seen : Array[String] = []
  let consider = fn(n : String) {
    if n.has_prefix(prefix) && n != prefix && !seen.contains(n) {
      seen.push(n)
      out.push(str(n))
    }
  }
  for n in session.defined_names() {
    consider(n)
  }
  for n in @lang.builtin_names {
    consider(n)
  }
  Json::array(out).stringify()
}

///|
/// Renders an expression typed in the input box live (for previews).
pub fn kernel_preview(src : String) -> String {
  try {
    let stmts = @lang.parse_program(src)
    if stmts.length() != 1 {
      return "\"\""
    }
    str(
      match stmts[0].kind {
        ExprStmt(a) => @expr.to_mathml(quote(a))
        Assign(n, a) => @expr.to_mathml(Rel("=", Sym(n), quote(a)))
        FnDef(n, ps, a) =>
          @expr.to_mathml(
            Rel("=", Fn(n, ps.map(p => Expr::Sym(p))), quote(a)),
          )
        Derive(_, start, steps) => {
          let mut e = quote(start)
          for s in steps {
            e = Rel(if s.rel == "<=>" { "⇔" } else { s.rel }, e, quote(s.expr))
          }
          @expr.to_mathml(e)
        }
        Goal(a) => @expr.to_mathml(quote(a))
        Assume(fs) => @expr.to_mathml(List(fs.map(quote)))
      },
    ).stringify()
  } catch {
    _ => "\"\""
  }
}

///|
/// Structural translation of syntax to an expression, without evaluation.
fn quote(a : @lang.Ast) -> Expr {
  match a {
    ANum(s) =>
      match @num.Integer::parse(s) {
        Some(i) => Expr::integer(i)
        None => Sym(s)
      }
    AStr(s) => Str(s)
    AIdent(n) => Sym(n)
    ACall(n, args) => {
      let xs = args.map(quote)
      match (n, xs) {
        ("sqrt", [x]) => @expr.sqrt(x)
        ("exp", [x]) => @expr.exp(x)
        ("integrate" | "int", [f, x]) => Fn("Integral", [f, x])
        ("integrate" | "int", [f, x, a, b]) => Fn("Integral", [f, x, a, b])
        ("diff", [f, x]) => Fn("Derivative", [f, x])
        ("limit", [f, x, a]) => Fn("Limit", [f, x, a])
        ("sum", [f, k, a, b]) => Fn("Sum", [f, k, a, b])
        _ => Fn(n, xs)
      }
    }
    AList(xs) => List(xs.map(quote))
    ABin("+", x, y) => @expr.add([quote(x), quote(y)])
    ABin("-", x, y) => @expr.sub(quote(x), quote(y))
    ABin("*", x, y) => {
      let (p, q) = (quote(x), quote(y))
      if p.is_number() && q.is_number() {
        Mul([p, q])
      } else {
        @expr.mul([p, q])
      }
    }
    ABin("/", x, y) => @expr.div(quote(x), quote(y))
    ABin("^", x, y) => {
      let (b, e) = (quote(x), quote(y))
      // Do not compute large numeric powers just to preview them.
      if b.is_number() && e.is_number() {
        Pow(b, e)
      } else {
        @expr.pow(b, e)
      }
    }
    ABin(op, x, y) => Rel(op, quote(x), quote(y))
    ANeg(x) => @expr.neg(quote(x))
    APostfix("!", x) => Fn("factorial", [quote(x)])
    APostfix(_, x) => Fn("transpose", [quote(x)])
    AIndex(x, i) => Fn("index", [quote(x), quote(i)])
    ALambda(ps, body) =>
      Fn("Lambda", [List(ps.map(p => Expr::Sym(p))), quote(body)])
    ABlock(stmts, _) => @lang.quote_block(stmts, quote)
    _ => @lang.quote_ast(a)
  }
}

///|
/// Resamples plotted functions (given as text, one per line) over a new range.
pub fn kernel_plot(fns : String, x : String, a : Double, b : Double) -> String {
  try {
    let exprs : Array[Expr] = []
    let env : Map[String, Expr] = Map([])
    env[x] = Sym(x)
    for line in fns.split("\n") {
      let src = line.to_owned()
      if src.trim().length() == 0 {
        continue
      }
      for st in @lang.parse_program(src) {
        match st.kind {
          ExprStmt(ast) => exprs.push(session.eval(ast, env))
          _ => ()
        }
      }
    }
    sample_plot(exprs, x, Float(a), Float(b)).stringify()
  } catch {
    @lang.EvalError(msg) | @lang.LangError(msg, _, _) =>
      ({ "error": str(msg) } : Json).stringify()
    e => ({ "error": str("internal error: \{e}") } : Json).stringify()
  }
}

///|
let b64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

///|
fn base64(bytes : Array[Int]) -> String {
  let sb = StringBuilder::new()
  let chars = b64_chars.to_array()
  let n = bytes.length()
  let mut i = 0
  while i < n {
    let b0 = bytes[i]
    let b1 = if i + 1 < n { bytes[i + 1] } else { 0 }
    let b2 = if i + 2 < n { bytes[i + 2] } else { 0 }
    let v = (b0 << 16) | (b1 << 8) | b2
    sb.write_char(chars[(v >> 18) & 63])
    sb.write_char(chars[(v >> 12) & 63])
    sb.write_char(if i + 1 < n { chars[(v >> 6) & 63] } else { '=' })
    sb.write_char(if i + 2 < n { chars[v & 63] } else { '=' })
    i += 3
  }
  sb.to_string()
}

///|
fn hsl_rgb(h : Double, s : Double, l : Double) -> (Int, Int, Int) {
  let c = (1.0 - (2.0 * l - 1.0).abs()) * s
  let hp = h * 6.0
  let x = c * (1.0 - (hp - 2.0 * (hp / 2.0).floor() - 1.0).abs())
  let (r, g, b) = if hp < 1.0 {
    (c, x, 0.0)
  } else if hp < 2.0 {
    (x, c, 0.0)
  } else if hp < 3.0 {
    (0.0, c, x)
  } else if hp < 4.0 {
    (0.0, x, c)
  } else if hp < 5.0 {
    (x, 0.0, c)
  } else {
    (c, 0.0, x)
  }
  let m = l - c / 2.0
  let to = fn(v : Double) { Int::max(0, Int::min(255, ((v + m) * 255.0).round().to_int())) }
  (to(r), to(g), to(b))
}

///|
/// Domain colouring: hue = argument, lightness rises with the modulus
/// (zeros dark, poles light), with bands at powers of two.
fn domain_colors(
  f : Expr,
  z : String,
  re0 : Double,
  re1 : Double,
  im0 : Double,
  im1 : Double,
  w : Int,
  h : Int,
) -> Array[Int] {
  let g = @expr.compile_complex(@expr.evalf(f), z)
  let out : Array[Int] = Array::make(w * h * 3, 0)
  let two_pi = 2.0 * @expr.pi_double
  for j in 0..<h {
    let im = im1 - (im1 - im0) * (j.to_double() + 0.5) / h.to_double()
    for i in 0..<w {
      let re = re0 + (re1 - re0) * (i.to_double() + 0.5) / w.to_double()
      let v = g({ re, im })
      let k = (j * w + i) * 3
      let m = v.abs()
      if v.is_nan() || m.is_nan() {
        out[k] = 128
        out[k + 1] = 128
        out[k + 2] = 128
        continue
      }
      if m.is_inf() {
        out[k] = 255
        out[k + 1] = 255
        out[k + 2] = 255
        continue
      }
      let mut hue = v.arg() / two_pi
      if hue < 0.0 {
        hue += 1.0
      }
      let l0 = 2.0 / @expr.pi_double * @math.atan(m.sqrt())
      let lg = @math.log2(Double::max(m, 1.0e-300))
      let band = lg - lg.floor()
      let l = (0.08 + 0.84 * l0) * (0.86 + 0.14 * band)
      let (r, gg, b) = hsl_rgb(hue, 0.95, l)
      out[k] = r
      out[k + 1] = gg
      out[k + 2] = b
    }
  }
  out
}

///|
fn cplot_json(
  f : Expr,
  z : String,
  re0 : Double,
  re1 : Double,
  im0 : Double,
  im1 : Double,
  w : Int,
  h : Int,
) -> Json {
  {
    "fn": str(@expr.to_text(f)),
    "mathml": str(@expr.to_mathml(f, display=false)),
    "var": str(z),
    "re0": num(re0),
    "re1": num(re1),
    "im0": num(im0),
    "im1": num(im1),
    "w": Json::number(w.to_double()),
    "h": Json::number(h.to_double()),
    "rgb": str(base64(domain_colors(f, z, re0, re1, im0, im1, w, h))),
  }
}

///|
/// Recolours a complex plot over a new window (for zooming and panning).
pub fn kernel_cplot(
  fn_text : String,
  z : String,
  re0 : Double,
  re1 : Double,
  im0 : Double,
  im1 : Double,
  w : Int,
  h : Int,
) -> String {
  try {
    let env : Map[String, Expr] = Map([])
    env[z] = Sym(z)
    let stmts = @lang.parse_program(fn_text)
    guard stmts is [{ kind: ExprStmt(ast), .. }] else {
      return ({ "error": str("bad function") } : Json).stringify()
    }
    let f = session.eval(ast, env)
    let w = Int::max(16, Int::min(w, 900))
    let h = Int::max(16, Int::min(h, 900))
    cplot_json(f, z, re0, re1, im0, im1, w, h).stringify()
  } catch {
    @lang.EvalError(msg) | @lang.LangError(msg, _, _) =>
      ({ "error": str(msg) } : Json).stringify()
    e => ({ "error": str("internal error: \{e}") } : Json).stringify()
  }
}

///|
/// Documentation of every builtin: [{name, aliases, group, sig, short,
/// params, types, desc, example}], in reference order.
pub fn kernel_docs() -> String {
  Json::array(
    @lang.docs.map(d => {
      let o : Map[String, Json] = {
        "name": str(d.name),
        "aliases": Json::array(d.aliases.map(str)),
        "group": str(d.group),
        "sig": str(d.sig),
        "short": str(d.short),
        "params": Json::array(d.params.map(str)),
        "types": Json::array(d.types.map(str)),
        "desc": str(d.desc),
        "example": str(d.example),
      }
      Json::object(o)
    }),
  ).stringify()
}

///|
/// The argument types used in signatures and what they mean.
pub fn kernel_doc_types() -> String {
  Json::array(
    @lang.type_docs.map(t => Json::array([str(t.0), str(t.1)])),
  ).stringify()
}
