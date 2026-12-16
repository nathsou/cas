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
  KBin(Op, Code, Code)
  KNeg(Code)
  KList(Array[Code])
  KIndex(Code, Code)
  KPostfix(String, Code)
  KIf(Code, Code, Code?)
  // A call by name: a function you defined, a lambda in a variable, or a
  // builtin, whichever the name means when the call runs.
  KCall(String, Array[Code], Site)
  // A call through a parameter that holds a function: f(acc, x).
  KCallSlot(Int32, String, Array[Code])
  // A block with its own scope: the slots of its variables, set from the
  // values the names have around it, then its statements.
  KBlock(Array[(Int32, Code)], Array[Code])
  // The body of an if, for or while: statements in the scope around them.
  KSeq(Array[Code])
  // name = value, into a slot.
  KAssign(Int32, String, Code)
  // xs = appended(xs, x) as a statement (append(xs, x)): the slot of xs,
  // the slot that holds the list xs owns, x, and whether at the front.
  KPush(Int32, Int32, Code, Bool)
  // A variable that is appended to: reading it gives up its ownership.
  KRead(Int32, Int32)
  KUnpack(Array[Int32], Code)
  // The variables, what they go through, the body, whether it has a break
  // or continue, and what typed.mbt found about it.
  KFor(Array[Int32], Iter, Code, Bool, LoopInfo)
  KWhile(Code, Code, Bool, LoopInfo)
  KComp(Array[KClause], Code, Bool, LoopInfo)
  KBreak
  KContinue
  KReturn(Code)
  KYield(Code)
  // Anything else (lambdas, builtins that take their arguments
  // unevaluated) goes through the interpreter, with the variables in scope
  // (name and slot).
  KAst(Ast, Array[(String, Int32)], Array[Int32])
}

///|
/// What compiling a body keeps track of. `val` is the next free slot.
///
/// append(xs, x) mutates the list in xs when that list is owned: made by
/// an earlier append to xs, and not read since (a read may keep it, as in
/// ys = xs). Each variable appended to has an ownership slot, which holds
/// the list it owns.
priv struct Ctx {
  mut val : Int32
  // The names appended to somewhere in the body.
  appended : Array[String]
  // Slot of such a variable -> its ownership slot.
  owner : Map[Int32, Int32]
  // Whether the value of the code being compiled is unused (a statement).
  mut discard : Bool
}

///|
/// The names that `xs = appended(xs, x)` assigns, anywhere in `a`.
fn self_appends(a : Ast, out : Array[String]) -> Unit {
  let go = x => self_appends(x, out)
  match a {
    AAssign(n, ACall("appended" | "prepended", [AIdent(m), x])) if n == m => {
      if !out.contains(n) {
        out.push(n)
      }
      go(x)
    }
    AAssign(_, x)
    | AUnpack(_, x)
    | ANeg(x)
    | APostfix(_, x)
    | AReturn(x)
    | AYield(x) => go(x)
    ALambda(_, x) => go(x)
    ABlock(xs, _) | ACall(_, xs) | AList(xs) => xs.each(go)
    ABin(_, x, y) | AIndex(x, y) | AWhile(x, y) => {
      go(x)
      go(y)
    }
    AFor(_, x, y) => {
      go(x)
      go(y)
    }
    AComp(x, clauses, _) => {
      go(x)
      for c in clauses {
        match c {
          CFor(_, it) => go(it)
          CIf(c) => go(c)
        }
      }
    }
    ANum(_) | AStr(_) | AIdent(_) | ABreak | AContinue => ()
  }
}

///|
/// Records that `name` has slot `i`: a variable appended to gets its
/// ownership slot.
fn Ctx::bind(self : Ctx, name : String, i : Int32) -> Unit {
  if self.appended.contains(name) && !self.owner.contains(i) {
    self.owner[i] = new_slot(self)
  }
}

///|
/// What a for goes through: a range, counted without building it (unless
/// `range` is redefined when it runs), or a list.
priv enum Iter {
  IRange(Array[Code])
  IValue(Code)
}

///|
priv enum KClause {
  KCFor(Array[Int32], Iter)
  KCIf(Code)
}

///|
/// A compiled body; `slots` names the values of the array it runs on.
struct CompiledFn {
  slots : Array[String]
  nparams : Int32
  // Size of the frame: the slots, then the local variables of blocks.
  nframe : Int32
  body : Code
  // Whether the body yields: a call gives an iterator (see iter.mbt).
  generator : Bool
}

