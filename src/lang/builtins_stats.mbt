// Statistics: descriptive statistics of lists, least-squares fits,
// histograms, and probability distributions.

///|
fn real_value(e : Expr) -> Double? {
  if @expr.free_symbols(e).length() > 0 {
    return None
  }
  match @expr.to_double(@expr.evalf(e)) {
    Some(d) if !d.is_nan() => Some(d)
    _ => None
  }
}

///|
fn data_arg(e : Expr, name : String, least : Int) -> Array[Expr] raise EvalError {
  let xs = list_arg(e, name)
  if xs.length() < least {
    raise EvalError(
      if least == 1 {
        "\{name}: the list is empty"
      } else {
        "\{name} needs at least \{least} values"
      },
    )
  }
  xs
}

///|
/// The values sorted by numeric value; None if some value is not a real
/// number.
fn sorted_reals(xs : Array[Expr]) -> Array[Expr]? {
  let pairs : Array[(Double, Expr)] = []
  for x in xs {
    match real_value(x) {
      Some(d) => pairs.push((d, x))
      None => return None
    }
  }
  pairs.sort_by((p, q) => p.0.compare(q.0))
  Some(pairs.map(p => p.1))
}

///|
/// Simplify a statistic of symbolic data by expanding it.
fn tidy(e : Expr) -> Expr {
  if @expr.free_symbols(e).length() > 0 {
    @poly.expand(e)
  } else {
    e
  }
}

///|
fn mean_of(xs : Array[Expr]) -> Expr {
  @expr.div(@expr.add(xs), Expr::int(xs.length()))
}

///|
/// The sample variance, with n - 1 in the denominator.
fn variance_of(xs : Array[Expr]) -> Expr {
  let m = @expr.div(@expr.add(xs), Expr::int(xs.length()))
  let ss = @expr.add(xs.map(x => @expr.pow(@expr.sub(x, m), Expr::int(2))))
  tidy(@expr.div(ss, Expr::int(xs.length() - 1)))
}

///|
fn covariance_of(xs : Array[Expr], ys : Array[Expr]) -> Expr {
  let n = xs.length()
  let mx = @expr.div(@expr.add(xs), Expr::int(n))
  let my = @expr.div(@expr.add(ys), Expr::int(n))
  let s = @expr.add(
    Array::makei(n, i => @expr.mul([@expr.sub(xs[i], mx), @expr.sub(ys[i], my)])),
  )
  tidy(@expr.div(s, Expr::int(n - 1)))
}

///|
/// The q-quantile of sorted values, interpolating linearly between the
/// order statistics: position (n - 1) q, counted from 0.
fn quantile_of(sorted : Array[Expr], q : Expr, name : String) -> Expr raise EvalError {
  let n = sorted.length()
  match q {
    Num(r) => {
      if r.is_neg() || r.compare(@num.Rational::one()) > 0 {
        raise EvalError("\{name}: the probability must be between 0 and 1")
      }
      let h = r * @num.Rational::from_int(n - 1)
      let lo = h.floor()
      let k = lo.to_int().unwrap()
      let frac = h - @num.Rational::from_integer(lo)
      if frac.is_zero() {
        sorted[k]
      } else {
        @expr.add([
          sorted[k],
          @expr.mul([Num(frac), @expr.sub(sorted[k + 1], sorted[k])]),
        ])
      }
    }
    Float(f) => {
      if f < 0.0 || f > 1.0 {
        raise EvalError("\{name}: the probability must be between 0 and 1")
      }
      let h = f * (n - 1).to_double()
      let k = h.floor().to_int()
      let frac = h - k.to_double()
      if k >= n - 1 {
        @expr.evalf(sorted[n - 1])
      } else {
        @expr.evalf(
          @expr.add([
            sorted[k],
            @expr.mul([Float(frac), @expr.sub(sorted[k + 1], sorted[k])]),
          ]),
        )
      }
    }
    _ => raise EvalError("\{name}: the probability must be a number")
  }
}

