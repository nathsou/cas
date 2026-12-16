// Static analysis of cells: which names a cell defines and which it reads.
// The notebook uses this to re-run dependent cells.

///|
/// Names bound locally by a builtin call (the index of seq/sum/product).
fn bound_index(name : String, args : Array[Ast]) -> String? {
  match name {
    "seq" | "table" | "sum" | "product" =>
      if args.length() >= 4 && args[1] is AIdent(k) {
        Some(k)
      } else {
        None
      }
    _ => None
  }
}

///|
fn collect_uses(a : Ast, bound : Array[String], out : Array[String]) -> Unit {
  let add = fn(n : String) {
    if !bound.contains(n) && !out.contains(n) {
      out.push(n)
    }
  }
  match a {
    ANum(_) | AStr(_) => ()
    AIdent(n) => add(n)
    ACall(n, args) => {
      add(n)
      match bound_index(n, args) {
        Some(k) => {
          let inner = bound.copy()
          inner.push(k)
          for x in args {
            collect_uses(x, inner, out)
          }
        }
        None =>
          for x in args {
            collect_uses(x, bound, out)
          }
      }
    }
    AList(xs) =>
      for x in xs {
        collect_uses(x, bound, out)
      }
    ABin(_, x, y) | AIndex(x, y) => {
      collect_uses(x, bound, out)
      collect_uses(y, bound, out)
    }
    ANeg(x) | APostfix(_, x) => collect_uses(x, bound, out)
    ALambda(ps, body) => {
      let inner = bound.copy()
      inner.push_iter(ps.iter())
      collect_uses(body, inner, out)
    }
    ABlock(stmts, _) => {
      let inner = bound.copy()
      for st in stmts {
        collect_uses(st, inner, out)
        for n in assigned_names([st]) {
          inner.push(n)
        }
      }
    }
    AAssign(_, x) | AUnpack(_, x) | AReturn(x) | AYield(x) =>
      collect_uses(x, bound, out)
    AFor(vars, iter, body) => {
      collect_uses(iter, bound, out)
      collect_uses(body, bound + vars, out)
    }
    AWhile(c, body) => {
      collect_uses(c, bound, out)
      collect_uses(body, bound, out)
    }
    AComp(body, clauses, _) => {
      let inner = bound.copy()
      for c in clauses {
        match c {
          CFor(vars, iter) => {
            collect_uses(iter, inner, out)
            inner.push_iter(vars.iter())
          }
          CIf(c) => collect_uses(c, inner, out)
        }
      }
      collect_uses(body, inner, out)
    }
    ABreak | AContinue => ()
  }
}

///|
/// (defined names, used names) of a cell's source.
pub fn analyze(src : String) -> (Array[String], Array[String]) raise LangError {
  let defs : Array[String] = []
  let uses : Array[String] = []
  for st in parse_program(src) {
    match st.kind {
      Assign(n, rhs) => {
        collect_uses(rhs, [], uses)
        if !defs.contains(n) {
          defs.push(n)
        }
      }
      FnDef(n, ps, body) => {
        collect_uses(body, ps + [n], uses)
        if !defs.contains(n) {
          defs.push(n)
        }
      }
      Derive(name, start, steps) => {
        collect_uses(start, [], uses)
        for s in steps {
          collect_uses(s.expr, [], uses)
          match s.hint {
            // A hint names a method or an earlier derivation.
            Some(AIdent(h)) => if !uses.contains(h) { uses.push(h) }
            Some(h) => collect_uses(h, [], uses)
            None => ()
          }
        }
        match name {
          Some(n) => if !defs.contains(n) { defs.push(n) }
          None => ()
        }
      }
      Goal(e) => collect_uses(e, [], uses)
      Assume(facts) =>
        for f in facts {
          collect_uses(f, [], uses)
        }
      ExprStmt(e) => {
        collect_uses(e, [], uses)
        // Assignments in the body of a loop or if at top level set
        // variables of the session.
        for n in top_assigned(e) {
          if !defs.contains(n) {
            defs.push(n)
          }
        }
      }
    }
  }
  // A name defined earlier in the same cell is not an outside dependency,
  // but a name used before its definition (x = x + 1) still is.
  (defs, uses)
}

///|
/// The session variables a top-level statement assigns: assignments in the
/// bodies of its loops and ifs, but not the variables of its for loops,
/// which last only as long as the statement.
fn top_assigned(e : Ast) -> Array[String] {
  let loop_vars : Array[String] = []
  fn walk(a : Ast) {
    match a {
      AFor(vars, _, body) => {
        loop_vars.push_iter(vars.iter())
        walk(body)
      }
      ABlock(xs, false) | ACall(_, xs) => xs.each(walk)
      AWhile(_, body) => walk(body)
      _ => ()
    }
  }
  walk(e)
  assigned_names([e]).filter(n => !loop_vars.contains(n))
}
