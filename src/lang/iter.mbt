// Iterators.
//
// A function whose body has `yield` is a generator: calling it gives an
// iterator, a value that stands for the values the body would yield, and
// does not run the body. Going through an iterator (with for, a
// comprehension, or a builtin) runs the body, and each `yield v` hands v
// to the loop's body right away: the values are not stored, and a loop
// that stops early (break, take, first) stops the generator there. So an
// iterator can be infinite, and costs no memory however long it is.
//
// An iterator is the value Fn("iterator", [source, ..]). The source is the
// call of a generator (its name and arguments, shown as `iterator(f(x))`),
// or a lambda followed by its arguments, or one of
// the lazy operations on iterators, tagged with a string: map, select,
// drop, takewhile, enumerate, and the infinite range a..oo.
//
// The body of a generator runs inside the loop that goes through it, as a
// call: `yield` calls the loop's body (the handler of the innermost
// generator running) and returns when it is done. To stop the generator,
// the handler's caller raises a signal that only that generator catches.

///|
/// The loop a running generator yields to.
struct Handler {
  // The body of the loop; false to stop.
  emit : (Expr) -> Bool raise EvalError
  id : Int
  // The handler of the code that runs the loop: a `yield` in that loop's
  // body goes there.
  outer : Handler?
  // An error raised by the loop's body (or a return or break that leaves
  // it), raised again once the generator has stopped.
  mut pending : String?
}

///|
fn stop_signal(id : Int) -> String {
  "@@stop:\{id}"
}

///|
fn is_iterator(v : Expr) -> Bool {
  v is Fn("iterator", _)
}

///|
/// Whether a body yields (not counting the lambdas in it, which are
/// functions of their own).
fn has_yield(a : Ast) -> Bool {
  match a {
    AYield(_) => true
    ALambda(_, _) | ANum(_) | AStr(_) | AIdent(_) | ABreak | AContinue => false
    AAssign(_, x) | AUnpack(_, x) | ANeg(x) | APostfix(_, x) | AReturn(x) =>
      has_yield(x)
    ABlock(xs, _) | ACall(_, xs) | AList(xs) => xs.iter().any(has_yield)
    ABin(_, x, y) | AIndex(x, y) | AWhile(x, y) | AFor(_, x, y) =>
      has_yield(x) || has_yield(y)
    AComp(x, clauses, _) =>
      has_yield(x) ||
      clauses
      .iter()
      .any(c => match c {
        CFor(_, it) => has_yield(it)
        CIf(c) => has_yield(c)
      })
  }
}

///|
/// `yield v`: hands v to the loop going through the running generator.
fn Session::do_yield(self : Session, v : Expr) -> Unit raise EvalError {
  guard self.yield_to is Some(h) else {
    raise EvalError(
      "yield is only possible in the body of a function, which then gives an iterator",
    )
  }
  // A yield in the loop's body is that of the generator running the loop.
  self.yield_to = h.outer
  let go_on = (h.emit)(v) catch {
    EvalError(msg) => {
      self.yield_to = Some(h)
      h.pending = Some(msg)
      raise EvalError(stop_signal(h.id))
    }
  }
  self.yield_to = Some(h)
  if !go_on {
    raise EvalError(stop_signal(h.id))
  }
}

///|
/// Runs a generator on its arguments, giving the values it yields to
/// `emit` until it returns false.
fn Session::run_generator(
  self : Session,
  callee : Expr,
  args : Array[Expr],
  emit : (Expr) -> Bool raise EvalError,
) -> Unit raise EvalError {
  let id = self.gen_count
  self.gen_count += 1
  let saved = self.yield_to
  let h : Handler = { emit, id, outer: saved, pending: None }
  self.yield_to = Some(h)
  self.gen_start = true
  let run = () => match callee {
    Sym(name) => self.invoke(name, None, args)
    _ => self.invoke("lambda", Some(callee), args)
  }
  let _ = run() catch {
    EvalError(msg) => {
      self.yield_to = saved
      self.gen_start = false
      if msg != stop_signal(id) {
        raise EvalError(msg)
      }
      match h.pending {
        Some(m) => raise EvalError(m)
        None => return
      }
    }
  }
  self.yield_to = saved
  self.gen_start = false
}

///|
/// The iterator a generator gives when called, or None to run the body:
/// the call made to go through the iterator (see `run_generator`).
fn Session::generator_call(
  self : Session,
  cf : CompiledFn,
  callee : Expr,
  vals : Array[Expr],
) -> Expr? {
  if !cf.generator {
    return None
  }
  if self.gen_start {
    self.gen_start = false
    return None
  }
  match callee {
    Sym(name) => Some(Fn("iterator", [Fn(name, vals)]))
    _ => Some(Fn("iterator", [callee, ..vals]))
  }
}

