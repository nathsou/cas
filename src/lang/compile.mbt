// Compilation of function bodies.
//
// A function you define, or a lambda, is compiled once into `Code`: a tree
// in which parameters are numbered slots of an array (instead of names
// looked up in a map built at every call), literals are already numbers,
// constants are resolved, and `if` is its own node. Calling the function
// runs that tree on an array of argument values. Calls in tail position
// are returned to `Session::invoke` instead of nesting, as in the
// interpreter. Names of other functions are still resolved when the call
// runs, so that redefining a function affects those that call it.

///|
priv enum Code {
  KConst(Expr)
  KSlot(Int32)
  KGlobal(String)
  KBin(String, Code, Code)
  KNeg(Code)
  KList(Array[Code])
  KIndex(Code, Code)
  KPostfix(String, Code)
  KIf(Code, Code, Code?)
  // A call by name: a function you defined, a lambda in a variable, or a
  // builtin, whichever the name means when the call runs.
  KCall(String, Array[Code])
  // A call through a parameter that holds a function: f(acc, x).
  KCallSlot(Int32, String, Array[Code])
  // A block: its local values, each stored in its slot (or dropped, for
  // -1), then its result.
  KBlock(Array[(Int32, String, Code)], Code)
  // Anything else (lambdas, builtins that take their arguments
  // unevaluated) goes through the interpreter, with the variables in scope
  // (name and slot).
  KAst(Ast, Array[(String, Int32)])
}

///|
/// A compiled body; `slots` names the values of the array it runs on.
struct CompiledFn {
  slots : Array[String]
  nparams : Int32
  // Size of the frame: the slots, then the local variables of blocks.
  nframe : Int32
  body : Code
}

///|
/// Builtins that see their arguments unevaluated (see `lazy_builtin`).
fn is_lazy_name(name : String) -> Bool {
  match name {
    "help" | "clear" | "unset" | "seq" | "table" | "sum" | "product" => true
    _ => false
  }
}

///|
fn compile_fn(
  params : Array[String],
  extra : Array[String],
  body : Ast,
) -> CompiledFn {
  let slots = params + extra
  let next = Ref(slots.length())
  let body = compile_code(body, slots.mapi((i, n) => (n, i)), next)
  { slots, nparams: params.length(), nframe: next.val, body }
}

///|
fn slot_of(scope : Array[(String, Int32)], name : String) -> Int32? {
  // The last binding wins, as with a map built in order.
  for i = scope.length() - 1; i >= 0; i = i - 1 {
    if scope[i].0 == name {
      return Some(scope[i].1)
    }
  }
  None
}

///|
/// Builtins whose second argument is the variable of the operation, as in
/// diff(f(x), x). When that variable is a parameter with a value, as in
/// df(x) = diff(f(x), x) called as df(2), the operation is done on the
/// symbol and the value substituted afterwards (see `Session::call_other`).
fn is_calculus_name(name : String) -> Bool {
  match name {
    "diff"
    | "D"
    | "derivative"
    | "integrate"
    | "int"
    | "integral"
    | "series"
    | "taylor"
    | "limit"
    | "lim"
    | "laurent"
    | "residue" => true
    _ => false
  }
}

