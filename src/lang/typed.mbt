// Typed loops.
//
// A for or while loop of a compiled body whose variables hold plain
// numbers runs on unboxed doubles, with a kind per value: an integer
// (exact up to 2^53), a float or a boolean. Most numeric loops are such,
// and run there without allocating anything per step.
//
// The typed evaluator handles a subset: numbers, variables, + - * / ^,
// comparisons, if, nested for and while, break and continue, and the
// builtins of fast.mbt. Whatever leaves that subset when it runs (an
// integer past 2^53, a division that is not exact, sqrt of a negative, a
// value that is not a number) stops it: the step is undone, the variables
// are put back as they were before it, and the loop goes on from that
// step in the general evaluator, which then gives what it always gives.
// A step can be undone because typed code only changes variables.

///|
const KInt = 0

///|
const KFloat = 1

///|
const KBool = 2

///|
const KNone = 3

///|
/// Integers are exact as doubles up to 2^53.
const ExactLimit = 9007199254740992.0

///|
/// What the analysis of a loop found, kept until a definition changes.
priv struct LoopInfo {
  mut version : Int
  mut ok : Bool
  // The slots read in the loop, and those assigned.
  reads : Array[Int]
  assigned : Array[Int]
  // The typed code of the condition (of a while) and of the body.
  mut tcond : (Typed) -> Bool
  mut tbody : (Typed) -> Double
  // The typed code of a comprehension after its first clause.
  mut tcomp : (Typed, Array[Expr]) -> Unit
}

///|
fn new_loop_info() -> LoopInfo {
  {
    version: -1,
    ok: false,
    reads: [],
    assigned: [],
    tcond: _ => false,
    tbody: _ => 0.0,
    tcomp: (_, _) => (),
  }
}

///|
fn add_slot(xs : Array[Int], i : Int) -> Unit {
  if !xs.contains(i) {
    xs.push(i)
  }
}

///|
/// Whether code is in the typed subset; records the slots it uses. `cond`:
/// the code is a condition, where == compares. `def` holds the slots
/// assigned so far in the pass: a slot read before is one whose value from
/// before the loop is used, which must then be a number.
fn Session::typable(
  self : Session,
  c : Code,
  info : LoopInfo,
  cond : Bool,
  def : Array[Int],
) -> Bool {
  let go = (x : Code) => self.typable(x, info, false, def)
  match c {
    KConst(v) => v is (Num(_) | Float(_) | Bool(_))
    KSlot(i) | KRead(i, _) => {
      if !def.contains(i) {
        add_slot(info.reads, i)
      }
      true
    }
    KBin(OEq, a, b) => cond && go(a) && go(b)
    KBin(OOther(_), _, _) => false
    KBin(_, a, b) => go(a) && go(b)
    KNeg(a) => go(a)
    KIf(c, a, b) => {
      if !self.typable(c, info, true, def) {
        return false
      }
      // A slot is assigned after the if when both branches assign it.
      let da = def.copy()
      let db = def.copy()
      if !self.typable(a, info, false, da) {
        return false
      }
      if b is Some(b) && !self.typable(b, info, false, db) {
        return false
      }
      for i in da {
        if db.contains(i) {
          add_slot(def, i)
        }
      }
      true
    }
    KSeq(stmts) => stmts.iter().all(go)
    KAssign(i, _, v) => {
      let ok = go(v)
      add_slot(info.assigned, i)
      add_slot(def, i)
      ok
    }
    KFor([v], IRange(args), body, _, _) if !self.funcs.contains("range") => {
      add_slot(info.assigned, v)
      // The body may not run: what it assigns is not assigned after.
      let inner = def.copy()
      inner.push(v)
      args.iter().all(go) && self.typable(body, info, false, inner)
    }
    KWhile(c, body, _, _) =>
      self.typable(c, info, true, def) &&
      self.typable(body, info, false, def.copy())
    KBreak | KContinue => true
    KCall(name, args, site) => {
      if site.version != self.defs_version {
        self.resolve(name, site)
      }
      site.target is TFast(_) &&
      (args.length() == 1 || args.length() == 2) &&
      args.iter().all(go)
    }
    _ => false
  }
}

