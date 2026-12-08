// List and set functions: take, drop, zip, count, unique, tally, union, …
// Sets are lists: the set functions give their results sorted, without
// repeated elements.

///|
/// The order used by sort and the set functions: numbers by value, lists
/// lexicographically, everything else in the canonical order.
pub fn value_order(u : Expr, v : Expr) -> Int {
  match (u, v) {
    (List(p), List(q)) => {
      for i in 0..<(if p.length() < q.length() { p.length() } else { q.length() }) {
        let c = value_order(p[i], q[i])
        if c != 0 {
          return c
        }
      }
      p.length().compare(q.length())
    }
    _ =>
      match (@expr.to_double(@expr.evalf(u)), @expr.to_double(@expr.evalf(v))) {
        (Some(p), Some(q)) if p != q => p.compare(q)
        _ => @expr.cmp(u, v)
      }
  }
}

///|
fn list_arg(e : Expr, name : String) -> Array[Expr] raise EvalError {
  match e {
    List(xs) => xs
    _ => raise EvalError("\{name} expects a list, got \{@expr.to_text(e)}")
  }
}

///|
/// Whether a value stands for a function: a lambda or a function's name.
fn Session::is_function_value(self : Session, f : Expr) -> Bool {
  match f {
    Fn("Lambda", _) => true
    Sym(s) => self.funcs.contains(s) || is_call_name(s)
    _ => false
  }
}

///|
/// Whether x matches: equals it, or satisfies it when it is a function.
fn Session::matches(self : Session, x : Expr, pred : Expr) -> Bool raise EvalError {
  if self.is_function_value(pred) {
    bool_of(self.apply(pred, [x])) is Some(true)
  } else {
    x == pred
  }
}

///|
/// The elements once each, in the order of their first appearance.
fn dedupe(xs : Array[Expr]) -> Array[Expr] {
  let out : Array[Expr] = []
  for x in xs {
    if !out.contains(x) {
      out.push(x)
    }
  }
  out
}

///|
fn sorted_set(xs : Array[Expr]) -> Expr {
  let ys = dedupe(xs)
  ys.sort_by(value_order)
  List(ys)
}

///|
/// A count argument: an integer, possibly negative.
fn count_arg(e : Expr, name : String) -> Int raise EvalError {
  match e.as_int() {
    Some(k) => k
    None => raise EvalError("\{name}: the count must be an integer")
  }
}

///|
/// xs[a..b]: the elements from position a to b, counting from the end for
/// negative positions.
pub fn slice_list(xs : Array[Expr], a : Int, b : Int) -> Array[Expr] raise EvalError {
  let n = xs.length()
  let lo = if a < 0 { n + a } else { a - 1 }
  let hi = if b < 0 { n + b } else { b - 1 }
  if lo < 0 || lo > n || hi >= n || hi < -1 {
    raise EvalError("the slice \{a}..\{b} is out of range (length \{n})")
  }
  if hi < lo {
    return []
  }
  xs[lo:hi + 1].to_owned()
}

