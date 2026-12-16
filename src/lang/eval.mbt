// Evaluation of parsed programs in a session.

///|
using @expr {type Expr}

///|
pub(all) suberror EvalError {
  EvalError(String)
}

///|
pub struct Session {
  vars : Map[String, Expr]
  funcs : Map[String, (Array[String], Ast)]
  // Lambdas seen so far: their syntax, numbered so that a lambda value can
  // refer to its code (see `closure_of`).
  lambda_ids : Map[Ast, Int32]
  lambdas : Array[LambdaCode]
  // Compiled bodies of the functions in `funcs`.
  compiled : Map[String, CompiledFn]
  pub mut depth : Int32
  mut quote_user : Bool
  // Most steps of one loop (tail calls, while): -1 for no limit.
  mut max_steps : Int32
  // Random numbers: seeded once, and kept by `reset` so that each run of a
  // notebook draws new values; `seed(n)` makes them reproducible.
  mut rng : Rng
  // The variables of the statement being run at top level: assignments
  // there, in the body of a for, while or if, set the session's variables.
  mut top_env : Map[String, Expr]
  // Lists that append(xs, x) in the body of a loop may mutate: the scope
  // and name of the variable, and the list it owns (made by an earlier
  // append to it, and not read since). See `Session::loop_stmt`.
  owned : Array[(Map[String, Expr], String, Expr)]
  // Values given to print, for the kernel to show.
  printed : Array[Expr]
  // The value of the `return` being carried out.
  mut ret_value : Expr
  // Generators (see iter.mbt): the loop the running one yields to, whether
  // the next call of a generator is to run its body, and a counter for
  // the ids of the handlers.
  mut yield_to : Handler?
  mut gen_start : Bool
  mut gen_count : Int
  // Changes whenever what a name means as a function may change (a
  // definition, or a variable that holds a function), so that compiled
  // calls can keep what their name resolved to (see fast.mbt).
  mut defs_version : Int
  // Loops at top level, compiled for typed runs (see typed.mbt).
  top_loops : Map[Ast, TopLoop]
  // Derivations (see derive.mbt): whether calculus calls are kept inert,
  // the assumptions and goals of the cell being run, and the results of
  // named derivations, for `by r`.
  mut hold : Bool
  mut assumptions : @check.Assumptions
  goals : Array[GoalState]
  facts : Map[String, (Expr, Array[Expr])]
}

///|
pub let default_max_steps = 1000000

///|
/// The code of a lambda: parameters, body, and the names it uses from the
/// scope it was created in.
struct LambdaCode {
  params : Array[String]
  body : Ast
  captures : Array[String]
  // Compiled body, for each set of names actually captured.
  variants : Map[String, CompiledFn]
  mut last : CompiledFn?
}

///|
/// Nested calls allowed before giving up. Calls in tail position (the last
/// thing a function does) do not nest, so they do not count.
pub let max_depth = 10000

///|
pub fn Session::new() -> Session {
  {
    vars: Map([]),
    funcs: Map([]),
    lambda_ids: Map([]),
    lambdas: [],
    compiled: Map([]),
    depth: 0,
    quote_user: false,
    max_steps: default_max_steps,
    rng: Rng::new(@num.Integer::from_int(20260101)),
    top_env: Map([]),
    owned: [],
    printed: [],
    ret_value: Str(""),
    yield_to: None,
    gen_start: false,
    gen_count: 0,
    defs_version: 0,
    top_loops: Map([]),
    hold: false,
    assumptions: @check.Assumptions::new(),
    goals: [],
    facts: Map([]),
  }
}

///|
pub fn Session::reset(self : Session) -> Unit {
  self.vars.clear()
  self.top_loops.clear()
  self.funcs.clear()
  self.defs_version += 1
  self.lambda_ids.clear()
  self.lambdas.clear()
  self.compiled.clear()
  self.printed.clear()
  self.facts.clear()
  self.max_steps = default_max_steps
  self.recover()
  self.begin_cell()
}

///|
/// Clears the evaluation state left behind by a computation that was cut
/// short from outside, such as by a stack overflow in the host.
pub fn Session::recover(self : Session) -> Unit {
  self.depth = 0
  self.quote_user = false
  self.hold = false
}

///|
pub fn Session::defined_names(self : Session) -> Array[String] {
  let out : Array[String] = []
  for k, _ in self.vars {
    out.push(k)
  }
  for k, _ in self.funcs {
    out.push(k)
  }
  out
}

///|
fn constant(name : String) -> Expr? {
  match name {
    "pi" | "Pi" | "π" => Some(@expr.pi)
    "e" | "E" => Some(@expr.e_const)
    "euler_gamma" | "EulerGamma" => Some(Const("euler_gamma"))
    "I" | "i" => Some(@expr.imag)
    "oo" | "inf" | "infinity" | "∞" => Some(@expr.infinity)
    "true" => Some(Bool(true))
    "false" => Some(Bool(false))
    _ => None
  }
}

///|
fn num_literal(s : String) -> Expr raise EvalError {
  // Small integers, the common case, without going through Integer::parse.
  if s.length() <= 9 {
    let mut v = 0
    let mut ok = true
    for c in s {
      if c < '0' || c > '9' {
        ok = false
        break
      }
      v = v * 10 + (c.to_int() - 48)
    }
    if ok && s.length() > 0 {
      return Expr::int(v)
    }
  }
  if s.contains(".") || s.contains("e") {
    match parse_decimal(s) {
      Some(d) => Float(d)
      None => raise EvalError("bad number literal '\{s}'")
    }
  } else {
    match @num.Integer::parse(s) {
      Some(i) => Expr::integer(i)
      None => raise EvalError("bad number literal '\{s}'")
    }
  }
}

