// JSON protocol between the notebook (JS) and the evaluator.
//
// kernel_eval(src)     -> {"ok":bool, "outputs":[...], "error":{...}?, "defs":[...]}
// kernel_reset()       -> clears every variable and function
// kernel_analyze(src)  -> {"defs":[...], "uses":[...]} or {"error":...}
// kernel_complete(pre) -> ["name", ...]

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
fn render(e : Expr) -> Map[String, Json] {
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
    Value(Fn("ListPlot", [List(pts)])) => {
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
          "series": Json::array([
            { "label": str("points"), "mathml": str(""), "points": Json::array(coords) },
          ]),
        },
      })
    }
    _ if stmt.silent => None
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
  }
}

///|
pub fn kernel_eval(src : String) -> String {
  let outputs : Array[Json] = []
  let result : Map[String, Json] = Map([])
  let mut ok = true
  try {
    let stmts = @lang.parse_program(src)
    for st in stmts {
      let o = session.run_stmt(st) catch {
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
  result["outputs"] = Json::array(outputs)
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