///|
/// Whether a loop (its condition, if a while, and its body) is typable.
fn Session::loop_typable(
  self : Session,
  info : LoopInfo,
  c : Code?,
  body : Code,
) -> Bool {
  if info.version != self.defs_version {
    info.reads.clear()
    info.assigned.clear()
    let def = []
    info.ok = (c is None || (c is Some(c) && self.typable(c, info, true, def))) &&
      self.typable(body, info, false, def)
    if info.ok {
      if c is Some(c) {
        info.tcond = tcond(c)
      }
      info.tbody = tcode(body)
    }
    info.version = self.defs_version
  }
  info.ok
}

///|
/// The state of a typed run: the slots of the frame as doubles and kinds.
priv struct Typed {
  d : FixedArray[Double]
  k : FixedArray[Int]
  // The kind of the last value computed.
  mut rk : Int
  // Set when the run leaves the typed subset: the step is undone.
  mut bail : Bool
  // 1 after a break, 2 after a continue, until a loop takes it.
  mut jump : Int
  max_steps : Int
}

///|
/// A typed run on the slots `reads` of the frame, or None if one of them
/// does not hold a plain number.
fn Session::typed_enter(
  self : Session,
  info : LoopInfo,
  frame : Array[Expr],
  skip : Int,
) -> Typed? {
  let n = frame.length()
  let t : Typed = {
    d: FixedArray::make(n, 0.0),
    k: FixedArray::make(n, KNone),
    rk: KNone,
    bail: false,
    jump: 0,
    max_steps: self.max_steps,
  }
  for i in info.reads {
    if i == skip {
      continue
    }
    match frame[i] {
      Float(x) => {
        t.d[i] = x
        t.k[i] = KFloat
      }
      Bool(b) => {
        t.d[i] = if b { 1.0 } else { 0.0 }
        t.k[i] = KBool
      }
      Num(r) if r.den() is Small(1) => {
        let x = r.num().to_double()
        if x.abs() > ExactLimit {
          return None
        }
        t.d[i] = x
        t.k[i] = KInt
      }
      _ => return None
    }
  }
  Some(t)
}

///|
/// The value of a typed slot as an expression.
fn typed_expr(x : Double, k : Int) -> Expr {
  match k {
    KInt =>
      if x >= -2147483648.0 && x <= 2147483647.0 {
        Expr::int(x.to_int())
      } else {
        Expr::integer(@num.Integer::from_int64(x.to_int64()))
      }
    KFloat => Float(x)
    _ => truth_value(x != 0.0)
  }
}

///|
/// Puts the assigned slots back into the frame.
fn Typed::write_back(self : Typed, info : LoopInfo, frame : Array[Expr]) -> Unit {
  for i in info.assigned {
    if self.k[i] != KNone {
      frame[i] = typed_expr(self.d[i], self.k[i])
    }
  }
}

///|
/// Saves the slots a step may change, to undo it.
priv struct Snapshot {
  slots : Array[Int]
  d : FixedArray[Double]
  k : FixedArray[Int]
}

///|
fn snapshot_for(info : LoopInfo) -> Snapshot {
  let slots = info.reads.copy()
  for i in info.assigned {
    add_slot(slots, i)
  }
  {
    slots,
    d: FixedArray::make(slots.length(), 0.0),
    k: FixedArray::make(slots.length(), KNone),
  }
}

///|
fn Typed::save(self : Typed, s : Snapshot) -> Unit {
  for j, i in s.slots {
    s.d[j] = self.d[i]
    s.k[j] = self.k[i]
  }
}

///|
fn Typed::restore(self : Typed, s : Snapshot) -> Unit {
  for j, i in s.slots {
    self.d[i] = s.d[j]
    self.k[i] = s.k[j]
  }
  self.bail = false
  self.jump = 0
}

///|
/// Runs `for slot in lo..hi by st` typed, from lo. Gives the step from
/// which the general evaluator is to go on, or None when the loop is done.
fn Session::typed_range(
  self : Session,
  info : LoopInfo,
  slot : Int,
  lo : Int,
  hi : Int,
  st : Int,
  body : Code,
  frame : Array[Expr],
) -> Int? {
  if !self.loop_typable(info, None, body) {
    return Some(lo)
  }
  guard self.typed_enter(info, frame, slot) is Some(t) else { return Some(lo) }
  let snap = snapshot_for(info)
  let mut i = lo
  while (st > 0 && i <= hi) || (st < 0 && i >= hi) {
    t.save(snap)
    t.d[slot] = i.to_double()
    t.k[slot] = KInt
    (info.tbody)(t) |> ignore
    if t.bail {
      t.restore(snap)
      t.write_back(info, frame)
      return Some(i)
    }
    if t.jump == 1 {
      break
    }
    t.jump = 0
    i += st
  }
  t.write_back(info, frame)
  None
}