///|
/// Result of evaluating one statement.
pub(all) enum Outcome {
  Value(Expr)
  Assigned(String, Expr)
  Defined(String, Array[String], Expr)
  // A derivation, with each step checked.
  Derived(Derivation)
  // assume …: the facts added.
  Assumed(Array[Expr])
  // goal …: the index of the goal in the cell's goals.
  GoalStated(Int32)
}

///|
/// The values given to print since the last call.
pub fn Session::take_printed(self : Session) -> Array[Expr] {
  let out = self.printed.copy()
  self.printed.clear()
  out
}

///|
/// break, continue and return leave the evaluation of their loop or
/// function as errors with these messages, which the loop or the call
/// catches.
let break_signal = "@@break"

///|
let continue_signal = "@@continue"

///|
let return_signal = "@@return"

///|
/// The message of a break, continue or return that found no loop or
/// function to leave.
fn stray_signal(msg : String) -> String {
  if msg == break_signal {
    "break outside a loop"
  } else if msg == continue_signal {
    "continue outside a loop"
  } else if msg == return_signal {
    "return outside a function"
  } else {
    msg
  }
}

///|
pub fn Session::run_stmt(self : Session, st : Stmt) -> Outcome raise EvalError {
  self.top_env = Map([])
  self.owned.clear()
  self.yield_to = None
  self.gen_start = false
  self.run_stmt_kind(st) catch {
    EvalError(msg) => raise EvalError(stray_signal(msg))
  }
}

///|
fn Session::run_stmt_kind(self : Session, st : Stmt) -> Outcome raise EvalError {
  match st.kind {
    Assign(name, rhs) => {
      if constant(name) is Some(_) {
        raise EvalError("cannot assign to the constant '\{name}'")
      }
      let v = settle(self.eval(rhs, self.top_env))
      self.vars[name] = v
      self.facts.remove(name)
      self.funcs.remove(name)
      self.defs_version += 1
      Assigned(name, v)
    }
    FnDef(name, params, body) => {
      if name == "if" {
        raise EvalError("if cannot be redefined")
      }
      self.funcs[name] = (params, body)
      self.defs_version += 1
      self.compiled[name] = compile_fn(params, [], body)
      self.vars.remove(name)
      // A body with loops or statements is not shown.
      if imperative(body) {
        return Defined(name, params, Str("(defined)"))
      }
      // Show the body with the parameters as symbols.
      let env : Map[String, Expr] = Map([])
      for p in params {
        env[p] = Sym(p)
      }
      self.quote_user = true
      let shown = self.eval(body, env) catch { _ => Str("(defined)") }
      self.quote_user = false
      Defined(name, params, shown)
    }
    ExprStmt(e) => Value(settle(self.eval(e, self.top_env)))
    Derive(name, start, steps) => Derived(self.run_derive(name, start, steps))
    Goal(e) => GoalStated(self.run_goal(e, st.line))
    Assume(facts) => Assumed(self.run_assume(facts))
  }
}

///|
/// Whether a body has loops, return, break or continue, or assignments in
/// the body of an if: statements, rather than an expression.
fn imperative(a : Ast) -> Bool {
  match a {
    AFor(_, _, _) | AWhile(_, _) | AReturn(_) | AYield(_) | ABreak | AContinue =>
      true
    ABlock(stmts, false) =>
      stmts.iter().any(s => s is (AAssign(_, _) | AUnpack(_, _)) || imperative(s))
    ABlock(xs, true) | ACall(_, xs) | AList(xs) => xs.iter().any(imperative)
    AAssign(_, x) | AUnpack(_, x) | ANeg(x) | APostfix(_, x) => imperative(x)
    ABin(_, x, y) | AIndex(x, y) => imperative(x) || imperative(y)
    ALambda(_, _) | AComp(_, _, _) | ANum(_) | AStr(_) | AIdent(_) => false
  }
}

///|
/// Arithmetic with high-precision numbers (see @expr.settle_bigfloats).
fn settle(v : Expr) -> Expr raise EvalError {
  @expr.settle_bigfloats(v) catch {
    @expr.BigFloatError(msg) => raise EvalError(msg)
  }
}

///|
pub fn Session::eval(
  self : Session,
  ast : Ast,
  env : Map[String, Expr],
) -> Expr raise EvalError {
  // Kept small: its stack frame is paid at every level of a recursion.
  match ast {
    ACall(name, args) => self.call(name, args, env)
    ABin(op, a, b) => self.eval_bin(op, a, b, env)
    _ => self.eval_other(ast, env)
  }
}

///|
fn Session::eval_bin(
  self : Session,
  op : String,
  a : Ast,
  b : Ast,
  env : Map[String, Expr],
) -> Expr raise EvalError {
  let x = self.eval(a, env)
  binop(op, x, self.eval(b, env))
}