///|
fn Session::list_builtin(
  self : Session,
  name : String,
  a : Array[Expr],
) -> Expr? raise EvalError {
  let r : Expr = match name {
    "take" | "drop" => {
      arity(name, a, 2, 2)
      let xs = list_arg(a[0], name)
      let n = xs.length()
      let k = count_arg(a[1], name)
      // Negative counts work from the end.
      let (lo, hi) = match (name, k >= 0) {
        ("take", true) => (0, if k < n { k } else { n })
        ("take", false) => (if -k < n { n + k } else { 0 }, n)
        (_, true) => (if k < n { k } else { n }, n)
        (_, false) => (0, if -k < n { n + k } else { 0 })
      }
      List(xs[lo:hi].to_owned())
    }
    "zip" => {
      arity(name, a, 1, 100)
      let lists = a.map(x => list_arg(x, name))
      let n = lists.fold(init=lists[0].length(), (m, l) => if l.length() < m {
        l.length()
      } else {
        m
      })
      List(Array::makei(n, i => List(lists.map(l => l[i]))))
    }
    "count" => {
      arity(name, a, 2, 2)
      let xs = list_arg(a[0], name)
      let mut c = 0
      for x in xs {
        if self.matches(x, a[1]) {
          c += 1
        }
      }
      Expr::int(c)
    }
    "position" | "positions" => {
      arity(name, a, 2, 2)
      let xs = list_arg(a[0], name)
      let out : Array[Expr] = []
      for i, x in xs {
        if self.matches(x, a[1]) {
          out.push(Expr::int(i + 1))
        }
      }
      List(out)
    }
    "unique" | "deduplicate" => {
      arity(name, a, 1, 1)
      List(dedupe(list_arg(a[0], name)))
    }
    "tally" | "counts" => {
      arity(name, a, 1, 1)
      let xs = list_arg(a[0], name)
      let keys = dedupe(xs)
      List(
        keys.map(k => List([k, Expr::int(xs.iter().filter(x => x == k).count())])),
      )
    }
    "any" | "all" => {
      arity(name, a, 1, 2)
      let (f, xs) = if a.length() == 1 {
        (None, list_arg(a[0], name))
      } else {
        (Some(a[0]), list_arg(a[1], name))
      }
      let want = name == "any"
      for x in xs {
        let v = match f {
          Some(f) => self.apply(f, [x])
          None => x
        }
        match bool_of(v) {
          Some(b) => if b == want { return Some(Bool(want)) }
          None =>
            raise EvalError(
              "\{name}: \{@expr.to_text(v)} is neither true nor false",
            )
        }
      }
      Bool(!want)
    }
    "replace_at" => {
      arity(name, a, 3, 3)
      let xs = list_arg(a[0], name).copy()
      let k = int_arg(a[1], "the index")
      let j = if k < 0 { xs.length() + k } else { k - 1 }
      if j < 0 || j >= xs.length() {
        raise EvalError("index \{k} out of range (length \{xs.length()})")
      }
      xs[j] = a[2]
      List(xs)
    }
    "list" => {
      arity(name, a, 1, 1)
      List(list_arg(a[0], name))
    }
    "takewhile" => {
      arity(name, a, 2, 2)
      let out : Array[Expr] = []
      for x in list_arg(a[1], name) {
        if !condition(self.apply(a[0], [x]), name) {
          break
        }
        out.push(x)
      }
      List(out)
    }
    "enumerate" => {
      arity(name, a, 1, 1)
      List(list_arg(a[0], name).mapi((i, x) => List([Expr::int(i + 1), x])))
    }
    "print" => {
      // Shown as outputs of the cell, in order (see `take_printed`).
      if a.length() == 1 {
        self.printed.push(a[0])
      } else {
        self.printed.push(
          Str(
            a
            .map(x => match x {
              Str(s) => s
              _ => @expr.to_text(x)
            })
            .join(" "),
          ),
        )
      }
      Str("")
    }
    "append" | "prepend" | "appended" | "prepended" => {
      arity(name, a, 2, 2)
      let xs = list_arg(a[0], name).copy()
      if name == "append" || name == "appended" {
        xs.push(a[1])
      } else {
        xs.insert(0, a[1])
      }
      List(xs)
    }
    "partition" | "chunks" => {
      arity(name, a, 2, 3)
      let xs = list_arg(a[0], name)
      let n = count_arg(a[1], name)
      let step = if a.length() == 3 { count_arg(a[2], name) } else { n }
      if n <= 0 || step <= 0 {
        raise EvalError("\{name}: the sizes must be positive integers")
      }
      // Pieces of n elements; a shorter piece at the end is dropped.
      let out : Array[Expr] = []
      let mut i = 0
      while i + n <= xs.length() {
        out.push(List(xs[i:i + n].to_owned()))
        i += step
      }
      List(out)
    }
    "sortby" | "sort_by" => {
      arity(name, a, 2, 2)
      let xs = list_arg(a[0], name)
      let keyed = xs.map(x => (self.apply(a[1], [x]), x))
      keyed.sort_by((p, q) => value_order(p.0, q.0))
      List(keyed.map(p => p.1))
    }
    "argmax" | "argmin" => {
      arity(name, a, 1, 1)
      let xs = list_arg(a[0], name)
      if xs.length() == 0 {
        raise EvalError("\{name}: the list is empty")
      }
      let mut best = 0
      for i in 1..<xs.length() {
        let c = value_order(xs[i], xs[best])
        if (name == "argmax" && c > 0) || (name == "argmin" && c < 0) {
          best = i
        }
      }
      Expr::int(best + 1)
    }
    "differences" | "diffs" => {
      arity(name, a, 1, 1)
      let xs = list_arg(a[0], name)
      List(Array::makei(Int::max(0, xs.length() - 1), i => @expr.sub(xs[i + 1], xs[i])))
    }
    "accumulate" | "cumsum" => {
      arity(name, a, 1, 1)
      let xs = list_arg(a[0], name)
      let out : Array[Expr] = []
      let mut acc = @expr.zero
      for x in xs {
        acc = @expr.add([acc, x])
        out.push(acc)
      }
      List(out)
    }
    "rotate" => {
      arity(name, a, 1, 2)
      let xs = list_arg(a[0], name)
      let n = xs.length()
      if n == 0 {
        return Some(List([]))
      }
      let k = if a.length() == 2 { count_arg(a[1], name) } else { 1 }
      // rotate(xs, 1) moves the first element to the end.
      let s = ((k % n) + n) % n
      List(Array::makei(n, i => xs[(i + s) % n]))
    }
    "groupby" | "gather" => {
      arity(name, a, 2, 2)
      let xs = list_arg(a[0], name)
      let keys : Array[Expr] = []
      let groups : Array[Array[Expr]] = []
      for x in xs {
        let k = self.apply(a[1], [x])
        match keys.search(k) {
          Some(i) => groups[i].push(x)
          None => {
            keys.push(k)
            groups.push([x])
          }
        }
      }
      List(Array::makei(keys.length(), i => List([keys[i], List(groups[i])])))
    }
    // --- sets -----------------------------------------------------------
    "union" => {
      arity(name, a, 1, 100)
      let all : Array[Expr] = []
      for l in a {
        all.push_iter(list_arg(l, name).iter())
      }
      sorted_set(all)
    }
    "intersection" | "intersect" => {
      arity(name, a, 1, 100)
      let lists = a.map(l => list_arg(l, name))
      sorted_set(
        lists[0].filter(x => lists.iter().all(l => l.contains(x))),
      )
    }
    "complement" | "setdiff" => {
      arity(name, a, 2, 100)
      let lists = a.map(l => list_arg(l, name))
      let rest = lists[1:]
      sorted_set(lists[0].filter(x => !rest.iter().any(l => l.contains(x))))
    }
    "symdiff" | "symmetric_difference" => {
      arity(name, a, 2, 2)
      let p = list_arg(a[0], name)
      let q = list_arg(a[1], name)
      let out = p.filter(x => !q.contains(x))
      out.push_iter(q.iter().filter(x => !p.contains(x)))
      sorted_set(out)
    }
    "subset" | "issubset" => {
      arity(name, a, 2, 2)
      let p = list_arg(a[0], name)
      let q = list_arg(a[1], name)
      Bool(p.iter().all(x => q.contains(x)))
    }
    "member" | "elem" => {
      arity(name, a, 2, 2)
      Bool(list_arg(a[1], name).contains(a[0]))
    }
    _ => return None
  }
  Some(r)
}