///|
fn compile_code(
  ast : Ast,
  slots : Array[(String, Int32)],
  next : Ref[Int32],
) -> Code {
  let go = a => compile_code(a, slots, next)
  match ast {
    ANum(s) => KConst(num_literal(s)) catch { _ => KAst(ast, slots) }
    AStr(s) => KConst(Str(s))
    AIdent(name) =>
      match slot_of(slots, name) {
        Some(i) => KSlot(i)
        None =>
          match constant(name) {
            // Constants cannot be assigned to, so they are fixed.
            Some(c) => KConst(c)
            None => KGlobal(name)
          }
      }
    ABin(op, a, b) => KBin(op, go(a), go(b))
    ANeg(a) => KNeg(go(a))
    AList(xs) => KList(xs.map(go))
    AIndex(a, i) => KIndex(go(a), go(i))
    APostfix(op, a) => KPostfix(op, go(a))
    ACall("if", [c, a]) => KIf(go(c), go(a), None)
    ACall("if", [c, a, b]) => KIf(go(c), go(a), Some(go(b)))
    ACall("if", _) => KAst(ast, slots)
    ACall(name, args) =>
      match slot_of(slots, name) {
        Some(i) => KCallSlot(i, name, args.map(go))
        None =>
          if is_lazy_name(name) ||
            (args.length() >= 2 &&
            is_calculus_name(name) &&
            args[1] is AIdent(v) &&
            slot_of(slots, v) is Some(_)) {
            KAst(ast, slots)
          } else {
            KCall(name, args.map(go))
          }
      }
    ALambda(_, _) => KAst(ast, slots)
    ABlock(items, result) => {
      let scope = slots.copy()
      let out : Array[(Int32, String, Code)] = []
      for item in items {
        let code = compile_code(item.1, scope, next)
        if item.0 == "" {
          out.push((-1, "", code))
        } else {
          let i = next.val
          next.val += 1
          scope.push((item.0, i))
          out.push((i, item.0, code))
        }
      }
      KBlock(out, compile_code(result, scope, next))
    }
  }
}

///|
fn Session::global(self : Session, name : String) -> Expr {
  match self.vars.get(name) {
    Some(v) => v
    None => Sym(name)
  }
}

///|
fn Session::exec_args(
  self : Session,
  args : Array[Code],
  frame : Array[Expr],
  f : CompiledFn,
) -> Array[Expr] raise EvalError {
  let out = Array::new(capacity=args.length())
  for a in args {
    out.push(self.exec(a, frame, f))
  }
  out
}

///|
/// The value of a compiled body on the values in `frame`.
fn Session::exec(
  self : Session,
  code : Code,
  frame : Array[Expr],
  f : CompiledFn,
) -> Expr raise EvalError {
  match code {
    KConst(v) => v
    KSlot(i) => frame[i]
    KGlobal(name) => self.global(name)
    KBin(op, a, b) => {
      let x = self.exec(a, frame, f)
      binop(op, x, self.exec(b, frame, f))
    }
    KCall(name, args) => self.exec_call(name, args, frame, f)
    KIf(c, a, b) =>
      match self.exec_branch(c, a, b, frame, f) {
        Ok(branch) => self.exec(branch, frame, f)
        Err(v) => v
      }
    _ => self.exec_other(code, frame, f)
  }
}

///|
fn Session::exec_other(
  self : Session,
  code : Code,
  frame : Array[Expr],
  f : CompiledFn,
) -> Expr raise EvalError {
  match code {
    KNeg(a) => negate(self.exec(a, frame, f))
    KList(xs) => List(self.exec_args(xs, frame, f))
    KIndex(a, i) => {
      let v = self.exec(a, frame, f)
      index_value(v, self.exec(i, frame, f))
    }
    KPostfix(op, a) => postfix_value(op, self.exec(a, frame, f))
    KCallSlot(i, name, args) => {
      let vals = self.exec_args(args, frame, f)
      self.call_value(frame[i], name, vals)
    }
    KBlock(items, result) => {
      self.exec_locals(items, frame, f)
      self.exec(result, frame, f)
    }
    KAst(ast, scope) => self.eval(ast, frame_env(frame, scope))
    _ => self.exec(code, frame, f)
  }
}

///|
/// Stores the local values of a block in their slots.
fn Session::exec_locals(
  self : Session,
  items : Array[(Int32, String, Code)],
  frame : Array[Expr],
  f : CompiledFn,
) -> Unit raise EvalError {
  for item in items {
    let v = self.exec(item.2, frame, f)
    if item.0 >= 0 {
      frame[item.0] = self.tie_local(item.1, v)
    }
  }
}

///|
/// The variables in scope as a map, for the interpreter.
fn frame_env(
  frame : Array[Expr],
  scope : Array[(String, Int32)],
) -> Map[String, Expr] {
  let env : Map[String, Expr] = Map([])
  for item in scope {
    env[item.0] = frame[item.1]
  }
  env
}

