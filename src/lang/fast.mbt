// Fast paths of compiled code.
//
// Compiled bodies (compile.mbt) spend most of their time in a few places:
// arithmetic on small numbers, calls to common builtins such as mod or
// sin, conditions, and loops. This file gives each a direct path, used
// when the values are plain numbers, and the general one otherwise: the
// results are always those the general path would give.

///|
/// An operator of a compiled body, so that the common ones are not
/// matched as strings at each step.
priv enum Op {
  OAdd
  OSub
  OMul
  ODiv
  OPow
  OLt
  OLe
  OGt
  OGe
  OEq
  ONe
  OOther(String)
}

///|
fn op_of(s : String) -> Op {
  match s {
    "+" => OAdd
    "-" => OSub
    "*" => OMul
    "/" => ODiv
    "^" => OPow
    "<" => OLt
    "<=" => OLe
    ">" => OGt
    ">=" => OGe
    "=" => OEq
    "!=" => ONe
    _ => OOther(s)
  }
}

///|
fn Op::name(self : Op) -> String {
  match self {
    OAdd => "+"
    OSub => "-"
    OMul => "*"
    ODiv => "/"
    OPow => "^"
    OLt => "<"
    OLe => "<="
    OGt => ">"
    OGe => ">="
    OEq => "="
    ONe => "!="
    OOther(s) => s
  }
}

///|
let expr_true : Expr = Bool(true)

///|
let expr_false : Expr = Bool(false)

///|
fn truth_value(b : Bool) -> Expr {
  if b {
    expr_true
  } else {
    expr_false
  }
}

///|
/// The value of an integer that fits in 32 bits, or None.
fn small_of(x : Expr) -> Int? {
  guard x is Num(r) else { return None }
  guard r.den() is Small(1) else { return None }
  match r.num() {
    Small(a) => Some(a)
    _ => None
  }
}

///|
/// The double of a float, or of an integer that fits in 32 bits.
fn double_of(x : Expr) -> Double? {
  match x {
    Float(d) => Some(d)
    _ =>
      match small_of(x) {
        Some(a) => Some(a.to_double())
        None => None
      }
  }
}

///|
/// x op y: small integers and floats directly, anything else as `binop`.
fn arith(op : Op, x : Expr, y : Expr) -> Expr raise EvalError {
  if small_of(x) is Some(a) && small_of(y) is Some(b) {
    match op {
      OAdd => {
        let r = a + b
        // Overflow when both have the sign the result does not.
        if ((a ^ r) & (b ^ r)) >= 0 {
          return Expr::int(r)
        }
      }
      OSub => {
        let r = a - b
        if ((a ^ b) & (a ^ r)) >= 0 {
          return Expr::int(r)
        }
      }
      OMul => {
        let d = a.to_double() * b.to_double()
        if d > -2147483648.0 && d < 2147483648.0 {
          return Expr::int(a * b)
        }
      }
      ODiv =>
        if b != 0 && !(a == -2147483648 && b == -1) && a % b == 0 {
          return Expr::int(a / b)
        }
      OPow =>
        if b >= 0 && b <= 31 {
          let mut r = 1.0
          let x = a.to_double()
          for _ in 0..<b {
            r = r * x
          }
          if r > -2147483648.0 && r < 2147483648.0 {
            return Expr::int(r.to_int())
          }
        }
      OLt => return truth_value(a < b)
      OLe => return truth_value(a <= b)
      OGt => return truth_value(a > b)
      OGe => return truth_value(a >= b)
      ONe => return truth_value(a != b)
      _ => ()
    }
  } else if (x is Float(_) || y is Float(_)) &&
    double_of(x) is Some(a) &&
    double_of(y) is Some(b) {
    let r = match op {
      OAdd => a + b
      OSub => a - b
      OMul => a * b
      ODiv if b != 0.0 => a / b
      OLt => return truth_value(a < b)
      OLe => return truth_value(a <= b)
      OGt => return truth_value(a > b)
      OGe => return truth_value(a >= b)
      _ => @double.not_a_number
    }
    if !r.is_nan() && !r.is_inf() {
      return Float(r)
    }
  }
  binop(op.name(), x, y)
}

///|
/// Whether two plain numbers are equal, as `x == y` in a condition decides.
fn num_eq(x : Expr, y : Expr) -> Bool? {
  if small_of(x) is Some(a) && small_of(y) is Some(b) {
    return Some(a == b)
  }
  if (x is Float(_) || y is Float(_)) &&
    double_of(x) is Some(a) &&
    double_of(y) is Some(b) {
    return Some(a == b)
  }
  None
}

///|
/// Builtins with a direct path for plain numbers.
priv enum FastFn {
  FSin
  FCos
  FTan
  FExp
  FLog
  FSqrt
  FAtan
  FSinh
  FCosh
  FTanh
  FAbs
  FFloor
  FCeil
  FMod
  FMax
  FMin
}