///|
/// A "nice" step near x: 1, 2 or 5 times a power of 10.
fn nice_step(x : Double) -> Double {
  let mag = @math.pow(10.0, @math.log10(x).floor())
  let r = x / mag
  let m = if r < 1.5 { 1.0 } else if r < 3.0 { 2.0 } else if r < 7.0 { 5.0 } else { 10.0 }
  m * mag
}

///|
/// Bins [a + i w, a + (i + 1) w) for i < k, from the specification:
/// automatic, a number of bins, or [a, b, w].
fn bins_for(
  vals : Array[Double],
  spec : Expr?,
  name : String,
) -> (Double, Double, Int) raise EvalError {
  let mut lo = vals[0]
  let mut hi = vals[0]
  for v in vals {
    lo = lo.min(v)
    hi = hi.max(v)
  }
  match spec {
    Some(List([a, b, w])) =>
      match (real_value(a), real_value(b), real_value(w)) {
        (Some(a), Some(b), Some(w)) if w > 0.0 && b > a => {
          let k = ((b - a) / w - 1.0e-9).ceil().to_int()
          if k > 100000 {
            raise EvalError("\{name}: too many bins")
          }
          (a, w, k)
        }
        _ =>
          raise EvalError("\{name}: the bins [a, b, w] need a < b and a width w > 0")
      }
    Some(e) => {
      let k = match e.as_int() {
        Some(k) if k >= 1 && k <= 100000 => k
        _ =>
          raise EvalError(
            "\{name}: give the number of bins or the bins as [a, b, width]",
          )
      }
      if hi == lo {
        (lo - 0.5, 1.0 / k.to_double(), k)
      } else {
        // k equal bins; the largest value goes in the last one.
        let w = (hi - lo) / k.to_double()
        (lo, w * (1.0 + 1.0e-12), k)
      }
    }
    None => {
      let integers = vals.iter().all(v => v == v.floor())
      if integers && hi - lo <= 60.0 {
        // One bin per integer.
        (lo - 0.5, 1.0, (hi - lo).to_int() + 1)
      } else if hi == lo {
        (lo - 0.5, 1.0, 1)
      } else {
        // Sturges' rule, with a round width.
        let target = (@math.log2(vals.length().to_double()) + 1.0).ceil()
        let w = nice_step((hi - lo) / target)
        let a = (lo / w).floor() * w
        let k = ((hi - a) / w).floor().to_int() + 1
        (a, w, k)
      }
    }
  }
}

///|
fn bin_counts(vals : Array[Double], a : Double, w : Double, k : Int) -> Array[Int] {
  let counts = Array::make(k, 0)
  for v in vals {
    let i = ((v - a) / w).floor()
    if i >= 0.0 && i < k.to_double() {
      counts[i.to_int()] += 1
    }
  }
  counts
}

///|
fn real_data(xs : Array[Expr], name : String) -> Array[Double] raise EvalError {
  xs.map(x => match real_value(x) {
    Some(d) if !d.is_inf() => d
    _ => raise EvalError("\{name}: every value must be a real number")
  })
}

///|
/// Points [x, y] of the data: pairs, or values at x = 1, 2, ….
fn data_points(e : Expr, name : String) -> Array[(Expr, Expr)] raise EvalError {
  let items = data_arg(e, name, 1)
  items.mapi((i, it) => match it {
    List([x, y]) => (x, y)
    List(_) => raise EvalError("\{name}: the data must be values or [x, y] pairs")
    y => (Expr::int(i + 1), y)
  })
}

// --- distributions ---------------------------------------------------------

///|
let dist_names : Array[String] = [
  "normal", "uniform", "exponential", "poisson", "binomial_distribution",
]

///|
fn is_distribution(e : Expr) -> Bool {
  match e {
    Fn(name, _) => dist_names.contains(name)
    _ => false
  }
}

///|
fn positive_param(e : Expr, what : String, name : String) -> Unit raise EvalError {
  match real_value(e) {
    Some(v) if v <= 0.0 => raise EvalError("\{name}: \{what} must be positive")
    None if @expr.free_symbols(e).length() == 0 =>
      raise EvalError("\{name}: \{what} must be a real number")
    _ => ()
  }
}