///|
/// Runs a while loop typed. Gives the number of steps done when the
/// general evaluator is to go on, or None when the loop is done.
fn Session::typed_while(
  self : Session,
  info : LoopInfo,
  c : Code,
  body : Code,
  frame : Array[Expr],
) -> Int? {
  if !self.loop_typable(info, Some(c), body) {
    return Some(0)
  }
  guard self.typed_enter(info, frame, -1) is Some(t) else { return Some(0) }
  let snap = snapshot_for(info)
  let mut steps = 0
  while true {
    t.save(snap)
    let go_on = (info.tcond)(t)
    if !t.bail && go_on && steps == t.max_steps {
      t.bail = true
    }
    if !t.bail && go_on {
      (info.tbody)(t) |> ignore
    }
    if t.bail {
      t.restore(snap)
      t.write_back(info, frame)
      return Some(steps)
    }
    if !go_on || t.jump == 1 {
      break
    }
    t.jump = 0
    steps += 1
  }
  t.write_back(info, frame)
  None
}

///|
fn Typed::fail(self : Typed) -> Double {
  self.bail = true
  self.rk = KNone
  0.0
}

///|
fn Typed::int(self : Typed, x : Double) -> Double {
  if x.abs() <= ExactLimit {
    self.rk = KInt
    x
  } else {
    self.fail()
  }
}

///|
fn Typed::float(self : Typed, x : Double) -> Double {
  if x.is_nan() || x.is_inf() {
    self.fail()
  } else {
    self.rk = KFloat
    x
  }
}

///|
fn Typed::truth(self : Typed, b : Bool) -> Double {
  self.rk = KBool
  if b {
    1.0
  } else {
    0.0
  }
}

///|
fn Typed::bin(
  self : Typed,
  op : Op,
  x : Double,
  kx : Int,
  y : Double,
  ky : Int,
) -> Double {
  if kx == KInt && ky == KInt {
    match op {
      OAdd => self.int(x + y)
      OSub => self.int(x - y)
      OMul => self.int(x * y)
      // Exact only when it divides; otherwise a fraction.
      ODiv => if y != 0.0 && x % y == 0.0 { self.int(x / y) } else { self.fail() }
      OPow =>
        if y >= 0.0 && y <= 64.0 {
          let mut r = 1.0
          for _ in 0..<y.to_int() {
            r = r * x
            if r.abs() > ExactLimit {
              return self.fail()
            }
          }
          self.int(r)
        } else {
          self.fail()
        }
      OLt => self.truth(x < y)
      OLe => self.truth(x <= y)
      OGt => self.truth(x > y)
      OGe => self.truth(x >= y)
      ONe => self.truth(x != y)
      _ => self.fail()
    }
  } else if (kx == KInt || kx == KFloat) && (ky == KInt || ky == KFloat) {
    match op {
      OAdd => self.float(x + y)
      OSub => self.float(x - y)
      OMul => self.float(x * y)
      ODiv => if y != 0.0 { self.float(x / y) } else { self.fail() }
      // A float to an integer power, or a positive base: real.
      // x^0 is exactly 1, as the general evaluator gives it.
      OPow if ky == KInt && y == 0.0 => self.int(1.0)
      OPow =>
        if ky == KInt || x > 0.0 {
          self.float(@math.pow(x, y))
        } else {
          self.fail()
        }
      OLt => self.truth(x < y)
      OLe => self.truth(x <= y)
      OGt => self.truth(x > y)
      OGe => self.truth(x >= y)
      ONe => self.truth(x != y)
      _ => self.fail()
    }
  } else {
    self.fail()
  }
}