///|
fn fast_of(name : String) -> FastFn? {
  match name {
    "sin" => Some(FSin)
    "cos" => Some(FCos)
    "tan" => Some(FTan)
    "exp" => Some(FExp)
    "log" | "ln" => Some(FLog)
    "sqrt" => Some(FSqrt)
    "atan" => Some(FAtan)
    "sinh" => Some(FSinh)
    "cosh" => Some(FCosh)
    "tanh" => Some(FTanh)
    "abs" => Some(FAbs)
    "floor" => Some(FFloor)
    "ceil" => Some(FCeil)
    "mod" => Some(FMod)
    "max" => Some(FMax)
    "min" => Some(FMin)
    _ => None
  }
}

///|
/// f(x) for a plain number x, or None for the general path.
fn fast1(f : FastFn, x : Expr) -> Expr? {
  match x {
    Float(d) => {
      let r = match f {
        FSin => @math.sin(d)
        FCos => @math.cos(d)
        FTan => @math.tan(d)
        FExp => @math.exp(d)
        FLog if d > 0.0 => @math.ln(d)
        FSqrt if d >= 0.0 => d.sqrt()
        FAtan => @math.atan(d)
        FSinh => @math.sinh(d)
        FCosh => @math.cosh(d)
        FTanh => @math.tanh(d)
        FAbs => d.abs()
        // Exact integers, as the general path gives them.
        FFloor | FCeil => {
          let r = if f is FFloor { d.floor() } else { d.ceil() }
          return if r > -2147483648.0 && r < 2147483648.0 {
            Some(Expr::int(r.to_int()))
          } else {
            None
          }
        }
        _ => @double.not_a_number
      }
      if !r.is_nan() && !r.is_inf() {
        Some(Float(r))
      } else {
        None
      }
    }
    _ =>
      match (f, small_of(x)) {
        (FAbs, Some(a)) if a != -2147483648 => Some(Expr::int(a.abs()))
        (FFloor | FCeil, Some(_)) => Some(x)
        _ => None
      }
  }
}

///|
/// f(x, y) for plain numbers, or None for the general path.
fn fast2(f : FastFn, x : Expr, y : Expr) -> Expr? {
  guard small_of(x) is Some(a) && small_of(y) is Some(b) else { return None }
  match f {
    // The remainder has the sign of the modulus.
    FMod if b != 0 && b != -1 => {
      let r = a % b
      Some(Expr::int(if r != 0 && (r ^ b) < 0 { r + b } else { r }))
    }
    FMax => Some(if b > a { y } else { x })
    FMin => Some(if b < a { y } else { x })
    _ => None
  }
}

///|
/// What a call by name in a compiled body resolves to, kept between runs
/// until a definition changes (see `Session::defs_version`).
priv enum Target {
  TUnknown
  // A function you defined, not a generator.
  TUser(CompiledFn)
  TFast(FastFn)
  TBuiltin
  // Anything else: resolved at each call.
  TGeneric
}

///|
priv struct Site {
  mut version : Int
  mut target : Target
}

///|
fn new_site() -> Site {
  { version: -1, target: TUnknown }
}

///|
fn Session::resolve(self : Session, name : String, site : Site) -> Unit {
  site.target = match self.funcs.get(name) {
    Some((params, body)) => {
      let cf = match self.compiled.get(name) {
        Some(c) => c
        None => {
          let c = compile_fn(params, [], body)
          self.compiled[name] = c
          c
        }
      }
      if cf.generator {
        TGeneric
      } else {
        TUser(cf)
      }
    }
    None =>
      if self.callee(name, Map([])) is Some(_) {
        TGeneric
      } else {
        match fast_of(name) {
          Some(f) => TFast(f)
          None => TBuiltin
        }
      }
  }
  site.version = self.defs_version
}

///|
/// Runs one pass of a loop's body: false after a break. Without break or
/// continue in the body, nothing is caught.
fn Session::pass(
  self : Session,
  body : Code,
  jumps : Bool,
  frame : Array[Expr],
  f : CompiledFn,
) -> Bool raise EvalError {
  if !jumps {
    self.exec(body, frame, f) |> ignore
    return true
  }
  let _ = self.exec(body, frame, f) catch {
    EvalError(msg) =>
      if msg == break_signal {
        return false
      } else if msg == continue_signal {
        return true
      } else {
        raise EvalError(msg)
      }
  }
  true
}

///|
/// Whether the body of a loop has a break or continue of its own (one in
/// a nested loop or lambda does not count, but one in a nested loop may
/// still count: this is only used to skip catching them).
fn has_jump(a : Ast) -> Bool {
  match a {
    ABreak | AContinue => true
    ALambda(_, _) | ANum(_) | AStr(_) | AIdent(_) => false
    AAssign(_, x)
    | AUnpack(_, x)
    | ANeg(x)
    | APostfix(_, x)
    | AReturn(x)
    | AYield(x) => has_jump(x)
    ABlock(xs, _) | ACall(_, xs) | AList(xs) => xs.iter().any(has_jump)
    ABin(_, x, y) | AIndex(x, y) | AWhile(x, y) | AFor(_, x, y) =>
      has_jump(x) || has_jump(y)
    AComp(_, _, _) => false
  }
}