///|
/// Builtins that see their arguments unevaluated (see `lazy_builtin`).
fn is_lazy_name(name : String) -> Bool {
  match name {
    "help"
    | "clear"
    | "unset"
    | "seq"
    | "table"
    | "sum"
    | "product"
    | "hold" => true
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
  let generator = has_yield(body)
  let appended : Array[String] = []
  self_appends(body, appended)
  let next : Ctx = {
    val: slots.length(),
    appended,
    owner: Map([]),
    discard: false,
  }
  let scope = slots.mapi((i, n) => (n, i))
  for item in scope {
    next.bind(item.0, item.1)
  }
  // A body that assigns variables (in the body of an if, for or while) is
  // a block: its variables get slots.
  let body = if assigned_names([body]).is_empty() {
    compile_code(body, scope, next)
  } else {
    compile_code(ABlock([body], true), scope, next)
  }
  {
    slots,
    nparams: params.length(),
    nframe: next.val,
    body,
    generator,
  }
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
/// Compiles `ast` as a statement, whose value is unused when `discard`.
fn compile_stmt(
  ast : Ast,
  slots : Array[(String, Int32)],
  next : Ctx,
  discard : Bool,
) -> Code {
  next.discard = discard
  compile_code(ast, slots, next)
}

///|
/// Compiles statements: all but the last are unused; the last is used as
/// the code around them is.
fn compile_stmts(
  stmts : Array[Ast],
  slots : Array[(String, Int32)],
  next : Ctx,
  discard : Bool,
) -> Array[Code] {
  stmts.mapi((k, st) => {
    compile_stmt(st, slots, next, discard || k + 1 < stmts.length())
  })
}

///|
/// The variables in scope that the interpreter is given: those that own a
/// list give up their ownership.
fn kast(ast : Ast, slots : Array[(String, Int32)], next : Ctx) -> Code {
  let owned : Array[Int32] = []
  for item in slots {
    if next.owner.get(item.1) is Some(o) {
      owned.push(o)
    }
  }
  KAst(ast, slots.copy(), owned)
}

///|
fn compile_code(
  ast : Ast,
  slots : Array[(String, Int32)],
  next : Ctx,
) -> Code {
  let discard = next.discard
  next.discard = false
  let go = a => compile_code(a, slots, next)
  match ast {
    ANum(s) => KConst(num_literal(s)) catch { _ => kast(ast, slots, next) }
    AStr(s) => KConst(Str(s))
    AIdent(name) =>
      match slot_of(slots, name) {
        Some(i) =>
          match next.owner.get(i) {
            Some(o) => KRead(i, o)
            None => KSlot(i)
          }
        None =>
          match constant(name) {
            // Constants cannot be assigned to, so they are fixed.
            Some(c) => KConst(c)
            None => KGlobal(name)
          }
      }
    ABin(op, a, b) => KBin(op_of(op), go(a), go(b))
    ANeg(a) => KNeg(go(a))
    AList(xs) => KList(xs.map(go))
    AIndex(a, i) => KIndex(go(a), go(i))
    APostfix(op, a) => KPostfix(op, go(a))
    ACall("if", [c, a]) =>
      KIf(go(c), compile_stmt(a, slots, next, discard), None)
    ACall("if", [c, a, b]) => {
      let cc = go(c)
      let ca = compile_stmt(a, slots, next, discard)
      KIf(cc, ca, Some(compile_stmt(b, slots, next, discard)))
    }
    ACall("if", _) => kast(ast, slots, next)
    ACall(name, args) =>
      match slot_of(slots, name) {
        Some(i) => KCallSlot(i, name, args.map(go))
        None =>
          if is_lazy_name(name) ||
            (args.length() >= 2 &&
            is_calculus_name(name) &&
            args[1] is AIdent(v) &&
            slot_of(slots, v) is Some(_)) {
            kast(ast, slots, next)
          } else {
            KCall(name, args.map(go), new_site())
          }
      }
    ALambda(_, _) => kast(ast, slots, next)
    ABlock(stmts, true) => {
      // Each variable the block assigns gets a slot, set on entry to the
      // value the name has around the block.
      let scope = slots.copy()
      let inits : Array[(Int32, Code)] = []
      for name in assigned_names(stmts) {
        let i = new_slot(next)
        inits.push((i, compile_code(AIdent(name), slots, next)))
        scope.push((name, i))
        next.bind(name, i)
      }
      KBlock(inits, compile_stmts(stmts, scope, next, discard))
    }
    ABlock(stmts, false) => KSeq(compile_stmts(stmts, slots, next, discard))
    AAssign(name, ACall("appended" | "prepended" as op, [AIdent(m), x])) if discard &&
      m == name &&
      slot_of(slots, name) is Some(i) &&
      next.owner.get(i) is Some(o) => KPush(i, o, go(x), op == "prepended")
    AAssign(name, rhs) => {
      let code = go(rhs)
      KAssign(slot_for(slots, name, next), name, code)
    }
    AUnpack(names, rhs) => {
      let code = go(rhs)
      KUnpack(names.map(n => slot_for(slots, n, next)), code)
    }
    AFor(vars, iter, body) => {
      let it = compile_iter(iter, slots, next)
      let vs = vars.map(v => slot_for(slots, v, next))
      KFor(
        vs,
        it,
        compile_stmt(body, slots, next, true),
        has_jump(body),
        new_loop_info(),
      )
    }
    AWhile(c, body) => {
      let cc = go(c)
      KWhile(
        cc,
        compile_stmt(body, slots, next, true),
        has_jump(body),
        new_loop_info(),
      )
    }
    AComp(body, clauses, set) => {
      // The variables of a comprehension are its own.
      let scope = slots.copy()
      let out : Array[KClause] = []
      for c in clauses {
        match c {
          CFor(vars, iter) => {
            let it = compile_iter(iter, scope, next)
            let vs : Array[Int32] = []
            for v in vars {
              let i = new_slot(next)
              scope.push((v, i))
              next.bind(v, i)
              vs.push(i)
            }
            out.push(KCFor(vs, it))
          }
          CIf(c) => out.push(KCIf(compile_code(c, scope, next)))
        }
      }
      KComp(out, compile_code(body, scope, next), set, new_loop_info())
    }
    ABreak => KBreak
    AContinue => KContinue
    AReturn(e) => KReturn(go(e))
    AYield(e) => KYield(go(e))
  }
}

///|
fn new_slot(next : Ctx) -> Int32 {
  let i = next.val
  next.val += 1
  i
}

///|
/// The slot a name is assigned to: its slot in scope, or a new one.
fn slot_for(
  scope : Array[(String, Int32)],
  name : String,
  next : Ctx,
) -> Int32 {
  match slot_of(scope, name) {
    Some(i) => i
    None => {
      let i = new_slot(next)
      scope.push((name, i))
      next.bind(name, i)
      i
    }
  }
}

///|
fn compile_iter(
  iter : Ast,
  scope : Array[(String, Int32)],
  next : Ctx,
) -> Iter {
  match iter {
    ACall("range", args) if args.length() >= 1 &&
      args.length() <= 3 &&
      slot_of(scope, "range") is None =>
      IRange(args.map(a => compile_code(a, scope, next)))
    _ => IValue(compile_code(iter, scope, next))
  }
}

///|
/// The names that statements assign in their scope: by `=` and as the
/// variables of a for, also in the bodies of if, for and while, but not in
/// blocks, lambdas and comprehensions, which have their own scope.
fn assigned_names(stmts : Array[Ast]) -> Array[String] {
  let out : Array[String] = []
  fn add(n : String) {
    if !out.contains(n) {
      out.push(n)
    }
  }
  fn walk(a : Ast) {
    match a {
      AAssign(n, rhs) => {
        walk(rhs)
        add(n)
      }
      AUnpack(ns, rhs) => {
        walk(rhs)
        ns.each(add)
      }
      AFor(vars, iter, body) => {
        walk(iter)
        vars.each(add)
        walk(body)
      }
      ABlock(xs, false) | ACall(_, xs) | AList(xs) => xs.each(walk)
      AWhile(x, y) | ABin(_, x, y) | AIndex(x, y) => {
        walk(x)
        walk(y)
      }
      ANeg(x) | APostfix(_, x) | AReturn(x) | AYield(x) => walk(x)
      ABlock(_, true) | ALambda(_, _) | AComp(_, _, _) => ()
      ANum(_) | AStr(_) | AIdent(_) | ABreak | AContinue => ()
    }
  }
  stmts.each(walk)
  out
}

///|
/// A loop at top level compiled on slots for `names`, for a typed run
/// only: the code and the size of its frame.
fn compile_loop(names : Array[String], ast : Ast) -> (Code, Int) {
  let scope = names.mapi((i, n) => (n, i))
  let next : Ctx = {
    val: names.length(),
    appended: [],
    owner: Map([]),
    discard: true,
  }
  let code = compile_code(ast, scope, next)
  (code, next.val)
}

///|
fn Session::global(self : Session, name : String) -> Expr {
  if !self.owned.is_empty() {
    self.disown(name)
  }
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
      arith(op, x, self.exec(b, frame, f))
    }
    KCall(name, args, site) => self.exec_call(name, args, site, frame, f)
    KIf(c, a, b) => self.exec(self.branch(c, a, b, frame, f), frame, f)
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
    KBlock(inits, stmts) => {
      self.exec_inits(inits, frame, f)
      self.exec_stmts(stmts, frame, f)
    }
    KSeq(stmts) => {
      let v = self.exec_stmts(stmts, frame, f)
      if stmts.last() is Some(KAssign(_, _, _) | KUnpack(_, _) | KPush(_, _, _, _)) {
        Str("")
      } else {
        v
      }
    }
    KUnpack(slots, c) => {
      let v = self.exec(c, frame, f)
      guard v is List(xs) && xs.length() == slots.length() else {
        raise EvalError(
          "cannot split \{@expr.to_text(v)} into \{slots.length()} values",
        )
      }
      for i, s in slots {
        frame[s] = xs[i]
      }
      v
    }
    KAssign(i, name, c) => {
      let v = self.tie_local(name, self.exec(c, frame, f))
      frame[i] = v
      v
    }
    KFor(vs, it, body, jumps, info) => {
      self.no_loops_in_display()
      self.exec_for(vs, it, body, jumps, info, frame, f)
      Str("")
    }
    KWhile(c, body, jumps, info) => {
      self.no_loops_in_display()
      // Typed as long as it can be, then in general from where it stopped.
      guard self.typed_while(info, c, body, frame) is Some(done) else {
        return Str("")
      }
      let mut steps = done
      while condition(self.cond(c, frame, f), "while") {
        self.count_step(steps)
        steps += 1
        if !self.pass(body, jumps, frame, f) {
          break
        }
      }
      Str("")
    }
    KComp(clauses, body, set, info) => {
      let out : Array[Expr] = []
      // A first clause through a range: counted, typed as long as it can
      // be, then in general from where it stopped.
      if clauses[0] is KCFor([v], IRange(args)) && !self.funcs.contains("range") {
        let vals = self.exec_args(args, frame, f)
        match range_bounds(vals) {
          Some((lo, hi, st)) => {
            let mut i = match
              self.typed_comp(info, v, lo, hi, st, clauses, body, frame, out) {
              Some(from) => from
              None => return self.comp_value(out, set)
            }
            while (st > 0 && i <= hi) || (st < 0 && i >= hi) {
              frame[v] = Expr::int(i)
              self.exec_comp(clauses, 1, body, frame, f, out)
              i += st
            }
          }
          None =>
            self.each_value(self.apply(Sym("range"), vals), x => {
              frame[v] = x
              self.exec_comp(clauses, 1, body, frame, f, out)
              true
            })
        }
        return self.comp_value(out, set)
      }
      self.exec_comp(clauses, 0, body, frame, f, out)
      self.comp_value(out, set)
    }
    KBreak => raise EvalError(break_signal)
    KContinue => raise EvalError(continue_signal)
    KReturn(c) => {
      self.ret_value = self.exec(c, frame, f)
      raise EvalError(return_signal)
    }
    KYield(c) => {
      self.do_yield(self.exec(c, frame, f))
      Str("")
    }
    KAst(ast, scope, owned) => {
      for o in owned {
        frame[o] = @expr.zero
      }
      self.eval(ast, frame_env(frame, scope))
    }
    KRead(i, o) => {
      frame[o] = @expr.zero
      frame[i]
    }
    KPush(i, o, c, front) => {
      let x = self.exec(c, frame, f)
      let name = if front { "prepended" } else { "appended" }
      match frame[i] {
        List(xs) as cur if physical_equal(cur, frame[o]) &&
          !self.funcs.contains(name) =>
          if front {
            xs.insert(0, x)
          } else {
            xs.push(x)
          }
        cur => {
          let v = self.apply(Sym(name), [cur, x])
          frame[i] = v
          frame[o] = v
        }
      }
      Str("")
    }
    _ => self.exec(code, frame, f)
  }
}