///|
fn Typed::call1(self : Typed, f : FastFn, x : Double, kx : Int) -> Double {
  match kx {
    KFloat =>
      match f {
        FSin => self.float(@math.sin(x))
        FCos => self.float(@math.cos(x))
        FTan => self.float(@math.tan(x))
        FExp => self.float(@math.exp(x))
        FLog => if x > 0.0 { self.float(@math.ln(x)) } else { self.fail() }
        FSqrt => if x >= 0.0 { self.float(x.sqrt()) } else { self.fail() }
        FAtan => self.float(@math.atan(x))
        FSinh => self.float(@math.sinh(x))
        FCosh => self.float(@math.cosh(x))
        FTanh => self.float(@math.tanh(x))
        FAbs => self.float(x.abs())
        FFloor => self.int(x.floor())
        FCeil => self.int(x.ceil())
        _ => self.fail()
      }
    // On integers the functions are exact (sin(1) stays sin(1)).
    KInt =>
      match f {
        FAbs => self.int(x.abs())
        FFloor | FCeil => self.int(x)
        _ => self.fail()
      }
    _ => self.fail()
  }
}

///|
fn Typed::call2(
  self : Typed,
  f : FastFn,
  x : Double,
  kx : Int,
  y : Double,
  ky : Int,
) -> Double {
  guard (kx == KInt || kx == KFloat) && (ky == KInt || ky == KFloat) else {
    return self.fail()
  }
  match f {
    FMod =>
      if kx == KInt && ky == KInt {
        if y == 0.0 {
          return self.fail()
        }
        // The remainder has the sign of the modulus.
        let r = x % y
        self.int(if r != 0.0 && (r < 0.0) != (y < 0.0) { r + y } else { r })
      } else if y != 0.0 {
        self.float(x - y * (x / y).floor())
      } else {
        self.fail()
      }
    FMax => {
      let (v, k) = if y > x { (y, ky) } else { (x, kx) }
      self.rk = k
      v
    }
    FMin => {
      let (v, k) = if y < x { (y, ky) } else { (x, kx) }
      self.rk = k
      v
    }
    _ => self.fail()
  }
}


///|
/// Typed code as closures, built once per loop: each step is then a direct
/// call rather than a match on the kind of node.
fn tcode(c : Code) -> (Typed) -> Double {
  match c {
    KSlot(i) | KRead(i, _) =>
      t => {
        t.rk = t.k[i]
        t.d[i]
      }
    KConst(v) => {
      let (x, k) = match v {
        Float(x) => (x, KFloat)
        Bool(b) => (if b { 1.0 } else { 0.0 }, KBool)
        Num(r) if r.den() is Small(1) && r.num().to_double().abs() <= ExactLimit =>
          (r.num().to_double(), KInt)
        _ => (0.0, KNone)
      }
      if k == KNone {
        t => t.fail()
      } else {
        t => {
          t.rk = k
          x
        }
      }
    }
    KBin(op, a, b) => tbin(op, tcode(a), tcode(b))
    KAssign(i, _, v) => {
      let fv = tcode(v)
      t => {
        let x = fv(t)
        if t.rk == KNone {
          return t.fail()
        }
        t.d[i] = x
        t.k[i] = t.rk
        x
      }
    }
    KSeq(stmts) => {
      let fs = stmts.map(tcode)
      let none = stmts.last() is Some(KAssign(_, _, _))
      t => {
        let mut v = 0.0
        t.rk = KNone
        for g in fs {
          v = g(t)
          if t.bail || t.jump != 0 {
            return v
          }
        }
        if none {
          t.rk = KNone
        }
        v
      }
    }
    KIf(c, a, b) => {
      let fc = tcond(c)
      let fa = tcode(a)
      match b {
        Some(b) => {
          let fb = tcode(b)
          t => {
            let yes = fc(t)
            if t.bail {
              0.0
            } else if yes {
              fa(t)
            } else {
              fb(t)
            }
          }
        }
        None =>
          t => {
            let yes = fc(t)
            if t.bail {
              0.0
            } else if yes {
              fa(t)
            } else {
              t.rk = KNone
              0.0
            }
          }
      }
    }
    KNeg(a) => {
      let fa = tcode(a)
      t => {
        let x = fa(t)
        if t.rk <= KFloat {
          -x
        } else {
          t.fail()
        }
      }
    }
    KCall(_, [a], { target: TFast(f), .. }) => {
      let fa = tcode(a)
      t => {
        let x = fa(t)
        t.call1(f, x, t.rk)
      }
    }
    KCall(_, [a, b], { target: TFast(f), .. }) => {
      let fa = tcode(a)
      let fb = tcode(b)
      t => {
        let x = fa(t)
        let kx = t.rk
        let y = fb(t)
        t.call2(f, x, kx, y, t.rk)
      }
    }
    KFor([v], IRange(args), body, _, _) => trange(v, args.map(tcode), tcode(body))
    KWhile(c, body, _, _) => twhile(tcond(c), tcode(body))
    KBreak =>
      t => {
        t.jump = 1
        t.rk = KNone
        0.0
      }
    KContinue =>
      t => {
        t.jump = 2
        t.rk = KNone
        0.0
      }
    _ => t => t.fail()
  }
}