///|
fn make_distribution(name : String, a : Array[Expr]) -> Expr raise EvalError {
  match name {
    "normal" => {
      arity(name, a, 0, 2)
      let mu = if a.length() >= 1 { a[0] } else { @expr.zero }
      let sigma = if a.length() == 2 { a[1] } else { @expr.one }
      positive_param(sigma, "the standard deviation", name)
      Fn(name, [mu, sigma])
    }
    "uniform" => {
      arity(name, a, 0, 2)
      if a.length() == 1 {
        raise EvalError("uniform expects (a, b), or nothing for (0, 1)")
      }
      let (lo, hi) = if a.length() == 2 {
        (a[0], a[1])
      } else {
        (@expr.zero, @expr.one)
      }
      match (real_value(lo), real_value(hi)) {
        (Some(l), Some(h)) if l >= h =>
          raise EvalError("uniform: needs a < b")
        _ => ()
      }
      Fn(name, [lo, hi])
    }
    "exponential" => {
      arity(name, a, 1, 1)
      positive_param(a[0], "the rate", name)
      Fn(name, a)
    }
    "poisson" => {
      arity(name, a, 1, 1)
      positive_param(a[0], "the mean", name)
      Fn(name, a)
    }
    _ => {
      arity(name, a, 2, 2)
      match a[0] {
        Num(r) if r.is_integer() && !r.is_neg() => ()
        Sym(_) => ()
        _ =>
          raise EvalError(
            "binomial_distribution: the number of trials must be a non-negative integer",
          )
      }
      match real_value(a[1]) {
        Some(p) if p < 0.0 || p > 1.0 =>
          raise EvalError("binomial_distribution: p must be between 0 and 1")
        _ => ()
      }
      Fn(name, a)
    }
  }
}

///|
fn dist_mean(d : Expr) -> Expr {
  match d {
    Fn("normal", [mu, _]) => mu
    Fn("uniform", [a, b]) => @expr.div(@expr.add([a, b]), Expr::int(2))
    Fn("exponential", [l]) => @expr.div(@expr.one, l)
    Fn("poisson", [l]) => l
    Fn(_, [n, p]) => @expr.mul([n, p])
    _ => d
  }
}

///|
fn dist_variance(d : Expr) -> Expr {
  match d {
    Fn("normal", [_, s]) => @expr.pow(s, Expr::int(2))
    Fn("uniform", [a, b]) =>
      @expr.div(@expr.pow(@expr.sub(b, a), Expr::int(2)), Expr::int(12))
    Fn("exponential", [l]) => @expr.div(@expr.one, @expr.pow(l, Expr::int(2)))
    Fn("poisson", [l]) => l
    Fn(_, [n, p]) => tidy(@expr.mul([n, p, @expr.sub(@expr.one, p)]))
    _ => d
  }
}

///|
fn is_discrete(d : Expr) -> Bool {
  d is Fn("poisson" | "binomial_distribution", _)
}

///|
/// An integer k for a discrete distribution, or None if x is not one.
fn integer_point(x : Expr) -> @num.Integer? {
  match x {
    Num(r) if r.is_integer() => Some(r.num())
    _ => None
  }
}