///|
/// Sets the slots of a block's variables on entry. The values are computed
/// before any is stored, as they are those from around the block.
fn Session::exec_inits(
  self : Session,
  inits : Array[(Int32, Code)],
  frame : Array[Expr],
  f : CompiledFn,
) -> Unit raise EvalError {
  if inits.length() == 1 {
    frame[inits[0].0] = self.exec(inits[0].1, frame, f)
    return
  }
  let vals = inits.map(it => self.exec(it.1, frame, f))
  for k, it in inits {
    frame[it.0] = vals[k]
  }
}

///|
/// Runs statements; the value of the last, or nothing.
fn Session::exec_stmts(
  self : Session,
  stmts : Array[Code],
  frame : Array[Expr],
  f : CompiledFn,
) -> Expr raise EvalError {
  let mut v : Expr = Str("")
  for st in stmts {
    v = self.exec(st, frame, f)
  }
  v
}

///|
fn bind_slots(vs : Array[Int32], x : Expr, frame : Array[Expr]) -> Unit raise EvalError {
  if vs.length() == 1 {
    frame[vs[0]] = x
    return
  }
  match x {
    List(xs) if xs.length() == vs.length() =>
      for i, s in vs {
        frame[s] = xs[i]
      }
    _ =>
      raise EvalError(
        "for: cannot split \{@expr.to_text(x)} into \{vs.length()} values",
      )
  }
}