///|
/// Calls `f` on each element of a list, a string or an iterator, until it
/// returns false.
fn Session::each_value(
  self : Session,
  v : Expr,
  f : (Expr) -> Bool raise EvalError,
) -> Unit raise EvalError {
  match v {
    List(xs) =>
      for x in xs {
        if !f(x) {
          return
        }
      }
    Str(s) =>
      for c in s {
        if !f(Str(c.to_string())) {
          return
        }
      }
    Fn("iterator", _) => self.iterate(v, f)
    _ =>
      raise EvalError(
        "for: \{@expr.to_text(v)} is not a list, a range or an iterator to go through",
      )
  }
}

///|
/// Goes through an iterator, giving its values to `emit` until it returns
/// false.
fn Session::iterate(
  self : Session,
  it : Expr,
  emit : (Expr) -> Bool raise EvalError,
) -> Unit raise EvalError {
  guard it is Fn("iterator", [source, .. rest]) else {
    self.each_value(it, emit)
    return
  }
  match (source, rest) {
    (Str("map"), [f, src]) => self.each_value(src, x => emit(self.apply(f, [x])))
    (Str("select"), [p, src]) =>
      self.each_value(src, x => if condition(self.apply(p, [x]), "select") {
        emit(x)
      } else {
        true
      })
    (Str("takewhile"), [p, src]) =>
      self.each_value(src, x => condition(self.apply(p, [x]), "takewhile") &&
        emit(x))
    (Str("drop"), [n, src]) => {
      let k = n.as_int().unwrap_or(0)
      let mut i = 0
      self.each_value(src, x => {
        i += 1
        i <= k || emit(x)
      })
    }
    (Str("enumerate"), [src]) => {
      let mut i = 0
      self.each_value(src, x => {
        i += 1
        emit(List([Expr::int(i), x]))
      })
    }
    // a..oo, by step.
    (Str("range"), [a, step]) => {
      let mut x = a
      let mut steps = 0
      while emit(x) {
        steps += 1
        if steps == self.max_steps {
          raise EvalError(
            "range: still counting after \{steps} values; take(it, n) takes the first n, and maxsteps(oo) lifts the limit",
          )
        }
        x = binop("+", x, step)
      }
    }
    (Fn("Lambda", _), _) => self.run_generator(source, rest.to_owned(), emit)
    (Fn(name, args), []) => self.run_generator(Sym(name), args, emit)
    _ => raise EvalError("\{@expr.to_text(it)} is not an iterator")
  }
}

///|
/// The first n values of an iterator (all of them when n is None), at most
/// the step limit.
fn Session::collect(
  self : Session,
  it : Expr,
  n : Int?,
  name : String,
) -> Array[Expr] raise EvalError {
  let out : Array[Expr] = []
  if n is Some(k) && k <= 0 {
    return out
  }
  self.iterate(it, x => {
    out.push(x)
    match n {
      Some(k) => out.length() < k
      None =>
        if out.length() >= self.max_steps {
          raise EvalError(
            "\{name}: the iterator gives more than \{self.max_steps} values; take(it, n) takes the first n",
          )
        } else {
          true
        }
    }
  })
  out
}

///|
/// Builtins given an iterator: the lazy operations make another iterator,
/// take and first stop early, and the others get the list of its values.
fn Session::iter_builtin(
  self : Session,
  name : String,
  a : Array[Expr],
) -> Expr raise EvalError {
  match (name, a) {
    ("map", [f, it]) if is_iterator(it) => Fn("iterator", [Str("map"), f, it])
    ("select" | "filter", [p, it]) if is_iterator(it) =>
      Fn("iterator", [Str("select"), p, it])
    ("takewhile", [p, it]) if is_iterator(it) =>
      Fn("iterator", [Str("takewhile"), p, it])
    ("drop", [it, n]) if is_iterator(it) && n.as_int() is Some(k) && k >= 0 =>
      Fn("iterator", [Str("drop"), n, it])
    ("enumerate", [it]) if is_iterator(it) => Fn("iterator", [Str("enumerate"), it])
    ("take", [it, n]) if is_iterator(it) && n.as_int() is Some(k) && k >= 0 =>
      List(self.collect(it, Some(k), name))
    ("first", [it]) if is_iterator(it) =>
      match self.collect(it, Some(1), name) {
        [x] => x
        _ => raise EvalError("first: the iterator gives no values")
      }
    ("list", [it]) if is_iterator(it) => List(self.collect(it, None, name))
    _ =>
      self.builtin(
        name,
        a.map(x => if is_iterator(x) { List(self.collect(x, None, name)) } else {
          x
        }),
      )
  }
}