///|
fn Session::eval_other(
  self : Session,
  ast : Ast,
  env : Map[String, Expr],
) -> Expr raise EvalError {
  match ast {
    ANum(s) => num_literal(s)
    AStr(s) => Str(s)
    AIdent(name) => {
      if !self.owned.is_empty() {
        self.disown(name)
      }
      match env.get(name) {
        Some(v) => v
        None =>
          match self.vars.get(name) {
            Some(v) => v
            None =>
              match constant(name) {
                Some(c) => c
                None => Sym(name)
              }
          }
      }
    }
    AList(items) => List(items.map(i => self.eval(i, env)))
    ANeg(a) => negate(self.eval(a, env))
    APostfix(op, a) => postfix_value(op, self.eval(a, env))
    AIndex(a, i) => {
      let v = self.eval(a, env)
      index_value(v, self.eval(i, env))
    }
    ALambda(params, body) => self.make_lambda(ast, params, body, env)
    ABlock(stmts, scoped) => {
      let inner = if scoped { env.copy() } else { env }
      let mut v : Expr = Str("")
      for st in stmts {
        v = self.eval(st, inner)
      }
      // The body of an if or loop that ends with an assignment shows
      // nothing.
      if !scoped && stmts.last() is Some(AAssign(_, _) | AUnpack(_, _)) {
        Str("")
      } else {
        v
      }
    }
    AAssign(name, rhs) =>
      self.assign(name, self.tie_local(name, self.eval(rhs, env)), env)
    AUnpack(names, rhs) => {
      let v = self.eval(rhs, env)
      for i, x in unpack(names, v) {
        self.assign(names[i], x, env) |> ignore
      }
      v
    }
    AFor(vars, iter, body) => {
      self.no_loops_in_display()
      // At top level, a loop through a range runs typed as long as it can.
      if physical_equal(env, self.top_env) &&
        vars.length() == 1 &&
        iter is ACall("range", args) &&
        args.length() >= 1 &&
        args.length() <= 3 &&
        !self.funcs.contains("range") &&
        !env.contains("range") {
        let vals = self.eval_args(args, env)
        match range_bounds(vals) {
          Some((lo, hi, st)) =>
            if self.top_typed_for(ast, vars[0], lo, hi, st, env) is Some(from) {
              count_range(from, hi, st, x => {
                env[vars[0]] = x
                loop_body(() => self.loop_stmt(body, env))
              })
            }
          None =>
            self.each_value(self.apply(Sym("range"), vals), x => {
              env[vars[0]] = x
              loop_body(() => self.loop_stmt(body, env))
            })
        }
        return Str("")
      }
      self.each(iter, env, x => {
        bind_vars(vars, x, env)
        loop_body(() => self.loop_stmt(body, env))
      })
      Str("")
    }
    AWhile(cond, body) => {
      self.no_loops_in_display()
      let mut steps = 0
      if physical_equal(env, self.top_env) {
        match self.top_typed_while(ast, env) {
          Some(done) => steps = done
          None => return Str("")
        }
      }
      while condition(self.eval(cond, env), "while") {
        self.count_step(steps)
        steps += 1
        if !loop_body(() => self.loop_stmt(body, env)) {
          break
        }
      }
      Str("")
    }
    AComp(body, clauses, set) => {
      let inner = env.copy()
      let out : Array[Expr] = []
      self.comprehend(body, clauses, 0, inner, out)
      self.comp_value(out, set)
    }
    ABreak => raise EvalError(break_signal)
    AContinue => raise EvalError(continue_signal)
    AReturn(e) => {
      self.ret_value = self.eval(e, env)
      raise EvalError(return_signal)
    }
    AYield(e) => {
      self.do_yield(self.eval(e, env))
      Str("")
    }
    ABin(op, a, b) => self.eval_bin(op, a, b, env)
    ACall(name, args) => self.call(name, args, env)
  }
}

///|
/// Runs a statement of the body of a loop, whose value is unused: there
/// append(xs, x) adds x to the list in xs in place when xs owns it.
fn Session::loop_stmt(
  self : Session,
  st : Ast,
  env : Map[String, Expr],
) -> Expr raise EvalError {
  match st {
    AAssign(name, ACall("appended" | "prepended" as op, [AIdent(m), x])) if m ==
      name && !self.funcs.contains(op) => {
      let v = self.eval(x, env)
      let scope = if env.contains(name) {
        env
      } else if physical_equal(env, self.top_env) {
        self.vars
      } else {
        return self.eval(st, env)
      }
      let cur = scope.get(name).unwrap_or(Sym(name))
      let owns = self.owned.search_by(o => physical_equal(o.0, scope) &&
        o.1 == name)
      match (cur, owns) {
        (List(xs), Some(k)) if physical_equal(cur, self.owned[k].2) => {
          let v = if physical_equal(scope, self.vars) { settle(v) } else { v }
          if op == "prepended" {
            xs.insert(0, v)
          } else {
            xs.push(v)
          }
        }
        _ => {
          let stored = self.assign(name, self.apply(Sym(op), [cur, v]), env)
          match owns {
            Some(k) => self.owned[k] = (scope, name, stored)
            None => self.owned.push((scope, name, stored))
          }
        }
      }
      Str("")
    }
    ABlock(stmts, false) => {
      for s in stmts {
        self.loop_stmt(s, env) |> ignore
      }
      Str("")
    }
    ACall("if", args) =>
      match self.if_branch(args, env) {
        Take(a) => self.loop_stmt(a, env)
        Value(v) => v
      }
    _ => self.eval(st, env)
  }
}

///|
/// A variable is read: the list it owns may be kept elsewhere.
fn Session::disown(self : Session, name : String) -> Unit {
  self.owned.retain(o => o.1 != name)
}

///|
/// Whether a variable's value may make its name callable (see `callee`).
fn may_call(v : Expr) -> Bool {
  v is (Fn("Lambda", _) | Sym(_))
}