///|
/// A typed condition: == compares numbers; anything else must be a
/// boolean.
fn tcond(c : Code) -> (Typed) -> Bool {
  match c {
    KBin(OEq, a, b) => {
      let fa = tcode(a)
      let fb = tcode(b)
      t => {
        let x = fa(t)
        let kx = t.rk
        let y = fb(t)
        if kx <= KFloat && t.rk <= KFloat {
          x == y
        } else {
          t.fail() |> ignore
          false
        }
      }
    }
    _ => {
      let fc = tcode(c)
      t => {
        let v = fc(t)
        if t.rk == KBool {
          v != 0.0
        } else {
          t.fail() |> ignore
          false
        }
      }
    }
  }
}

///|
/// A binary operation, with the common ones written out so that each is a
/// closure of its own.
fn tbin(
  op : Op,
  fa : (Typed) -> Double,
  fb : (Typed) -> Double,
) -> (Typed) -> Double {
  match op {
    OAdd =>
      t => {
        let x = fa(t)
        let kx = t.rk
        let y = fb(t)
        let ky = t.rk
        if (kx | ky) == KInt {
          t.int(x + y)
        } else if kx <= KFloat && ky <= KFloat {
          t.float(x + y)
        } else {
          t.fail()
        }
      }
    OSub =>
      t => {
        let x = fa(t)
        let kx = t.rk
        let y = fb(t)
        let ky = t.rk
        if (kx | ky) == KInt {
          t.int(x - y)
        } else if kx <= KFloat && ky <= KFloat {
          t.float(x - y)
        } else {
          t.fail()
        }
      }
    OMul =>
      t => {
        let x = fa(t)
        let kx = t.rk
        let y = fb(t)
        let ky = t.rk
        if (kx | ky) == KInt {
          t.int(x * y)
        } else if kx <= KFloat && ky <= KFloat {
          t.float(x * y)
        } else {
          t.fail()
        }
      }
    OLt | OLe | OGt | OGe | ONe =>
      t => {
        let x = fa(t)
        let kx = t.rk
        let y = fb(t)
        if kx <= KFloat && t.rk <= KFloat {
          t.truth(
            match op {
              OLt => x < y
              OLe => x <= y
              OGt => x > y
              OGe => x >= y
              _ => x != y
            },
          )
        } else {
          t.fail()
        }
      }
    _ =>
      t => {
        let x = fa(t)
        let kx = t.rk
        let y = fb(t)
        t.bin(op, x, kx, y, t.rk)
      }
  }
}

///|
/// A for loop inside typed code.
fn trange(
  v : Int,
  args : Array[(Typed) -> Double],
  body : (Typed) -> Double,
) -> (Typed) -> Double {
  t => {
    let b : FixedArray[Int] = [1, 0, 1]
    let from = if args.length() == 1 { 1 } else { 0 }
    for j, a in args {
      let x = a(t)
      if t.rk != KInt || x < -2147483648.0 || x > 2147483647.0 {
        return t.fail()
      }
      b[from + j] = x.to_int()
    }
    let (lo, hi, st) = (b[0], b[1], b[2])
    if st == 0 {
      return t.fail()
    }
    let mut i = lo
    while (st > 0 && i <= hi) || (st < 0 && i >= hi) {
      t.d[v] = i.to_double()
      t.k[v] = KInt
      body(t) |> ignore
      if t.bail {
        return 0.0
      }
      if t.jump == 1 {
        t.jump = 0
        break
      }
      t.jump = 0
      i += st
    }
    t.rk = KNone
    0.0
  }
}

///|
/// A while loop inside typed code.
fn twhile(c : (Typed) -> Bool, body : (Typed) -> Double) -> (Typed) -> Double {
  t => {
    let mut steps = 0
    while c(t) {
      if t.bail {
        return 0.0
      }
      // The general evaluator gives the error for too many steps.
      if steps == t.max_steps {
        return t.fail()
      }
      steps += 1
      body(t) |> ignore
      if t.bail {
        return 0.0
      }
      if t.jump == 1 {
        t.jump = 0
        break
      }
      t.jump = 0
    }
    if t.bail {
      return 0.0
    }
    t.rk = KNone
    0.0
  }
}