///|
/// The frame a compiled body runs on: the values given, with room for the
/// local variables of its blocks.
fn frame_for(vals : Array[Expr], f : CompiledFn) -> Array[Expr] {
  if f.nframe <= vals.length() {
    return vals
  }
  let frame = vals.copy()
  while frame.length() < f.nframe {
    frame.push(@expr.zero)
  }
  frame
}

///|
/// The branch an if takes (Ok), or its value when there is none (Err).
fn Session::exec_branch(
  self : Session,
  c : Code,
  a : Code,
  b : Code?,
  frame : Array[Expr],
  f : CompiledFn,
) -> Result[Code, Expr] raise EvalError {
  let cv = self.exec(c, frame, f)
  match bool_of(cv) {
    Some(true) => Ok(a)
    Some(false) =>
      match b {
        Some(b) => Ok(b)
        None => Err(Str(""))
      }
    None =>
      if self.quote_user {
        let rest = [self.exec(a, frame, f)]
        if b is Some(b) {
          rest.push(self.exec(b, frame, f))
        }
        Err(Fn("if", [cv, ..rest]))
      } else {
        raise EvalError("if: cannot decide the condition \{@expr.to_text(cv)}")
      }
  }
}

///|
/// A call by name, resolved as the interpreter's `Session::call` does.
fn Session::exec_call(
  self : Session,
  name : String,
  args : Array[Code],
  frame : Array[Expr],
  f : CompiledFn,
) -> Expr raise EvalError {
  let vals = self.exec_args(args, frame, f)
  if self.funcs.contains(name) {
    return if self.quote_user {
      Fn(name, vals)
    } else {
      self.invoke(name, None, vals)
    }
  }
  match self.callee(name, Map([])) {
    Some(g) =>
      if g is Fn("Lambda", [_, _, Fn("closure", _)]) && self.quote_user {
        shown_call(name, g, vals)
      } else {
        self.invoke(name, Some(g), vals)
      }
    None => self.builtin(name, vals)
  }
}

///|
/// Calls the value of a parameter: a lambda or a function's name. Anything
/// else stays a symbolic call, as in the interpreter.
fn Session::call_value(
  self : Session,
  v : Expr,
  name : String,
  vals : Array[Expr],
) -> Expr raise EvalError {
  match v {
    Fn("Lambda", _) =>
      if v is Fn("Lambda", [_, _, Fn("closure", _)]) && self.quote_user {
        shown_call(name, v, vals)
      } else {
        self.invoke(name, Some(v), vals)
      }
    Sym(other) if other != name &&
      (self.funcs.contains(other) || is_call_name(other)) =>
      self.invoke(name, Some(v), vals)
    _ => self.builtin(name, vals)
  }
}

///|
/// Runs a compiled body up to a call in tail position, which it returns
/// unmade (see `Session::invoke`).
fn Session::exec_tail(
  self : Session,
  code : Code,
  frame : Array[Expr],
  f : CompiledFn,
) -> Tail raise EvalError {
  let mut code = code
  // The branches of an if, and the result of a block, are in tail position
  // too.
  for ;; {
    match code {
      KIf(c, a, b) =>
        match self.exec_branch(c, a, b, frame, f) {
          Ok(branch) => code = branch
          Err(v) => return Done(v)
        }
      KBlock(items, result) => {
        self.exec_locals(items, frame, f)
        code = result
      }
      _ => break
    }
  }
  if self.quote_user {
    return Done(self.exec(code, frame, f))
  }
  match code {
    KCall(name, args) =>
      if self.funcs.contains(name) {
        CallFn(name, self.exec_args(args, frame, f))
      } else {
        match self.callee(name, Map([])) {
          Some(g) => CallLambda(g, self.exec_args(args, frame, f))
          None => Done(self.builtin(name, self.exec_args(args, frame, f)))
        }
      }
    KCallSlot(i, name, args) => {
      let v = frame[i]
      let vals = self.exec_args(args, frame, f)
      match v {
        Fn("Lambda", _) => CallLambda(v, vals)
        Sym(other) if other != name &&
          (self.funcs.contains(other) || is_call_name(other)) =>
          CallLambda(v, vals)
        _ => Done(self.builtin(name, vals))
      }
    }
    _ => Done(self.exec(code, frame, f))
  }
}