///|
/// Sets a variable: in the scope `env`, or, at top level (in the body of a
/// loop or if), the session's variable.
fn Session::assign(
  self : Session,
  name : String,
  v : Expr,
  env : Map[String, Expr],
) -> Expr raise EvalError {
  if physical_equal(env, self.top_env) && !env.contains(name) {
    if constant(name) is Some(_) {
      raise EvalError("cannot assign to the constant '\{name}'")
    }
    let v = settle(v)
    // A variable that held or now holds a function changes calls.
    if self.funcs.contains(name) ||
      may_call(v) ||
      (self.vars.get(name) is Some(old) && may_call(old)) {
      self.defs_version += 1
    }
    self.vars[name] = v
    self.funcs.remove(name)
    self.compiled.remove(name)
    v
  } else {
    env[name] = v
    v
  }
}

///|
/// The entries of a list for [a, b] = list.
fn unpack(names : Array[String], v : Expr) -> Array[Expr] raise EvalError {
  match v {
    List(xs) if xs.length() == names.length() => xs
    _ =>
      raise EvalError(
        "cannot split \{@expr.to_text(v)} into \{names.length()} values for [\{names.join(", ")}]",
      )
  }
}

///|
/// Loops are not run to show a function's definition.
fn Session::no_loops_in_display(self : Session) -> Unit raise EvalError {
  if self.quote_user {
    raise EvalError("a loop is not shown")
  }
}

///|
/// Runs one pass of a loop's body; false after a break.
fn loop_body(run : () -> Expr raise EvalError) -> Bool raise EvalError {
  let _ = run() catch {
    EvalError(msg) => {
      if msg == break_signal {
        return false
      } else if msg != continue_signal {
        raise EvalError(msg)
      }
      Str("")
    }
  }
  true
}

///|
/// The truth of a loop's or a filter's condition.
fn condition(c : Expr, what : String) -> Bool raise EvalError {
  match bool_of(c) {
    Some(b) => b
    None =>
      raise EvalError(
        "\{what}: the condition \{@expr.to_text(c)} is neither true nor false",
      )
  }
}

///|
/// Counts the passes of a while loop against the step limit.
fn Session::count_step(self : Session, steps : Int) -> Unit raise EvalError {
  if steps == self.max_steps {
    raise EvalError(
      "while: still running after \{steps} steps; maxsteps(oo) lifts the limit",
    )
  }
}

///|
/// Binds the variables of a for to an element: one name, or several for
/// the entries of a list.
fn bind_vars(
  vars : Array[String],
  x : Expr,
  env : Map[String, Expr],
) -> Unit raise EvalError {
  if vars.length() == 1 {
    env[vars[0]] = x
    return
  }
  match x {
    List(xs) if xs.length() == vars.length() =>
      for i, v in vars {
        env[v] = xs[i]
      }
    _ =>
      raise EvalError(
        "for: cannot split \{@expr.to_text(x)} into \{vars.length()} values",
      )
  }
}

///|
/// The integers of range(a), range(a, b) or range(a, b, step), or None
/// if the bounds are not small integers.
fn range_bounds(args : Array[Expr]) -> (Int, Int, Int)? raise EvalError {
  let ints = args.map(a => a.as_int())
  let (lo, hi, st) = match ints {
    [Some(b)] => (1, b, 1)
    [Some(a), Some(b)] => (a, b, 1)
    [Some(a), Some(b), Some(s)] => (a, b, s)
    _ => return None
  }
  if st == 0 {
    raise EvalError("range: the step must not be 0")
  }
  Some((lo, hi, st))
}

///|
/// Calls `f` on each element of a list or range, until it returns false.
/// A range a..b is counted through, not built.
fn Session::each(
  self : Session,
  iter : Ast,
  env : Map[String, Expr],
  f : (Expr) -> Bool raise EvalError,
) -> Unit raise EvalError {
  if iter is ACall("range", args) &&
    args.length() >= 1 &&
    args.length() <= 3 &&
    !self.funcs.contains("range") &&
    !env.contains("range") {
    match range_bounds(self.eval_args(args, env)) {
      Some((lo, hi, st)) => {
        count_range(lo, hi, st, f)
        return
      }
      None => ()
    }
  }
  self.each_value(self.eval(iter, env), f)
}

///|
fn count_range(
  lo : Int,
  hi : Int,
  st : Int,
  f : (Expr) -> Bool raise EvalError,
) -> Unit raise EvalError {
  let mut i = lo
  while (st > 0 && i <= hi) || (st < 0 && i >= hi) {
    if !f(Expr::int(i)) {
      return
    }
    i += st
  }
}

///|
fn Session::comprehend(
  self : Session,
  body : Ast,
  clauses : Array[Clause],
  k : Int,
  env : Map[String, Expr],
  out : Array[Expr],
) -> Unit raise EvalError {
  if k == clauses.length() {
    out.push(self.eval(body, env))
    return
  }
  match clauses[k] {
    CFor(vars, iter) =>
      self.each(iter, env, x => {
        bind_vars(vars, x, env)
        self.comprehend(body, clauses, k + 1, env, out)
        true
      })
    CIf(c) =>
      if condition(self.eval(c, env), "if") {
        self.comprehend(body, clauses, k + 1, env, out)
      }
  }
}

///|
/// A comprehension's elements as a list, or as a set: sorted, each once.
fn Session::comp_value(
  self : Session,
  out : Array[Expr],
  set : Bool,
) -> Expr raise EvalError {
  if set {
    self.builtin("union", [List(out)])
  } else {
    List(out)
  }
}