///|
/// Whether a comprehension is typable: its clauses (the first is a for
/// through a range, whose variable is set at each step) and its body.
fn Session::comp_typable(
  self : Session,
  info : LoopInfo,
  clauses : Array[KClause],
  body : Code,
) -> Bool {
  if info.version != self.defs_version {
    info.reads.clear()
    info.assigned.clear()
    let def : Array[Int] = []
    let mut ok = true
    for c in clauses {
      match c {
        KCFor([v], IRange(args)) =>
          if !self.funcs.contains("range") &&
            args.iter().all(a => self.typable(a, info, false, def)) {
            add_slot(info.assigned, v)
            add_slot(def, v)
          } else {
            ok = false
          }
        KCIf(c) => ok = ok && self.typable(c, info, true, def)
        _ => ok = false
      }
      if !ok {
        break
      }
    }
    info.ok = ok && self.typable(body, info, false, def)
    if info.ok {
      info.tcomp = tclauses(clauses[1:], body)
    }
    info.version = self.defs_version
  }
  info.ok
}

///|
/// Runs a comprehension typed, its first clause counting from lo. Gives
/// the step from which the general evaluator is to go on, or None.
fn Session::typed_comp(
  self : Session,
  info : LoopInfo,
  slot : Int,
  lo : Int,
  hi : Int,
  st : Int,
  clauses : Array[KClause],
  body : Code,
  frame : Array[Expr],
  out : Array[Expr],
) -> Int? {
  if !self.comp_typable(info, clauses, body) {
    return Some(lo)
  }
  guard self.typed_enter(info, frame, slot) is Some(t) else { return Some(lo) }
  let snap = snapshot_for(info)
  let mut i = lo
  while (st > 0 && i <= hi) || (st < 0 && i >= hi) {
    t.save(snap)
    let mark = out.length()
    t.d[slot] = i.to_double()
    t.k[slot] = KInt
    (info.tcomp)(t, out)
    if t.bail {
      // Undo the step, values included.
      t.restore(snap)
      out.truncate(mark)
      t.write_back(info, frame)
      return Some(i)
    }
    i += st
  }
  t.write_back(info, frame)
  None
}

///|
/// The typed code of comprehension clauses and body: values go to `out`.
fn tclauses(
  clauses : ArrayView[KClause],
  body : Code,
) -> (Typed, Array[Expr]) -> Unit {
  match clauses {
    [] => {
      let fb = tcode(body)
      (t, out) => {
        let x = fb(t)
        if t.bail {
          return
        }
        if t.rk == KNone {
          t.fail() |> ignore
          return
        }
        out.push(typed_expr(x, t.rk))
      }
    }
    [KCIf(c), .. rest] => {
      let fc = tcond(c)
      let r = tclauses(rest, body)
      (t, out) => if fc(t) && !t.bail { r(t, out) }
    }
    [KCFor([v], IRange(args)), .. rest] => {
      let fargs = args.map(tcode)
      let r = tclauses(rest, body)
      (t, out) => {
        let b : FixedArray[Int] = [1, 0, 1]
        let from = if fargs.length() == 1 { 1 } else { 0 }
        for j, a in fargs {
          let x = a(t)
          if t.rk != KInt || x < -2147483648.0 || x > 2147483647.0 {
            t.fail() |> ignore
            return
          }
          b[from + j] = x.to_int()
        }
        let (lo, hi, st) = (b[0], b[1], b[2])
        if st == 0 {
          t.fail() |> ignore
          return
        }
        let mut i = lo
        while (st > 0 && i <= hi) || (st < 0 && i >= hi) {
          t.d[v] = i.to_double()
          t.k[v] = KInt
          r(t, out)
          if t.bail {
            return
          }
          i += st
        }
      }
    }
    _ => (t, _) => t.fail() |> ignore
  }
}

///|
/// A loop at top level, compiled for typed runs: the names of its slots,
/// which of them are variables of for loops (they live in the statement's
/// scope, not among the notebook's variables), its code, and the size of
/// its frame.
struct TopLoop {
  names : Array[String]
  loop_vars : Array[String]
  code : Code
  nframe : Int
}