///|
fn dist_pdf(d : Expr, x : Expr) -> Expr {
  let unevaluated = Expr::Fn("pdf", [d, x])
  match d {
    Fn("normal", [mu, s]) =>
      @expr.div(
        @expr.exp(
          @expr.neg(
            @expr.div(
              @expr.pow(@expr.sub(x, mu), Expr::int(2)),
              @expr.mul([Expr::int(2), @expr.pow(s, Expr::int(2))]),
            ),
          ),
        ),
        @expr.mul([s, @expr.sqrt(@expr.mul([Expr::int(2), Const("pi")]))]),
      )
    Fn("uniform", [a, b]) =>
      match (real_value(x), real_value(a), real_value(b)) {
        (Some(v), Some(l), Some(h)) =>
          if v >= l && v <= h {
            @expr.div(@expr.one, @expr.sub(b, a))
          } else {
            @expr.zero
          }
        _ => unevaluated
      }
    Fn("exponential", [l]) =>
      match real_value(x) {
        Some(v) =>
          if v >= 0.0 {
            @expr.mul([l, @expr.exp(@expr.neg(@expr.mul([l, x])))])
          } else {
            @expr.zero
          }
        None => unevaluated
      }
    Fn("poisson", [l]) =>
      match integer_point(x) {
        Some(k) if !k.is_neg() =>
          @expr.div(
            @expr.mul([@expr.pow(l, x), @expr.exp(@expr.neg(l))]),
            @expr.func("factorial", [x]),
          )
        Some(_) => @expr.zero
        None =>
          match real_value(x) {
            Some(_) => @expr.zero
            None => unevaluated
          }
      }
    Fn(_, [n, p]) =>
      match (integer_point(x), integer_point(n)) {
        (Some(k), Some(nn)) =>
          if k.is_neg() || k.compare(nn) > 0 {
            @expr.zero
          } else {
            tidy(
              @expr.mul([
                @expr.func("binomial", [n, x]),
                @expr.pow(p, x),
                @expr.pow(@expr.sub(@expr.one, p), @expr.sub(n, x)),
              ]),
            )
          }
        (None, Some(_)) =>
          match real_value(x) {
            Some(_) => @expr.zero
            None => unevaluated
          }
        _ => unevaluated
      }
    _ => unevaluated
  }
}

///|
fn dist_cdf(d : Expr, x : Expr) -> Expr raise EvalError {
  let unevaluated = Expr::Fn("cdf", [d, x])
  match d {
    Fn("normal", [mu, s]) =>
      @expr.div(
        @expr.add([
          @expr.one,
          @expr.func("erf", [
            @expr.div(
              @expr.sub(x, mu),
              @expr.mul([s, @expr.sqrt(Expr::int(2))]),
            ),
          ]),
        ]),
        Expr::int(2),
      )
    Fn("uniform", [a, b]) =>
      match (real_value(x), real_value(a), real_value(b)) {
        (Some(v), Some(l), Some(h)) =>
          if v <= l {
            @expr.zero
          } else if v >= h {
            @expr.one
          } else {
            @expr.div(@expr.sub(x, a), @expr.sub(b, a))
          }
        _ => unevaluated
      }
    Fn("exponential", [l]) =>
      match real_value(x) {
        Some(v) =>
          if v <= 0.0 {
            @expr.zero
          } else {
            @expr.sub(@expr.one, @expr.exp(@expr.neg(@expr.mul([l, x]))))
          }
        None => unevaluated
      }
    Fn(_, _) if is_discrete(d) =>
      match real_value(x) {
        Some(v) => {
          if v < 0.0 {
            return @expr.zero
          }
          let top = match d {
            Fn(_, [n, _]) =>
              match integer_point(n) {
                Some(nn) =>
                  match nn.to_int() {
                    Some(nn) => nn.to_double()
                    None => return unevaluated
                  }
                None => return unevaluated
              }
            _ => 1.0e18
          }
          let k = v.floor().min(top)
          if k > 100000.0 {
            raise EvalError("cdf: the sum would have more than 100000 terms")
          }
          let terms = Array::makei(k.to_int() + 1, j => dist_pdf(d, Expr::int(j)))
          tidy(@expr.add(terms))
        }
        None => unevaluated
      }
    _ => unevaluated
  }
}

///|
/// The double value of cdf(d, x), for a distribution with numeric
/// parameters.
fn cdf_double(d : Expr, x : Double) -> Double raise EvalError {
  match real_value(dist_cdf(d, Float(x))) {
    Some(v) => v
    None => raise EvalError("quantile: the parameters must be numbers")
  }
}