///|
/// x! or the transpose M'.
fn postfix_value(op : String, v : Expr) -> Expr raise EvalError {
  if op == "!" {
    return @expr.func("factorial", [v])
  }
  match @solve.as_matrix(v) {
    Some(m) => @solve.from_matrix(@solve.transpose(m))
    None => raise EvalError("' (transpose) needs a matrix")
  }
}

///|
/// xs[k], counting from 1 (from the end when negative).
fn index_value(v : Expr, idx : Expr) -> Expr raise EvalError {
  // xs[a..b]
  if (v, idx) is (List(xs), Fn("span", [lo, hi])) {
    match (lo.as_int(), hi.as_int()) {
      (Some(a), Some(b)) => return List(slice_list(xs, a, b))
      _ => raise EvalError("the bounds of a slice must be integers")
    }
  }
  match (v, idx.as_int()) {
    (List(xs), Some(k)) => {
      let j = if k < 0 { xs.length() + k } else { k - 1 }
      if j < 0 || j >= xs.length() {
        raise EvalError("index \{k} out of range (length \{xs.length()})")
      }
      xs[j]
    }
    (List(_), None) => raise EvalError("index must be an integer")
    _ => raise EvalError("only lists can be indexed")
  }
}

///|
fn negate(v : Expr) -> Expr {
  match v {
    List(xs) => List(xs.map(negate))
    Rel(op, a, b) => Rel(op, negate(a), negate(b))
    _ => @expr.neg(v)
  }
}

///|
fn is_list(e : Expr) -> Bool {
  e is List(_)
}

///|
/// Arithmetic with list/matrix semantics.
pub fn binop(op : String, x : Expr, y : Expr) -> Expr raise EvalError {
  // Exact numbers: skip the canonical-form machinery.
  if (x, y) is (Num(a), Num(b)) {
    match op {
      "+" => return Num(a + b)
      "-" => return Num(a - b)
      "*" => return Num(a * b)
      "/" if !b.is_zero() => return Num(a / b)
      "^" if b.is_integer() && !(a.is_zero() && b.sign() < 0) =>
        match b.to_int() {
          Some(k) if k.abs() <= 64 =>
            return Num(if k < 0 { a.pow(-k).inv() } else { a.pow(k) })
          _ => ()
        }
      "<" | "<=" | ">" | ">=" | "!=" => return compare(op, x, y)
      _ => ()
    }
  }
  // Floats, alone or with an exact number: plain double arithmetic, when
  // the result is finite (overflow and 0/0 take the general path).
  let fl : (Double, Double)? = match (x, y) {
    (Float(a), Float(b)) => Some((a, b))
    (Float(a), Num(b)) => Some((a, b.to_double()))
    (Num(a), Float(b)) => Some((a.to_double(), b))
    _ => None
  }
  if fl is Some((a, b)) {
    let r = match op {
      "+" => a + b
      "-" => a - b
      "*" => a * b
      "/" if b != 0.0 => a / b
      "<" => return Bool(a < b)
      "<=" => return Bool(a <= b)
      ">" => return Bool(a > b)
      ">=" => return Bool(a >= b)
      _ => @double.not_a_number
    }
    if !r.is_nan() && !r.is_inf() {
      return Float(r)
    }
  }
  let v = binop_raw(op, x, y)
  match op {
    "+" | "-" | "*" | "/" | "^" => tidy_complex(v)
    _ => v
  }
}

///|
/// Exact complex numbers come out as a + b*I.
fn tidy_complex(v : Expr) -> Expr {
  match v {
    List(xs) => List(xs.map(tidy_complex))
    Rel(op, a, b) => Rel(op, tidy_complex(a), tidy_complex(b))
    _ => @calc.normalize_complex(v)
  }
}

///|
fn binop_raw(op : String, x : Expr, y : Expr) -> Expr raise EvalError {
  match op {
    "+" | "-" => {
      let f = fn(a : Expr, b : Expr) {
        if op == "+" {
          @expr.add([a, b])
        } else {
          @expr.sub(a, b)
        }
      }
      elementwise(x, y, f)
    }
    "*" =>
      match (@solve.as_matrix(x), @solve.as_matrix(y)) {
        (Some(a), Some(b)) =>
          match @solve.mat_mul(a, b) {
            Some(m) => @solve.from_matrix(m)
            None => raise EvalError("matrix dimensions do not match for *")
          }
        (Some(a), None) if y is List(v) => {
          // matrix * vector
          let col = v.map(c => [c])
          match @solve.mat_mul(a, col) {
            Some(m) => List(m.map(r => r[0]))
            None => raise EvalError("matrix and vector dimensions do not match")
          }
        }
        _ => elementwise(x, y, @expr.mul2)
      }
    "/" =>
      if is_list(y) {
        raise EvalError("cannot divide by a list")
      } else {
        elementwise(x, y, @expr.div)
      }
    "^" =>
      match (@solve.as_matrix(x), y.as_int()) {
        (Some(m), Some(k)) if m.length() == m[0].length() => {
          let base = if k < 0 {
            match @solve.inverse(m) {
              Some(inv) => inv
              None => raise EvalError("matrix is singular")
            }
          } else {
            m
          }
          let mut acc = @solve.identity(m.length())
          for _ in 0..<k.abs() {
            acc = @solve.mat_mul(acc, base).unwrap()
          }
          @solve.from_matrix(acc)
        }
        _ => elementwise(x, y, @expr.pow)
      }
    "=" => Rel("=", x, y)
    _ => compare(op, x, y)
  }
}

