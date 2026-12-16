// Derivations: `derive`, `goal` and `assume` (see the reference manual,
// "Derivations"). Each step is evaluated with calculus kept inert and
// checked against the step before it by the `check` package.

///|
/// A checked step of a derivation.
pub(all) struct DerivedStep {
  rel : String
  expr : Expr
  // The step as written, for showing it.
  source : Ast
  line : Int32
  // The hint as written after `by`, or "".
  hint : String
  check : @check.StepResult
}

///|
/// A derivation with every step checked.
pub(all) struct Derivation {
  name : String?
  start : Expr
  start_source : Ast
  steps : Array[DerivedStep]
  // The relation between the first and last expressions, if the steps
  // compose: = when all are =, <= when they go up, and so on.
  relation : String?
  // The goal the chain works toward, by its index in the cell's goals,
  // and whether it starts from the goal's left side or its right side.
  goal : Int32?
  backward : Bool
  // Whether the result was stored under its name (not when a step is
  // wrong).
  stored : Bool
}

///|
/// The end of a chain that works toward a goal: its last expression, the
/// relation from the goal's side to it, and the worst verdict of its steps.
pub(all) struct ChainEnd {
  last : Expr
  rel : String?
  verdict : @check.Verdict
}

///|
/// A goal of the cell being run.
pub(all) struct GoalState {
  target : Expr
  // The goal as written.
  source : Ast
  line : Int32
  // open, reached, or plausible (reached, with some step only plausible).
  mut status : String
  // What still separates the chain from the target.
  mut gap : Expr?
  // A closing step to offer when the gap is 0.
  mut close : Expr?
  mut note : String
  mut forward : ChainEnd?
  mut backward : ChainEnd?
  conditions : Array[Expr]
}

///|
/// The goal of the cell with this index.
pub fn Session::goal(self : Session, i : Int32) -> GoalState {
  self.goals[i]
}

///|
/// The goals of the cell being run.
pub fn Session::cell_goals(self : Session) -> Array[GoalState] {
  self.goals
}

///|
/// Starts a cell: assumptions and goals last for one cell, so that a cell
/// never depends on what another one assumed.
pub fn Session::begin_cell(self : Session) -> Unit {
  self.assumptions = @check.Assumptions::new()
  self.goals.clear()
  self.hold = false
}

///|
/// The calls kept inert inside a derivation.
fn is_held_name(name : String) -> Bool {
  name
  is ("integrate"
  | "int"
  | "integral"
  | "diff"
  | "D"
  | "derivative"
  | "sum"
  | "product"
  | "limit"
  | "lim"
  | "or"
  | "and")
}

///|
/// The inert form of a calculus call: integrate(f, x) is Integral(f, x),
/// diff(f, x) is Derivative(f, x), and so on. None leaves the call to be
/// evaluated as usual.
fn held_form(name : String, a : Array[Expr]) -> Expr? raise EvalError {
  match (name, a) {
    ("integrate" | "int" | "integral", [f]) =>
      Some(Fn("Integral", [f, Sym(main_var(f, a, 1, name))]))
    ("integrate" | "int" | "integral", [_, Sym(_)] | [_, Sym(_), _, _]) =>
      Some(Fn("Integral", a))
    ("diff" | "D" | "derivative", [f]) =>
      Some(Fn("Derivative", [f, Sym(main_var(f, a, 1, name))]))
    ("diff" | "D" | "derivative", [_, Sym(_)]) => Some(Fn("Derivative", a))
    ("diff" | "D" | "derivative", [_, Sym(_), Num(n)]) if n.is_integer() &&
      !n.is_neg() => Some(Fn("Derivative", a))
    ("sum", [_, Sym(_), _, _]) => Some(Fn("Sum", a))
    ("product", [_, Sym(_), _, _]) => Some(Fn("Product", a))
    ("limit" | "lim", [_, Sym(_), _]) => Some(Fn("Limit", a))
    ("or" | "and", _) if a.iter().any(x => x is Rel(_, _, _)) =>
      Some(Fn(name, a))
    _ => None
  }
}