///|
/// Calls `g` on each element of what a for goes through, until it returns
/// false.
fn Session::exec_each(
  self : Session,
  it : Iter,
  frame : Array[Expr],
  f : CompiledFn,
  g : (Expr) -> Bool raise EvalError,
) -> Unit raise EvalError {
  match it {
    IRange(args) => {
      let vals = self.exec_args(args, frame, f)
      if !self.funcs.contains("range") {
        match range_bounds(vals) {
          Some((lo, hi, st)) => {
            count_range(lo, hi, st, g)
            return
          }
          None => ()
        }
      }
      self.each_value(self.apply(Sym("range"), vals), g)
    }
    IValue(c) => self.each_value(self.exec(c, frame, f), g)
  }
}

///|
fn Session::exec_comp(
  self : Session,
  clauses : Array[KClause],
  k : Int,
  body : Code,
  frame : Array[Expr],
  f : CompiledFn,
  out : Array[Expr],
) -> Unit raise EvalError {
  if k == clauses.length() {
    out.push(self.exec(body, frame, f))
    return
  }
  match clauses[k] {
    KCFor(vs, it) =>
      self.exec_each(it, frame, f, x => {
        bind_slots(vs, x, frame)
        self.exec_comp(clauses, k + 1, body, frame, f, out)
        true
      })
    KCIf(c) =>
      if condition(self.cond(c, frame, f), "if") {
        self.exec_comp(clauses, k + 1, body, frame, f, out)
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
/// The value of a condition: true or false directly when it compares
/// plain numbers with ==, which otherwise makes an equation.
fn Session::cond(
  self : Session,
  c : Code,
  frame : Array[Expr],
  f : CompiledFn,
) -> Expr raise EvalError {
  match c {
    KBin(OEq, a, b) => {
      let x = self.exec(a, frame, f)
      let y = self.exec(b, frame, f)
      match num_eq(x, y) {
        Some(t) => truth_value(t)
        None => binop("=", x, y)
      }
    }
    _ => self.exec(c, frame, f)
  }
}

///|
let no_else : Code = KConst(Str(""))

///|
/// The branch an if takes; when the condition is neither true nor false
/// while a function is shown, the if itself as a constant.
fn Session::branch(
  self : Session,
  c : Code,
  a : Code,
  b : Code?,
  frame : Array[Expr],
  f : CompiledFn,
) -> Code raise EvalError {
  let cv = self.cond(c, frame, f)
  match bool_of(cv) {
    Some(true) => a
    Some(false) =>
      match b {
        Some(b) => b
        None => no_else
      }
    None =>
      if self.quote_user {
        let rest = [self.exec(a, frame, f)]
        if b is Some(b) {
          rest.push(self.exec(b, frame, f))
        }
        KConst(Fn("if", [cv, ..rest]))
      } else {
        raise EvalError("if: cannot decide the condition \{@expr.to_text(cv)}")
      }
  }
}

///|
/// A for loop. A range with one variable is counted in place.
fn Session::exec_for(
  self : Session,
  vs : Array[Int32],
  it : Iter,
  body : Code,
  jumps : Bool,
  info : LoopInfo,
  frame : Array[Expr],
  f : CompiledFn,
) -> Unit raise EvalError {
  if it is IRange(args) && vs.length() == 1 && !self.funcs.contains("range") {
    let vals = self.exec_args(args, frame, f)
    match range_bounds(vals) {
      Some((lo, hi, st)) => {
        let s = vs[0]
        // Typed as long as it can be, then in general from where it stopped.
        guard self.typed_range(info, s, lo, hi, st, body, frame) is Some(from) else {
          return
        }
        let mut i = from
        while (st > 0 && i <= hi) || (st < 0 && i >= hi) {
          frame[s] = Expr::int(i)
          if !self.pass(body, jumps, frame, f) {
            break
          }
          i += st
        }
      }
      None =>
        self.each_value(self.apply(Sym("range"), vals), x => {
          frame[s_of(vs)] = x
          self.pass(body, jumps, frame, f)
        })
    }
    return
  }
  self.exec_each(it, frame, f, x => {
    bind_slots(vs, x, frame)
    self.pass(body, jumps, frame, f)
  })
}

///|
fn s_of(vs : Array[Int32]) -> Int32 {
  vs[0]
}

///|
/// A call by name, resolved as the interpreter's `Session::call` does.
fn Session::exec_call(
  self : Session,
  name : String,
  args : Array[Code],
  site : Site,
  frame : Array[Expr],
  f : CompiledFn,
) -> Expr raise EvalError {
  if site.version != self.defs_version {
    self.resolve(name, site)
  }
  match site.target {
    TUser(cf) if !self.quote_user =>
      return self.call_compiled(name, cf, self.exec_args(args, frame, f))
    TFast(ff) =>
      match args {
        [a] => {
          let x = self.exec(a, frame, f)
          return match fast1(ff, x) {
            Some(v) => v
            None => self.builtin(name, [x])
          }
        }
        [a, b] => {
          let x = self.exec(a, frame, f)
          let y = self.exec(b, frame, f)
          return match fast2(ff, x, y) {
            Some(v) => v
            None => self.builtin(name, [x, y])
          }
        }
        _ => return self.builtin(name, self.exec_args(args, frame, f))
      }
    TBuiltin => return self.builtin(name, self.exec_args(args, frame, f))
    _ => ()
  }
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
      KIf(c, a, b) => code = self.branch(c, a, b, frame, f)
      KBlock(inits, stmts) => {
        self.exec_inits(inits, frame, f)
        if stmts.is_empty() {
          return Done(Str(""))
        }
        for i in 0..<(stmts.length() - 1) {
          self.exec(stmts[i], frame, f) |> ignore
        }
        code = stmts[stmts.length() - 1]
      }
      KSeq(stmts) => {
        if stmts.is_empty() {
          return Done(Str(""))
        }
        if stmts.last() is Some(KAssign(_, _, _) | KUnpack(_, _) | KPush(_, _, _, _)) {
          return Done(self.exec(code, frame, f))
        }
        for i in 0..<(stmts.length() - 1) {
          self.exec(stmts[i], frame, f) |> ignore
        }
        code = stmts[stmts.length() - 1]
      }
      // return in tail position: its value is the function's.
      KReturn(c) => code = c
      _ => break
    }
  }
  if self.quote_user {
    return Done(self.exec(code, frame, f))
  }
  match code {
    KCall(name, args, site) => {
      if site.version != self.defs_version {
        self.resolve(name, site)
      }
      match site.target {
        TUser(cf) => {
          let vals = self.exec_args(args, frame, f)
          check_arity(name, cf, vals)
          return CallCompiled(cf, vals)
        }
        TFast(_) | TBuiltin => return Done(self.exec(code, frame, f))
        _ => ()
      }
      if self.funcs.contains(name) {
        CallFn(name, self.exec_args(args, frame, f))
      } else {
        match self.callee(name, Map([])) {
          Some(g) => CallLambda(g, self.exec_args(args, frame, f))
          None => Done(self.builtin(name, self.exec_args(args, frame, f)))
        }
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