///|
fn compare(op : String, x : Expr, y : Expr) -> Expr {
  if (x, y) is (Num(a), Num(b)) {
    let c = a.compare(b)
    return Bool(
      match op {
        "<" => c < 0
        "<=" => c <= 0
        ">" => c > 0
        ">=" => c >= 0
        "!=" => c != 0
        _ => c == 0
      },
    )
  }
  let d = @expr.to_double(@expr.evalf(@expr.sub(x, y)))
  match d {
    Some(v) =>
      if @expr.free_symbols(x).length() == 0 &&
        @expr.free_symbols(y).length() == 0 {
        Bool(
          match op {
            "<" => v < 0.0
            "<=" => v <= 0.0
            ">" => v > 0.0
            ">=" => v >= 0.0
            "!=" => v != 0.0
            _ => v == 0.0
          },
        )
      } else {
        Rel(op, x, y)
      }
    _ => Rel(op, x, y)
  }
}

///|
fn elementwise(
  x : Expr,
  y : Expr,
  f : (Expr, Expr) -> Expr,
) -> Expr raise EvalError {
  match (x, y) {
    (List(a), List(b)) => {
      if a.length() != b.length() {
        raise EvalError("list lengths differ (\{a.length()} vs \{b.length()})")
      }
      let out : Array[Expr] = []
      for i in 0..<a.length() {
        out.push(elementwise(a[i], b[i], f))
      }
      List(out)
    }
    (List(a), _) => {
      let out : Array[Expr] = []
      for v in a {
        out.push(elementwise(v, y, f))
      }
      List(out)
    }
    (_, List(b)) => {
      let out : Array[Expr] = []
      for v in b {
        out.push(elementwise(x, v, f))
      }
      List(out)
    }
    (Rel(op, a, b), _) if !(y is Rel(_, _, _)) => Rel(op, f(a, y), f(b, y))
    (_, Rel(op, a, b)) if !(x is Rel(_, _, _)) => Rel(op, f(x, a), f(x, b))
    (Rel(op, a, b), Rel(_, c, d)) => Rel(op, f(a, c), f(b, d))
    _ => f(x, y)
  }
}

///|
/// A lambda value: `Fn("Lambda", [params, body, code])`. The body is shown
/// and used symbolically (with the parameters as symbols); `code` holds the
/// lambda's number and the values it captured, so that applying it runs its
/// code on the arguments, as a function call does.
fn Session::make_lambda(
  self : Session,
  ast : Ast,
  params : Array[String],
  body : Ast,
  env : Map[String, Expr],
) -> Expr {
  // The lambda keeps the values of the variables it uses.
  self.owned.clear()
  let id = match self.lambda_ids.get(ast) {
    Some(id) => id
    None => {
      let uses : Array[String] = []
      collect_uses(body, params, uses)
      let id = self.lambdas.length()
      self.lambdas.push({
        params,
        body,
        captures: uses,
        variants: Map([]),
        last: None,
      })
      self.lambda_ids[ast] = id
      id
    }
  }
  let code = self.lambdas[id]
  // Captured names are strings, not symbols, so that substitutions into the
  // lambda leave them alone.
  let closure = [Expr::int(id)]
  for n in code.captures {
    match env.get(n) {
      Some(v) => {
        closure.push(Str(n))
        closure.push(v)
      }
      None => ()
    }
  }
  // The symbolic body: calls to your functions and undecidable conditions
  // stay as they are; anything that needs actual values falls back to the
  // body as written.
  let inner = env.copy()
  for p in params {
    inner[p] = Sym(p)
  }
  let quoting = self.quote_user
  self.quote_user = true
  let shown = self.eval(body, inner) catch { _ => quote_ast(body) }
  self.quote_user = quoting
  Fn("Lambda", [List(params.map(p => Sym(p))), shown, Fn("closure", closure)])
}

///|
/// A local function that calls itself, as `go` in
/// `{ go(k) = if(k == 0, 1, k go(k - 1)); go(5) }`: when the lambda bound to
/// `name` uses that name, its closure refers to the lambda itself (by a
/// marker that `closure_of` replaces with the lambda when it runs).
fn Session::tie_local(self : Session, name : String, v : Expr) -> Expr {
  guard v is Fn("Lambda", [ps, shown, Fn("closure", [id, .. caps])]) &&
    self.lambdas.get(id.as_int().unwrap_or(-1)) is Some(code) &&
    code.captures.contains(name) &&
    !code.params.contains(name) else {
    return v
  }
  let out = [id]
  for i = 0; i + 1 < caps.length(); i = i + 2 {
    if caps[i] != Str(name) {
      out.push(caps[i])
      out.push(caps[i + 1])
    }
  }
  out.push(Str(name))
  out.push(Fn("self", []))
  Fn("Lambda", [ps, shown, Fn("closure", out)])
}

///|
/// A call to a lambda, shown symbolically: the lambda's body with the
/// arguments in place, except for a local function that calls itself, whose
/// call stays a call.
fn shown_call(name : String, f : Expr, vals : Array[Expr]) -> Expr raise EvalError {
  if f is Fn("Lambda", [_, _, Fn("closure", caps)]) &&
    caps.contains(Fn("self", [])) {
    return Fn(name, vals)
  }
  apply_lambda(f, vals)
}

///|
/// Applies a lambda by substituting the arguments into its symbolic body.
/// Lambdas made by the evaluator run their code instead (`Session::apply`).
pub fn apply_lambda(lam : Expr, args : Array[Expr]) -> Expr raise EvalError {
  guard lam is Fn("Lambda", [List(params), body, ..]) else {
    raise EvalError("not a function")
  }
  if params.length() != args.length() {
    raise EvalError(
      "function expects \{params.length()} argument(s), got \{args.length()}",
    )
  }
  let m : Map[String, Expr] = Map([])
  for i, p in params {
    match p {
      Sym(s) => m[s] = args[i]
      _ => ()
    }
  }
  @expr.subs_map(body, m)
}

