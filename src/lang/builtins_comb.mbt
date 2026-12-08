// Combinatorics: counting functions (stirling2, bell, partitions, …) and
// the lists they count (permutations, combinations, subsets, tuples, …).

///|
/// The most elements a generated list may have.
let max_generated : Int = 200000

///|
fn big(i : @num.Integer) -> Expr {
  Expr::integer(i)
}

///|
fn small(i : Int) -> @num.Integer {
  @num.Integer::from_int(i)
}

///|
/// A non-negative integer argument; None for a symbolic one, which leaves
/// the call unevaluated.
fn count_of(e : Expr, name : String, limit : Int) -> Int? raise EvalError {
  match e {
    Num(r) if r.is_integer() =>
      match r.num().to_int() {
        Some(k) if k >= 0 && k <= limit => Some(k)
        Some(k) if k < 0 =>
          raise EvalError("\{name}: \{k} is negative; it needs a non-negative integer")
        _ => raise EvalError("\{name}: \{@expr.to_text(e)} is too large (at most \{limit})")
      }
    Num(_) | Float(_) =>
      raise EvalError("\{name}: \{@expr.to_text(e)} is not an integer")
    _ => None
  }
}

///|
fn check_size(name : String, n : Double) -> Unit raise EvalError {
  if n > max_generated.to_double() {
    raise EvalError(
      "\{name}: the result would have \{n} elements (at most \{max_generated})",
    )
  }
}

///|
fn factorial_int(n : Int) -> @num.Integer {
  let mut f = @num.Integer::one()
  for i in 2..=n {
    f = f * small(i)
  }
  f
}

///|
/// Stirling numbers of the second kind S(n, k), and of the first kind s(n, k)
/// (signed), by their recurrences.
fn stirling(n : Int, k : Int, first : Bool) -> @num.Integer {
  if k > n {
    return @num.Integer::zero()
  }
  // row[j] = S(i, j)
  let row = Array::make(k + 1, @num.Integer::zero())
  row[0] = @num.Integer::one()
  for i in 1..=n {
    let top = if i < k { i } else { k }
    for jj in 0..=top {
      let j = top - jj
      let prev = if j == 0 { @num.Integer::zero() } else { row[j - 1] }
      row[j] = if first {
        prev - small(i - 1) * row[j]
      } else {
        prev + small(j) * row[j]
      }
    }
  }
  row[k]
}

///|
/// The number of partitions of 0..n, by Euler's pentagonal number theorem.
fn partition_counts(n : Int) -> Array[@num.Integer] {
  let p = Array::make(n + 1, @num.Integer::zero())
  p[0] = @num.Integer::one()
  for m in 1..=n {
    let mut s = @num.Integer::zero()
    let mut k = 1
    while true {
      let g1 = k * (3 * k - 1) / 2
      if g1 > m {
        break
      }
      let g2 = k * (3 * k + 1) / 2
      let t = if g2 <= m { p[m - g1] + p[m - g2] } else { p[m - g1] }
      s = if k % 2 == 1 { s + t } else { s - t }
      k += 1
    }
    p[m] = s
  }
  p
}

///|
/// The k-element combinations of positions 0..n-1, in lexicographic order.
fn combos(n : Int, k : Int, out : Array[Array[Int]]) -> Unit {
  let cur : Array[Int] = []
  fn go(start : Int) {
    if cur.length() == k {
      out.push(cur.copy())
      return
    }
    for i in start..<(n - (k - cur.length()) + 1) {
      cur.push(i)
      go(i + 1)
      cur.pop() |> ignore
    }
  }
  go(0)
}

///|
fn binomial_double(n : Int, k : Int) -> Double {
  let mut r = 1.0
  for i in 0..<k {
    r = r * (n - i).to_double() / (i + 1).to_double()
  }
  r
}