///|
/// release(e): evaluates the inert forms in e.
fn Session::release(self : Session, e : Expr) -> Expr raise EvalError {
  match e {
    Fn("Integral", args) =>
      self.builtin("integrate", args.map(x => self.release(x)))
    Fn("Derivative", args) =>
      self.builtin("diff", args.map(x => self.release(x)))
    Fn("Sum", args) => self.builtin("sum", args.map(x => self.release(x)))
    Fn("Product", args) =>
      self.builtin("product", args.map(x => self.release(x)))
    Fn("Limit", args) => self.builtin("limit", args.map(x => self.release(x)))
    Fn("hold", [x]) => self.release(x)
    Fn(name, args) if builtin_names.contains(name) && !self.funcs.contains(name) =>
      self.builtin(name, args.map(x => self.release(x)))
    _ =>
      if e.args().is_empty() {
        e
      } else {
        @expr.rebuild(e, e.args().map(x => self.release(x)))
      }
  }
}

///|
/// Evaluates with calculus kept inert.
fn Session::eval_held(self : Session, a : Ast) -> Expr raise EvalError {
  let before = self.hold
  self.hold = true
  let v = self.eval(a, self.top_env) catch {
    e => {
      self.hold = before
      raise e
    }
  }
  self.hold = before
  settle(v)
}

///|
/// The methods a `by` hint may name.
let hint_methods : Array[String] = [
  "expand", "factor", "cancel", "together", "apart", "simplify", "trigsimp", "expand_trig",
  "trigexpand", "powsimp", "expand_log", "logexpand", "logcombine", "assumptions",
  "parts",
]

///|
fn Session::make_hint(self : Session, a : Ast) -> @check.Hint raise EvalError {
  let method = fn(n : String) -> @check.Hint raise EvalError {
    if n == "parts" {
      return Parts(@expr.zero)
    }
    if !hint_methods.contains(n) {
      raise EvalError(
        "by \{n}: not a derivation or a method; use one of \{hint_methods.join(", ")}, parts(u = …), subs(u = …), or the name of an earlier derivation",
      )
    }
    Method(n)
  }
  match a {
    AIdent(n) =>
      match self.facts.get(n) {
        Some((rel, conds)) => Fact(n, rel, conds)
        None =>
          match self.vars.get(n) {
            Some(Rel("=", _, _) as rel) => Fact(n, rel, [])
            _ => method(n)
          }
      }
    ACall("parts", [ABin("=", AIdent(_), u)]) | ACall("parts", [u]) =>
      Parts(self.eval_held(u))
    ACall("subs" | "substitute", [ABin("=", AIdent(u), g)]) =>
      Substitution(u, self.eval_held(g))
    ACall(n, []) => method(n)
    _ =>
      raise EvalError(
        "by: expected a method (\{hint_methods.join(", ")}), parts(u = …), subs(u = …) or the name of an earlier derivation",
      )
  }
}

///|
/// The worse of two verdicts, for a chain: wrong, then unknown, then
/// plausible, then proved.
fn worse(a : @check.Verdict, b : @check.Verdict) -> @check.Verdict {
  let rank = fn(v : @check.Verdict) {
    match v {
      Proved => 0
      Plausible => 1
      Unknown => 2
      Wrong => 3
    }
  }
  if rank(a) >= rank(b) {
    a
  } else {
    b
  }
}

///|
fn Session::run_derive(
  self : Session,
  name : String?,
  start_ast : Ast,
  dsteps : Array[DStep],
) -> Derivation raise EvalError {
  let start = self.eval_held(start_ast)
  let steps : Array[DerivedStep] = []
  let mut prev = start
  for s in dsteps {
    let e = self.eval_held(s.expr)
    let (hint, text) = match s.hint {
      Some(h) => (Some(self.make_hint(h)), @expr.to_text(quote_ast(h)))
      None => (None, "")
    }
    if s.rel == "<=>" &&
      !(prev is (Rel(_, _, _) | Fn("or", _)) &&
      e is (Rel(_, _, _) | Fn("or", _))) {
      raise EvalError(
        "<=> joins equations, as in x^2 = 4 <=> x = 2 or x = -2 (line \{s.line})",
      )
    }
    if s.rel != "<=>" && (e is Rel(_, _, _) || prev is Rel(_, _, _)) {
      raise EvalError(
        "a step of a derivation is an expression; to transform an equation, start each step with <=> (line \{s.line})",
      )
    }
    let check = @check.check_step(s.rel, prev, e, hint, self.assumptions)
    steps.push({ rel: s.rel, expr: e, source: s.expr, line: s.line, hint: text, check })
    prev = e
  }
  let relation = @check.compose(steps.map(s => s.rel))
  let last = steps[steps.length() - 1].expr
  let mut verdict : @check.Verdict = Proved
  for s in steps {
    verdict = worse(verdict, s.check.verdict)
  }
  // The goal this chain works toward.
  let mut goal : Int32? = None
  let mut backward = false
  for i, g in self.goals {
    guard g.target is Rel(_, gl, gr) else { continue }
    if g.status == "reached" {
      continue
    }
    if @check.same_expr(start, gl) {
      g.forward = Some({ last, rel: relation, verdict, })
      goal = Some(i)
      break
    }
    if @check.same_expr(start, gr) {
      g.backward = Some({ last, rel: relation, verdict, })
      goal = Some(i)
      backward = true
      break
    }
  }
  match goal {
    Some(i) => {
      let g = self.goals[i]
      for s in steps {
        for c in s.check.conditions {
          if !g.conditions.contains(c) {
            g.conditions.push(c)
          }
        }
      }
      self.update_goal(g)
    }
    None => ()
  }
  // A named derivation is a result that later steps can cite.
  let mut stored = false
  match name {
    Some(n) =>
      if verdict != Wrong && verdict != Unknown {
        let rel = Expr::Rel(relation.unwrap_or("="), start, last)
        let conds : Array[Expr] = []
        for s in steps {
          for c in s.check.conditions + s.check.used {
            if !conds.contains(c) {
              conds.push(c)
            }
          }
        }
        self.vars[n] = rel
        self.funcs.remove(n)
        self.facts[n] = (rel, conds)
        self.defs_version += 1
        stored = true
      }
    None => ()
  }
  { name, start, start_source: start_ast, steps, relation, goal, backward, stored }
}