///|
/// What a function body evaluates to, when its last step is a call: the
/// call is returned instead of made, so that `Session::invoke` runs it in a
/// loop (tail-call elimination) rather than nesting it.
priv enum Tail {
  Done(Expr)
  CallFn(String, Array[Expr])
  CallLambda(Expr, Array[Expr])
  // A function you defined, resolved by a call site (see fast.mbt).
  CallCompiled(CompiledFn, Array[Expr])
}

///|
/// Is `name`, in this scope, a lambda or the name of a function?
fn Session::callee(
  self : Session,
  name : String,
  env : Map[String, Expr],
) -> Expr? {
  let v = match env.get(name) {
    Some(v) => Some(v)
    None => self.vars.get(name)
  }
  match v {
    Some(Fn("Lambda", _) as lam) => Some(lam)
    // A parameter holding a function's name: f(acc, x) with f = max.
    Some(Sym(other) as f) if other != name &&
      (self.funcs.contains(other) || is_call_name(other)) => Some(f)
    _ => None
  }
}

///|
/// What `if(c, a, b)` comes to: the branch to evaluate, or a value.
priv enum Branch {
  Take(Ast)
  Value(Expr)
}

///|
fn Session::if_branch(
  self : Session,
  args : Array[Ast],
  env : Map[String, Expr],
) -> Branch raise EvalError {
  if args.length() != 3 && args.length() != 2 {
    raise EvalError("if expects 2 or 3 arguments: if(condition, then, else)")
  }
  let c = self.eval(args[0], env)
  match bool_of(c) {
    Some(true) => Take(args[1])
    Some(false) =>
      if args.length() == 3 {
        Take(args[2])
      } else {
        Value(Str(""))
      }
    None =>
      if self.quote_user {
        let rest = args[1:].to_owned().map(a => self.eval(a, env))
        Value(Fn("if", [c, ..rest]))
      } else {
        raise EvalError("if: cannot decide the condition \{@expr.to_text(c)}")
      }
  }
}

///|
fn Session::eval_args(
  self : Session,
  args : Array[Ast],
  env : Map[String, Expr],
) -> Array[Expr] raise EvalError {
  let out = Array::new(capacity=args.length())
  for a in args {
    out.push(self.eval(a, env))
  }
  out
}

///|
/// Calls a function you defined, or a lambda, on evaluated arguments.
/// Tail calls are run in a loop, so tail recursion does not use up depth.
fn Session::invoke(
  self : Session,
  fname : String,
  lam : Expr?,
  vals : Array[Expr],
) -> Expr raise EvalError {
  if self.depth >= max_depth {
    raise EvalError(
      "maximum recursion depth (\{max_depth}) exceeded in '\{fname}'; a function whose recursive call is its last step (a tail call) has no limit, and fold, nest and while loop without recursion",
    )
  }
  let first = match lam {
    None => CallFn(fname, vals)
    Some(f) => CallLambda(f, vals)
  }
  self.run_calls(fname, first)
}

///|
/// A function you defined, already compiled, on evaluated arguments.
fn Session::call_compiled(
  self : Session,
  fname : String,
  cf : CompiledFn,
  vals : Array[Expr],
) -> Expr raise EvalError {
  if self.depth >= max_depth {
    raise EvalError(
      "maximum recursion depth (\{max_depth}) exceeded in '\{fname}'; a function whose recursive call is its last step (a tail call) has no limit, and fold, nest and while loop without recursion",
    )
  }
  check_arity(fname, cf, vals)
  self.run_calls(fname, CallCompiled(cf, vals))
}

///|
fn check_arity(
  fname : String,
  cf : CompiledFn,
  vals : Array[Expr],
) -> Unit raise EvalError {
  if cf.nparams != vals.length() {
    raise EvalError(
      "\{fname} expects \{cf.nparams} argument(s), got \{vals.length()}",
    )
  }
}

///|
/// Runs a call and the calls in tail position it leads to, in a loop.
fn Session::run_calls(
  self : Session,
  fname : String,
  first : Tail,
) -> Expr raise EvalError {
  self.depth += 1
  defer {
    self.depth -= 1
  }
  let mut next = first
  let mut steps = 0
  for ;; {
    next = self.step(next)
    if next is Done(v) {
      break v
    }
    steps += 1
    if steps == self.max_steps {
      raise EvalError(
        "'\{fname}' made \{steps} tail calls without returning; maxsteps(oo) lifts the limit",
      )
    }
  }
}

///|
/// Runs one call (`CallFn` or `CallLambda`) up to its own tail call, on the
/// function's compiled body.
fn Session::step(self : Session, call : Tail) -> Tail raise EvalError {
  match call {
    Done(_) => call
    CallFn(fname, vals) => {
      guard self.funcs.get(fname) is Some((params, body)) else {
        return Done(self.builtin_call(fname, vals))
      }
      let cf = match self.compiled.get(fname) {
        Some(c) => c
        None => {
          let c = compile_fn(params, [], body)
          self.compiled[fname] = c
          c
        }
      }
      if cf.nparams != vals.length() {
        raise EvalError(
          "\{fname} expects \{cf.nparams} argument(s), got \{vals.length()}",
        )
      }
      if self.generator_call(cf, Sym(fname), vals) is Some(it) {
        return Done(it)
      }
      self.run_body(cf, frame_for(vals, cf))
    }
    CallCompiled(cf, vals) => self.run_body(cf, frame_for(vals, cf))
    CallLambda(Sym(fname), vals) => CallFn(fname, vals)
    CallLambda(f, vals) =>
      match self.closure_of(f, vals) {
        Some((cf, frame)) =>
          match self.generator_call(cf, f, vals) {
            Some(it) => Done(it)
            None => self.run_body(cf, frame_for(frame, cf))
          }
        None => Done(apply_lambda(f, vals))
      }
  }
}