///|
fn Session::comb_builtin(
  self : Session,
  name : String,
  a : Array[Expr],
) -> Expr? raise EvalError {
  ignore(self)
  let r : Expr = match name {
    "permutations" => {
      arity(name, a, 1, 2)
      let xs = list_arg(a[0], name)
      let n = xs.length()
      let k = if a.length() == 2 {
        match count_of(a[1], name, n) {
          Some(k) => k
          None => raise EvalError("permutations: the length must be an integer")
        }
      } else {
        n
      }
      let mut size = 1.0
      for i in 0..<k {
        size = size * (n - i).to_double()
      }
      check_size(name, size)
      // In lexicographic order of the positions.
      let out : Array[Expr] = []
      let used = Array::make(n, false)
      let cur : Array[Expr] = []
      fn go() {
        if cur.length() == k {
          out.push(List(cur.copy()))
          return
        }
        for i in 0..<n {
          if !used[i] {
            used[i] = true
            cur.push(xs[i])
            go()
            cur.pop() |> ignore
            used[i] = false
          }
        }
      }
      go()
      List(out)
    }
    "combinations" => {
      arity(name, a, 2, 2)
      let xs = list_arg(a[0], name)
      let n = xs.length()
      let k = match count_of(a[1], name, 1000000) {
        Some(k) => k
        None => raise EvalError("combinations: the size must be an integer")
      }
      if k > n {
        return Some(List([]))
      }
      check_size(name, binomial_double(n, k))
      let idx : Array[Array[Int]] = []
      combos(n, k, idx)
      List(idx.map(c => List(c.map(i => xs[i]))))
    }
    "subsets" | "powerset" => {
      arity(name, a, 1, 1)
      let xs = list_arg(a[0], name)
      let n = xs.length()
      check_size(name, @math.pow(2.0, n.to_double()))
      // By size, then in lexicographic order of the positions.
      let out : Array[Expr] = []
      for k in 0..=n {
        let idx : Array[Array[Int]] = []
        combos(n, k, idx)
        for c in idx {
          out.push(List(c.map(i => xs[i])))
        }
      }
      List(out)
    }
    "tuples" | "cartesian" => {
      arity(name, a, 1, 100)
      // tuples(xs, k): the k-tuples of elements of xs; tuples([l1, l2, …])
      // or cartesian(l1, l2, …): the cartesian product.
      let lists : Array[Array[Expr]] = if name == "tuples" && a.length() == 2 {
        let xs = list_arg(a[0], name)
        match count_of(a[1], name, 1000) {
          Some(k) => Array::make(k, xs)
          None => raise EvalError("tuples: the length must be an integer")
        }
      } else if name == "tuples" {
        arity(name, a, 1, 2)
        list_arg(a[0], name).map(l => list_arg(l, name))
      } else {
        a.map(l => list_arg(l, name))
      }
      let size = lists.fold(init=1.0, (s, l) => s * l.length().to_double())
      check_size(name, size)
      let out : Array[Expr] = []
      let cur : Array[Expr] = []
      fn go(i : Int) {
        if i == lists.length() {
          out.push(List(cur.copy()))
          return
        }
        for x in lists[i] {
          cur.push(x)
          go(i + 1)
          cur.pop() |> ignore
        }
      }
      go(0)
      List(out)
    }
    "stirling1" | "stirling2" => {
      arity(name, a, 2, 2)
      match (count_of(a[0], name, 2000), count_of(a[1], name, 2000)) {
        (Some(n), Some(k)) => big(stirling(n, k, name == "stirling1"))
        _ => Fn(name, a)
      }
    }
    "bell" => {
      arity(name, a, 1, 1)
      match count_of(a[0], name, 2000) {
        Some(n) => {
          // The Bell triangle: each row starts with the last of the previous.
          let mut row = [@num.Integer::one()]
          for _ in 0..<n {
            let next = [row[row.length() - 1]]
            for x in row {
              next.push(next[next.length() - 1] + x)
            }
            row = next
          }
          big(row[0])
        }
        None => Fn(name, a)
      }
    }
    "catalan" => {
      arity(name, a, 1, 1)
      match count_of(a[0], name, 100000) {
        Some(n) => {
          // C(n) = (2n)! / (n! (n + 1)!)
          let mut c = @num.Integer::one()
          for i in 0..<n {
            c = (c * small(2 * (2 * i + 1))).exact_div(small(i + 2))
          }
          big(c)
        }
        None => Fn(name, a)
      }
    }
    "partitions" => {
      arity(name, a, 1, 1)
      match count_of(a[0], name, 20000) {
        Some(n) => big(partition_counts(n)[n])
        None => Fn(name, a)
      }
    }
    "integer_partitions" => {
      arity(name, a, 1, 2)
      let n = match count_of(a[0], name, 200) {
        Some(n) => n
        None => raise EvalError("integer_partitions expects an integer")
      }
      let most = if a.length() == 2 {
        match count_of(a[1], name, 1000000) {
          Some(k) => k
          None => raise EvalError("integer_partitions: the number of parts must be an integer")
        }
      } else {
        n
      }
      if most >= n {
        check_size(name, partition_counts(n)[n].to_double())
      }
      // Largest parts first, in reverse lexicographic order.
      let out : Array[Expr] = []
      let cur : Array[Int] = []
      fn go(rest : Int, cap : Int) raise EvalError {
        if rest == 0 {
          out.push(List(cur.map(Expr::int)))
          if out.length() > max_generated {
            check_size(name, out.length().to_double())
          }
          return
        }
        if cur.length() == most {
          return
        }
        let top = if cap < rest { cap } else { rest }
        for pp in 0..<top {
          let part = top - pp
          cur.push(part)
          go(rest - part, part)
          cur.pop() |> ignore
        }
      }
      go(n, n)
      List(out)
    }
    "multinomial" => {
      arity(name, a, 1, 100)
      let ks : Array[Int] = []
      for x in a {
        match count_of(x, name, 100000) {
          Some(k) => ks.push(k)
          None => return Some(Fn(name, a))
        }
      }
      let total = ks.fold(init=0, (s, k) => s + k)
      let mut r = factorial_int(total)
      for k in ks {
        r = r.exact_div(factorial_int(k))
      }
      big(r)
    }
    "subfactorial" | "derangements" => {
      arity(name, a, 1, 1)
      match count_of(a[0], name, 100000) {
        Some(n) => {
          // D(n) = (n - 1) (D(n - 1) + D(n - 2)), D(0) = 1, D(1) = 0.
          let mut d0 = @num.Integer::one()
          let mut d1 = @num.Integer::zero()
          if n == 0 {
            return Some(@expr.one)
          }
          for i in 2..=n {
            let d2 = small(i - 1) * (d1 + d0)
            d0 = d1
            d1 = d2
          }
          big(d1)
        }
        None => Fn(name, a)
      }
    }
    "factorial2" | "doublefactorial" => {
      arity(name, a, 1, 1)
      match a[0] {
        Num(r) if r.is_integer() && r.num().to_int() == Some(-1) => @expr.one
        _ =>
          match count_of(a[0], name, 100000) {
            Some(n) => {
              let mut f = @num.Integer::one()
              let mut i = n
              while i > 1 {
                f = f * small(i)
                i -= 2
              }
              big(f)
            }
            None => Fn(name, a)
          }
      }
    }
    "pochhammer" | "rising_factorial" | "falling_factorial" => {
      arity(name, a, 2, 2)
      match count_of(a[1], name, 100000) {
        Some(n) => {
          let sign = if name == "falling_factorial" { -1 } else { 1 }
          @expr.mul(Array::makei(n, i => @expr.add([a[0], Expr::int(sign * i)])))
        }
        None => Fn(name, a)
      }
    }
    "harmonic" => {
      arity(name, a, 1, 2)
      let r = if a.length() == 2 {
        match a[1].as_int() {
          Some(r) if r >= 1 => r
          _ => return Some(Fn(name, a))
        }
      } else {
        1
      }
      match a[0] {
        Const("oo") if r <= 1 => @expr.infinity
        Const("oo") => @expr.func("zeta", [Expr::int(r)])
        _ =>
          match count_of(a[0], name, 100000) {
            Some(n) => {
              // Sum 1/k^r with a common denominator, exactly.
              let mut num = @num.Integer::zero()
              let mut den = @num.Integer::one()
              for k in 1..=n {
                let d = small(k).pow(r)
                num = num * d + den
                den = den * d
                let g = @num.Integer::gcd(num, den)
                num = num.exact_div(g)
                den = den.exact_div(g)
              }
              @expr.div(big(num), big(den))
            }
            None => Fn(name, a)
          }
      }
    }
    _ => return None
  }
  Some(r)
}