///|
/// Works out whether the chains of a goal reach it.
fn Session::update_goal(self : Session, g : GoalState) -> Unit {
  guard g.target is Rel(op, gl, gr) else { return }
  let fwd = g.forward
  let bwd = g.backward
  if fwd is None && bwd is None {
    return
  }
  // From gl to `left` by the forward chain, and from `right` to gr by the
  // backward chain read in reverse.
  let (left, lrel, lv) = match fwd {
    Some(f) => (f.last, f.rel, f.verdict)
    None => (gl, Some("="), @check.Verdict::Proved)
  }
  let (right, rrel, rv) = match bwd {
    Some(b) => (b.last, b.rel.map(@check.reverse_rel), b.verdict)
    None => (gr, Some("="), @check.Verdict::Proved)
  }
  g.gap = None
  g.close = None
  g.note = ""
  if @check.same_expr(left, right) {
    let rel = match (lrel, rrel) {
      (Some(a), Some(b)) => @check.compose([a, b])
      _ => None
    }
    match rel {
      Some(r) if @check.implies(r, op) => {
        let v = worse(lv, rv)
        g.status = match v {
          Proved => "reached"
          Plausible => "plausible"
          _ => "open"
        }
        if v == Wrong {
          g.note = "a step is wrong"
        } else if v == Unknown {
          g.note = "a step could not be checked"
        } else if fwd is Some(_) && bwd is Some(_) {
          g.note = "the chains meet"
        }
      }
      Some(r) => {
        g.status = "open"
        g.note = "the steps show \{r}, not \{op}"
      }
      None => {
        g.status = "open"
        g.note = "the steps go both up and down"
      }
    }
    return
  }
  g.status = "open"
  let gap = @check.gap(left, right, self.assumptions)
  g.gap = Some(gap)
  if gap.is_zero() {
    g.close = Some(right)
  }
}

///|
fn Session::run_goal(
  self : Session,
  a : Ast,
  line : Int32,
) -> Int32 raise EvalError {
  let e = self.eval_held(a)
  guard e is Rel(op, _, _) && op != "!=" else {
    raise EvalError(
      "goal expects a relation, as in goal sin(2x) = 2 sin(x) cos(x)",
    )
  }
  self.goals.push({
    target: e,
    source: a,
    line,
    status: "open",
    gap: None,
    close: None,
    note: "",
    forward: None,
    backward: None,
    conditions: [],
  })
  self.goals.length() - 1
}

///|
fn Session::run_assume(
  self : Session,
  facts : Array[Ast],
) -> Array[Expr] raise EvalError {
  let out : Array[Expr] = []
  let add = fn(f : Expr) raise EvalError {
    match self.assumptions.add(f) {
      Some(msg) => raise EvalError(msg)
      None => out.push(f)
    }
  }
  for a in facts {
    match a {
      ACall("member", [AIdent(x), AIdent(set)]) =>
        add(Fn("member", [Sym(x), Sym(set)]))
      ACall("and", parts) =>
        for p in parts {
          add(self.eval_held(p))
        }
      _ => add(self.eval_held(a))
    }
  }
  out
}