///|
fn dist_quantile(d : Expr, q : Expr) -> Expr raise EvalError {
  let qv = match real_value(q) {
    Some(v) if v >= 0.0 && v <= 1.0 => v
    Some(_) => raise EvalError("quantile: the probability must be between 0 and 1")
    None => return Fn("quantile", [d, q])
  }
  match d {
    Fn("uniform", [a, b]) => return @expr.add([a, @expr.mul([q, @expr.sub(b, a)])])
    Fn("exponential", [l]) =>
      return @expr.neg(@expr.div(@expr.log(@expr.sub(@expr.one, q)), l))
    Fn("normal", [mu, _]) if q is Num(r) && r == @num.Rational::frac(1, 2) => return mu
    _ => ()
  }
  if qv == 0.0 || qv == 1.0 {
    return match d {
      Fn("normal", _) => if qv == 0.0 { Const("-oo") } else { Const("oo") }
      Fn("poisson", _) => if qv == 0.0 { @expr.zero } else { Const("oo") }
      Fn(_, [n, _]) => if qv == 0.0 { @expr.zero } else { n }
      _ => Fn("quantile", [d, q])
    }
  }
  if is_discrete(d) {
    // The smallest k with cdf(k) >= q.
    let mut k = 0
    let mut acc = 0.0
    while k <= 10000000 {
      match real_value(dist_pdf(d, Expr::int(k))) {
        Some(p) => acc = acc + p
        None => raise EvalError("quantile: the parameters must be numbers")
      }
      if acc >= qv - 1.0e-12 {
        return Expr::int(k)
      }
      k += 1
    }
    raise EvalError("quantile: not found")
  }
  // A continuous distribution: bisection on the cdf.
  let (mu, s) = match (d, real_value(dist_mean(d)), real_value(dist_variance(d))) {
    (_, Some(m), Some(v)) => (m, v.sqrt())
    _ => raise EvalError("quantile: the parameters must be numbers")
  }
  let mut lo = mu - 40.0 * s
  let mut hi = mu + 40.0 * s
  for _ in 0..<200 {
    let mid = (lo + hi) / 2.0
    if cdf_double(d, mid) < qv {
      lo = mid
    } else {
      hi = mid
    }
  }
  Float((lo + hi) / 2.0)
}

///|
/// One draw from a distribution with numeric parameters.
fn dist_draw(d : Expr, rng : Rng) -> Expr raise EvalError {
  let par = (e : Expr) => match real_value(e) {
    Some(v) => v
    None => raise EvalError("random: the parameters of \{@expr.to_text(d)} must be numbers")
  }
  let gauss = () => {
    // Box–Muller.
    let u = 1.0 - rng.uniform()
    let v = rng.uniform()
    (-2.0 * @math.ln(u)).sqrt() * @math.cos(2.0 * @expr.pi_double * v)
  }
  match d {
    Fn("normal", [mu, s]) => Float(par(mu) + par(s) * gauss())
    Fn("uniform", [a, b]) => {
      let a = par(a)
      Float(a + (par(b) - a) * rng.uniform())
    }
    Fn("exponential", [l]) => Float(-@math.ln(1.0 - rng.uniform()) / par(l))
    Fn("poisson", [l]) => {
      let l = par(l)
      if l > 500.0 {
        // The normal approximation.
        let v = (l + l.sqrt() * gauss()).round()
        return Expr::int(if v < 0.0 { 0 } else { v.to_int() })
      }
      // Inversion: walk up the cumulative probabilities.
      let u = rng.uniform()
      let mut k = 0
      let mut p = @math.exp(-l)
      let mut acc = p
      while u > acc && k < 100000 {
        k += 1
        p = p * l / k.to_double()
        acc = acc + p
      }
      Expr::int(k)
    }
    Fn(_, [n, p]) => {
      let n = par(n).to_int()
      let p = par(p)
      if n <= 1000 {
        let mut k = 0
        for _ in 0..<n {
          if rng.uniform() < p {
            k += 1
          }
        }
        return Expr::int(k)
      }
      let v = (n.to_double() * p + (n.to_double() * p * (1.0 - p)).sqrt() * gauss()).round()
      Expr::int(if v < 0.0 { 0 } else if v > n.to_double() { n } else { v.to_int() })
    }
    _ => raise EvalError("random: \{@expr.to_text(d)} is not a distribution")
  }
}