///|
/// The names a loop reads or assigns, and those of its for loops.
fn loop_names(a : Ast, names : Array[String], loop_vars : Array[String]) -> Unit {
  let go = x => loop_names(x, names, loop_vars)
  let add = (n : String) => if !names.contains(n) { names.push(n) }
  match a {
    AIdent(n) => add(n)
    AAssign(n, x) => {
      add(n)
      go(x)
    }
    AUnpack(ns, x) => {
      ns.each(add)
      go(x)
    }
    AFor(vs, x, y) => {
      for v in vs {
        add(v)
        if !loop_vars.contains(v) {
          loop_vars.push(v)
        }
      }
      go(x)
      go(y)
    }
    ANeg(x) | APostfix(_, x) | AReturn(x) | AYield(x) | ALambda(_, x) => go(x)
    ABlock(xs, _) | ACall(_, xs) | AList(xs) => xs.each(go)
    ABin(_, x, y) | AIndex(x, y) | AWhile(x, y) => {
      go(x)
      go(y)
    }
    AComp(x, clauses, _) => {
      go(x)
      for c in clauses {
        match c {
          CFor(vs, it) => {
            vs.each(add)
            go(it)
          }
          CIf(c) => go(c)
        }
      }
    }
    ANum(_) | AStr(_) | ABreak | AContinue => ()
  }
}

///|
fn Session::top_loop(self : Session, ast : Ast, env : Map[String, Expr]) -> TopLoop {
  match self.top_loops.get(ast) {
    Some(t) => t
    None => {
      let all : Array[String] = []
      let loop_vars : Array[String] = []
      loop_names(ast, all, loop_vars)
      // Constants that are not variables stay constants.
      let names = all.filter(n => env.contains(n) ||
        self.vars.contains(n) ||
        constant(n) is None)
      let (code, nframe) = compile_loop(names, ast)
      let t = { names, loop_vars, code, nframe }
      self.top_loops[ast] = t
      t
    }
  }
}

///|
/// The frame of a top-level loop: the values of its names now.
fn Session::top_frame(
  self : Session,
  t : TopLoop,
  env : Map[String, Expr],
) -> Array[Expr] {
  let frame = t.names.map(n => match env.get(n) {
    Some(v) => v
    None =>
      match self.vars.get(n) {
        Some(v) => v
        None => Sym(n)
      }
  })
  while frame.length() < t.nframe {
    frame.push(@expr.zero)
  }
  frame
}

///|
/// Puts the variables a typed run changed back where they live.
fn Session::top_write_back(
  self : Session,
  t : TopLoop,
  info : LoopInfo,
  before : Array[Expr],
  frame : Array[Expr],
  env : Map[String, Expr],
) -> Unit raise EvalError {
  for i in info.assigned {
    if i < t.names.length() && !physical_equal(frame[i], before[i]) {
      let name = t.names[i]
      if t.loop_vars.contains(name) {
        env[name] = frame[i]
      } else {
        self.assign(name, frame[i], env) |> ignore
      }
    }
  }
}

///|
/// A for loop at top level through lo..hi by st, typed as long as it can
/// be. Gives the step from which the interpreter is to go on, or None.
fn Session::top_typed_for(
  self : Session,
  ast : Ast,
  lvar : String,
  lo : Int,
  hi : Int,
  st : Int,
  env : Map[String, Expr],
) -> Int? raise EvalError {
  let t = self.top_loop(ast, env)
  guard t.code is KFor(_, _, body, _, info) && t.names.search(lvar) is Some(slot) else {
    return Some(lo)
  }
  let frame = self.top_frame(t, env)
  let before = frame.copy()
  let from = self.typed_range(info, slot, lo, hi, st, body, frame)
  self.top_write_back(t, info, before, frame, env)
  from
}

///|
/// A while loop at top level, typed as long as it can be. Gives the
/// number of steps done when the interpreter is to go on, or None.
fn Session::top_typed_while(
  self : Session,
  ast : Ast,
  env : Map[String, Expr],
) -> Int? raise EvalError {
  let t = self.top_loop(ast, env)
  guard t.code is KWhile(c, body, _, info) else { return Some(0) }
  let frame = self.top_frame(t, env)
  let before = frame.copy()
  let from = self.typed_while(info, c, body, frame)
  self.top_write_back(t, info, before, frame, env)
  from
}