///|
/// Runs a compiled body: a `return` gives the function's value, and a
/// break or continue cannot leave it.
fn Session::run_body(
  self : Session,
  cf : CompiledFn,
  frame : Array[Expr],
) -> Tail raise EvalError {
  self.exec_tail(cf.body, frame, cf) catch {
    EvalError(msg) =>
      if msg == return_signal {
        Done(self.ret_value)
      } else {
        raise EvalError(stray_signal(msg))
      }
  }
}

///|
/// The compiled code of a lambda value made by the evaluator, and the
/// values it runs on: the arguments, then what the lambda captured.
fn Session::closure_of(
  self : Session,
  f : Expr,
  vals : Array[Expr],
) -> (CompiledFn, Array[Expr])? raise EvalError {
  guard f is Fn("Lambda", [_, _, Fn("closure", [id, .. captured])]) &&
    self.lambdas.get(id.as_int().unwrap_or(-1)) is Some(code) else {
    return None
  }
  if code.params.length() != vals.length() {
    raise EvalError(
      "the function expects \{code.params.length()} argument(s), got \{vals.length()}",
    )
  }
  // The frame: the arguments, then the captured values.
  let frame = vals.copy()
  for i = 1; i < captured.length(); i = i + 2 {
    // A local function's reference to itself (see `tie_local`).
    frame.push(if captured[i] is Fn("self", []) { f } else { captured[i] })
  }
  // Most lambdas always capture the same names: try the last variant used
  // before building a key.
  if code.last is Some(c) && same_names(c.slots, c.nparams, captured) {
    return Some((c, frame))
  }
  let names : Array[String] = []
  for i = 0; i + 1 < captured.length(); i = i + 2 {
    names.push(if captured[i] is Str(n) { n } else { "" })
  }
  let key = names.join(",")
  let cf = match code.variants.get(key) {
    Some(c) => c
    None => {
      let c = compile_fn(code.params, names, code.body)
      code.variants[key] = c
      c
    }
  }
  code.last = Some(cf)
  Some((cf, frame))
}

///|
fn same_names(
  slots : Array[String],
  from : Int32,
  captured : ArrayView[Expr],
) -> Bool {
  if (slots.length() - from) * 2 != captured.length() {
    return false
  }
  for i = from, j = 0; i < slots.length(); i = i + 1, j = j + 2 {
    guard captured[j] is Str(n) && n == slots[i] else { return false }
  }
  true
}

///|
/// A builtin called by name on evaluated arguments (as map(sin, xs) does).
fn Session::builtin_call(
  self : Session,
  name : String,
  vals : Array[Expr],
) -> Expr raise EvalError {
  let asts = vals.mapi((i, _) => Ast::AIdent("__arg\{i}"))
  let env : Map[String, Expr] = Map([])
  for i, a in vals {
    env["__arg\{i}"] = a
  }
  self.call(name, asts, env)
}

///|
fn Session::call(
  self : Session,
  name : String,
  args : Array[Ast],
  env : Map[String, Expr],
) -> Expr raise EvalError {
  // A local variable (a parameter, or a block's local function) comes
  // before a function of the same name.
  if self.funcs.contains(name) && !env.contains(name) {
    if name == "if" || !self.quote_user {
      return self.invoke(name, None, self.eval_args(args, env))
    }
    return Fn(name, self.eval_args(args, env))
  }
  if name == "if" {
    return match self.if_branch(args, env) {
      Take(b) => self.eval(b, env)
      Value(v) => v
    }
  }
  self.call_other(name, args, env)
}

///|
fn Session::call_other(
  self : Session,
  name : String,
  args : Array[Ast],
  env : Map[String, Expr],
) -> Expr raise EvalError {
  // diff(f(x), x) where x is a parameter with a value: differentiate in x,
  // then put the value in. A parameter bound to a symbol, as in
  // v -> diff(f, v), names the variable instead.
  if args.length() >= 2 && is_calculus_name(name) && args[1] is AIdent(v) {
    match env.get(v) {
      Some(val) if !(val is Sym(_)) => {
        let inner = env.copy()
        inner.remove(v)
        let r = self.call_other(name, args, inner)
        return self.builtin("subs", [r, Rel("=", Sym(v), val)])
      }
      _ => ()
    }
  }
  // In a derivation, calculus stays inert: integrate(f, x) is Integral(f, x).
  if self.hold && is_held_name(name) {
    match held_form(name, self.eval_args(args, env)) {
      Some(v) => return v
      None => ()
    }
  }
  // Lazy forms first.
  match self.lazy_builtin(name, args, env) {
    Some(v) => return v
    None => ()
  }
  match self.callee(name, env) {
    Some(f) => {
      let vals = self.eval_args(args, env)
      if f is Fn("Lambda", [_, _, Fn("closure", _)]) && self.quote_user {
        // Shown symbolically, as with calls to your functions.
        return shown_call(name, f, vals)
      }
      return self.invoke(name, Some(f), vals)
    }
    None => ()
  }
  self.builtin(name, self.eval_args(args, env))
}