///|
fn Session::stats_builtin(
  self : Session,
  name : String,
  a : Array[Expr],
) -> Expr? raise EvalError {
  ignore(self)
  let r : Expr = match name {
    "normal" | "uniform" | "exponential" | "poisson" | "binomial_distribution" =>
      make_distribution(name, a)
    "mean" | "average" => {
      arity(name, a, 1, 1)
      if is_distribution(a[0]) {
        return Some(dist_mean(a[0]))
      }
      mean_of(data_arg(a[0], name, 1))
    }
    "median" => {
      arity(name, a, 1, 1)
      let xs = data_arg(a[0], name, 1)
      match sorted_reals(xs) {
        Some(s) => quantile_of(s, Num(@num.Rational::frac(1, 2)), name)
        None => raise EvalError("median: the values must be real numbers")
      }
    }
    "mode" | "commonest" => {
      arity(name, a, 1, 1)
      let xs = data_arg(a[0], name, 1)
      // The most frequent values, in order of first appearance.
      let counts : Map[Expr, Int] = Map([])
      let order : Array[Expr] = []
      for x in xs {
        match counts.get(x) {
          Some(c) => counts[x] = c + 1
          None => {
            counts[x] = 1
            order.push(x)
          }
        }
      }
      let top = order.fold(init=0, (m, x) => Int::max(m, counts.get(x).unwrap()))
      List(order.filter(x => counts.get(x).unwrap() == top))
    }
    "variance" | "var" => {
      arity(name, a, 1, 1)
      if is_distribution(a[0]) {
        return Some(dist_variance(a[0]))
      }
      variance_of(data_arg(a[0], name, 2))
    }
    "stdev" | "std" | "standard_deviation" => {
      arity(name, a, 1, 1)
      match a[0] {
        Fn("normal", [_, s]) => return Some(s)
        Fn("exponential", [l]) => return Some(@expr.div(@expr.one, l))
        Fn("uniform", [lo, hi]) =>
          return Some(
            @expr.div(@expr.sub(hi, lo), @expr.mul([Expr::int(2), @expr.sqrt(Expr::int(3))])),
          )
        d if is_distribution(d) => return Some(@expr.sqrt(dist_variance(d)))
        _ => ()
      }
      @expr.sqrt(variance_of(data_arg(a[0], name, 2)))
    }
    "quantile" => {
      arity(name, a, 2, 2)
      if is_distribution(a[0]) {
        return Some(thread(a[1], q => dist_quantile(a[0], q)))
      }
      let xs = data_arg(a[0], name, 1)
      match sorted_reals(xs) {
        Some(s) => thread(a[1], q => quantile_of(s, q, name))
        None => raise EvalError("quantile: the values must be real numbers")
      }
    }
    "quartiles" => {
      arity(name, a, 1, 1)
      let xs = data_arg(a[0], name, 1)
      match sorted_reals(xs) {
        Some(s) =>
          List(
            [Expr::rat(1, 4), Expr::rat(1, 2), Expr::rat(3, 4)].map(q => quantile_of(
              s, q, name,
            )),
          )
        None => raise EvalError("quartiles: the values must be real numbers")
      }
    }
    "covariance" | "cov" | "correlation" | "corr" => {
      arity(name, a, 2, 2)
      let xs = data_arg(a[0], name, 2)
      let ys = data_arg(a[1], name, 2)
      if xs.length() != ys.length() {
        raise EvalError(
          "\{name}: the lists have different lengths (\{xs.length()} and \{ys.length()})",
        )
      }
      let c = covariance_of(xs, ys)
      if name == "covariance" || name == "cov" {
        c
      } else {
        let v = @expr.mul([variance_of(xs), variance_of(ys)])
        if v is Num(r) && r.is_zero() {
          raise EvalError("correlation: a list has no variation")
        }
        tidy(@expr.div(c, @expr.sqrt(v)))
      }
    }
    "geometric_mean" => {
      arity(name, a, 1, 1)
      let xs = data_arg(a[0], name, 1)
      @expr.pow(@expr.mul(xs), Expr::rat(1, xs.length()))
    }
    "harmonic_mean" => {
      arity(name, a, 1, 1)
      let xs = data_arg(a[0], name, 1)
      tidy(
        @expr.div(
          Expr::int(xs.length()),
          @expr.add(xs.map(x => @expr.div(@expr.one, x))),
        ),
      )
    }
    "standardize" | "zscore" => {
      arity(name, a, 1, 1)
      let xs = data_arg(a[0], name, 2)
      let m = mean_of(xs)
      let s = @expr.sqrt(variance_of(xs))
      if s is Num(r) && r.is_zero() {
        raise EvalError("standardize: the values have no variation")
      }
      List(xs.map(x => tidy(@expr.div(@expr.sub(x, m), s))))
    }
    "fit" => {
      arity(name, a, 3, 3)
      let pts = data_points(a[0], name)
      let x = match a[2] {
        Sym(s) => s
        _ => raise EvalError("fit: the third argument must be the variable")
      }
      let basis : Array[Expr] = match a[1] {
        List(fs) if fs.length() > 0 => fs
        e =>
          match e.as_int() {
            Some(d) if d >= 0 && d <= 50 =>
              Array::makei(d + 1, k => @expr.pow(Sym(x), Expr::int(k)))
            _ =>
              raise EvalError(
                "fit: the second argument must be a list of functions of \{x} or a degree",
              )
          }
      }
      if pts.length() < basis.length() {
        raise EvalError(
          "fit: \{basis.length()} functions need at least \{basis.length()} points",
        )
      }
      // Least squares: the normal equations AᵀA c = Aᵀy.
      // Floats are solved for exactly, as the decimals they show, and the
      // coefficients made floats at the end: the normal equations would
      // otherwise add rounding errors.
      let floats = pts.iter().any(p => p.0 is Float(_) || p.1 is Float(_))
      let exact = (e : Expr) => match e {
        Float(_) =>
          Expr::Num(
            @expr.decimal_approximation(e, 20) catch {
              _ => raise EvalError("fit: the data must be finite numbers")
            },
          )
        _ => e
      }
      let pts = if floats {
        pts.map(p => (exact(p.0), exact(p.1)))
      } else {
        pts
      }
      let mut at = basis.map(f => pts.map(p => @expr.subs(f, Sym(x), p.0)))
      if floats && at.iter().any(r => r.iter().any(v => !(v is Num(_)))) {
        at = at.map(r => r.map(@expr.evalf))
      }
      let m = basis.length()
      let ata = Array::makei(m, i => Array::makei(m, j => @expr.add(
        Array::makei(pts.length(), k => @expr.mul([at[i][k], at[j][k]])),
      )))
      let aty = Array::makei(m, i => @expr.add(
        Array::makei(pts.length(), k => @expr.mul([at[i][k], pts[k].1])),
      ))
      match @solve.linsolve(ata, aty, _ => @expr.zero) {
        Some(c) => {
          let c = if floats { c.map(@expr.evalf) } else { c }
          @expr.add(Array::makei(m, i => @expr.mul([c[i], basis[i]])))
        }
        None => raise EvalError("fit: the functions are not independent on the data")
      }
    }
    "bin_counts" => {
      arity(name, a, 1, 2)
      let vals = real_data(data_arg(a[0], name, 1), name)
      let spec = if a.length() == 2 { Some(a[1]) } else { None }
      let (lo, w, k) = bins_for(vals, spec, name)
      ignore(lo)
      ignore(w)
      List(bin_counts(vals, lo, w, k).map(Expr::int))
    }
    "histogram" => {
      arity(name, a, 1, 2)
      let vals = real_data(data_arg(a[0], name, 1), name)
      let spec = if a.length() == 2 { Some(a[1]) } else { None }
      let (lo, w, k) = bins_for(vals, spec, name)
      let counts = bin_counts(vals, lo, w, k)
      Fn(
        "Histogram",
        [
          List(
            counts.mapi((i, c) => List([
              Float(lo + w * i.to_double()),
              Float(lo + w * (i + 1).to_double()),
              Expr::int(c),
            ])),
          ),
        ],
      )
    }
    "pdf" | "pmf" => {
      arity(name, a, 2, 2)
      guard is_distribution(a[0]) else {
        raise EvalError("\{name} expects a distribution, such as normal(0, 1)")
      }
      thread(a[1], x => dist_pdf(a[0], x))
    }
    "cdf" => {
      arity(name, a, 2, 2)
      guard is_distribution(a[0]) else {
        raise EvalError("cdf expects a distribution, such as normal(0, 1)")
      }
      thread(a[1], x => dist_cdf(a[0], x))
    }
    _ => return None
  }
  Some(r)
}
