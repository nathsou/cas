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
  mut depth : Int
  mut quote_user : Bool
}

///|
let max_depth = 400

///|
pub fn Session::new() -> Session {
  { vars: Map([]), funcs: Map([]), depth: 0, quote_user: false }
}

///|
pub fn Session::reset(self : Session) -> Unit {
  self.vars.clear()
  self.funcs.clear()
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
    "I" | "i" => Some(@expr.imag)
    "oo" | "inf" | "infinity" | "∞" => Some(@expr.infinity)
    "true" => Some(Bool(true))
    "false" => Some(Bool(false))
    _ => None
  }
}

///|
fn num_literal(s : String) -> Expr raise EvalError {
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
}

///|
pub fn Session::run_stmt(self : Session, st : Stmt) -> Outcome raise EvalError {
  match st.kind {
    Assign(name, rhs) => {
      if constant(name) is Some(_) {
        raise EvalError("cannot assign to the constant '\{name}'")
      }
      let v = self.eval(rhs, Map([]))
      self.vars[name] = v
      self.funcs.remove(name)
      Assigned(name, v)
    }
    FnDef(name, params, body) => {
      self.funcs[name] = (params, body)
      self.vars.remove(name)
      // Show the body with the parameters as symbols.
      let env : Map[String, Expr] = Map([])
      for p in params {
        env[p] = Sym(p)
      }
      self.quote_user = true
      let shown = try self.eval(body, env) catch {
        _ => Str("(defined)")
      }
      self.quote_user = false
      Defined(name, params, shown)
    }
    ExprStmt(e) => Value(self.eval(e, Map([])))
  }
}

///|
pub fn Session::eval(
  self : Session,
  ast : Ast,
  env : Map[String, Expr],
) -> Expr raise EvalError {
  match ast {
    ANum(s) => num_literal(s)
    AStr(s) => Str(s)
    AIdent(name) =>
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
    AList(items) => List(items.map(i => self.eval(i, env)))
    ANeg(a) => negate(self.eval(a, env))
    APostfix("!", a) => @expr.func("factorial", [self.eval(a, env)])
    APostfix(_, a) => {
      let v = self.eval(a, env)
      match @solve.as_matrix(v) {
        Some(m) => @solve.from_matrix(@solve.transpose(m))
        None => raise EvalError("' (transpose) needs a matrix")
      }
    }
    AIndex(a, i) => {
      let v = self.eval(a, env)
      let idx = self.eval(i, env)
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
    ALambda(params, body) => {
      let inner = env.copy()
      for p in params {
        inner[p] = Sym(p)
      }
      Fn("Lambda", [List(params.map(p => Sym(p))), self.eval(body, inner)])
    }
    ABin(op, a, b) => {
      let x = self.eval(a, env)
      let y = self.eval(b, env)
      binop(op, x, y)
    }
    ACall(name, args) => self.call(name, args, env)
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
        _ =>
          elementwise(x, y, @expr.mul2)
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
  let d = @expr.to_double(@expr.evalf(@expr.sub(x, y)))
  match d {
    Some(v) =>
      if @expr.free_symbols(x).length() == 0 && @expr.free_symbols(y).length() == 0 {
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
fn elementwise(x : Expr, y : Expr, f : (Expr, Expr) -> Expr) -> Expr raise EvalError {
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
pub fn apply_lambda(lam : Expr, args : Array[Expr]) -> Expr raise EvalError {
  guard lam is Fn("Lambda", [List(params), body]) else {
    raise EvalError("not a function")
  }
  if params.length() != args.length() {
    raise EvalError("function expects \{params.length()} argument(s), got \{args.length()}")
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
fn Session::call(
  self : Session,
  name : String,
  args : Array[Ast],
  env : Map[String, Expr],
) -> Expr raise EvalError {
  // Lazy forms first.
  match self.lazy_builtin(name, args, env) {
    Some(v) => return v
    None => ()
  }
  // User-defined functions take precedence over builtins.
  match self.funcs.get(name) {
    Some(_) if self.quote_user =>
      return Fn(name, args.map(a => self.eval(a, env)))
    Some((params, body)) => {
      if params.length() != args.length() {
        raise EvalError(
          "\{name} expects \{params.length()} argument(s), got \{args.length()}",
        )
      }
      let inner = env.copy()
      let vals = args.map(a => self.eval(a, env))
      for i, p in params {
        inner[p] = vals[i]
      }
      if self.depth >= max_depth {
        raise EvalError("maximum recursion depth exceeded in '\{name}'")
      }
      self.depth += 1
      defer {
        self.depth -= 1
      }
      return self.eval(body, inner)
    }
    None => ()
  }
  let callee = match env.get(name) {
    Some(v) => Some(v)
    None => self.vars.get(name)
  }
  match callee {
    Some(Fn("Lambda", _) as lam) => return apply_lambda(lam, args.map(a => self.eval(a, env)))
    _ => ()
  }
  let vals = args.map(a => self.eval(a, env))
  self.builtin(name, vals)
}
