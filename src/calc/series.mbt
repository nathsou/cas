// Truncated Laurent series in a local variable t:
//   sum_i cs[i] * t^(val + i) + O(t^prec)

///|
priv struct Series {
  val : Int32
  cs : Array[Expr]
  prec : Int32
}

///|
fn simp(c : Expr) -> Expr {
  @poly.cancel(c)
}

///|
fn Series::normalize(self : Series) -> Series {
  let mut i = 0
  let n = Int32::min(self.cs.length(), self.prec - self.val)
  while i < n && self.cs[i].is_zero() {
    i += 1
  }
  if i == 0 && n == self.cs.length() {
    return self
  }
  { val: self.val + i, cs: self.cs[i:n].to_owned(), prec: self.prec, }
}

///|
fn Series::constant(c : Expr, prec : Int32) -> Series {
  if c.is_zero() {
    { val: prec, cs: [], prec, }
  } else {
    { val: 0, cs: [c], prec, }
  }
}

///|
fn Series::coef(self : Series, k : Int32) -> Expr {
  let i = k - self.val
  if i >= 0 && i < self.cs.length() {
    self.cs[i]
  } else {
    @expr.zero
  }
}

///|
fn Series::is_zero(self : Series) -> Bool {
  self.cs.length() == 0
}

///|
fn Series::add(self : Series, o : Series) -> Series {
  let prec = Int32::min(self.prec, o.prec)
  let val = Int32::min(self.val, o.val)
  if val >= prec {
    return { val: prec, cs: [], prec, }
  }
  let cs = Array::makei(prec - val, i => {
    let k = val + i
    simp(@expr.add([self.coef(k), o.coef(k)]))
  })
  ({ val, cs, prec, } : Series).normalize()
}

///|
fn Series::neg(self : Series) -> Series {
  { val: self.val, cs: self.cs.map(@expr.neg), prec: self.prec, }
}

///|
fn Series::scale(self : Series, c : Expr) -> Series {
  (
    {
      val: self.val,
      cs: self.cs.map(x => simp(@expr.mul([c, x]))),
      prec: self.prec,
    } : Series).normalize()
}

///|
fn Series::mul(self : Series, o : Series) -> Series {
  if self.is_zero() || o.is_zero() {
    let prec = Int32::min(self.prec + o.val, o.prec + self.val)
    return { val: prec, cs: [], prec, }
  }
  let val = self.val + o.val
  let prec = Int32::min(self.prec + o.val, o.prec + self.val)
  let n = prec - val
  if n <= 0 {
    return { val: prec, cs: [], prec, }
  }
  let cs = Array::makei(n, k => {
    let terms : Array[Expr] = []
    for i in 0..<=k {
      if i < self.cs.length() && k - i < o.cs.length() {
        terms.push(@expr.mul([self.cs[i], o.cs[k - i]]))
      }
    }
    simp(@expr.add(terms))
  })
  ({ val, cs, prec, } : Series).normalize()
}

///|
fn Series::inv(self : Series) -> Series? {
  let s = self.normalize()
  if s.is_zero() {
    return None
  }
  let rel = s.prec - s.val
  let a0inv = simp(@expr.pow(s.cs[0], @expr.minus_one))
  let b : Array[Expr] = [a0inv]
  for k in 1..<rel {
    let terms : Array[Expr] = []
    for i in 1..<=k {
      if i < s.cs.length() {
        terms.push(@expr.mul([s.cs[i], b[k - i]]))
      }
    }
    b.push(simp(@expr.mul([@expr.neg(@expr.add(terms)), a0inv])))
  }
  Some(({ val: -s.val, cs: b, prec: -s.val + rel, } : Series).normalize())
}

///|
fn Series::pow_int(self : Series, n : Int32) -> Series? {
  if n < 0 {
    return match self.inv() {
      Some(i) => i.pow_int(-n)
      None => None
    }
  }
  let mut result = Series::constant(
    @expr.one,
    self.prec - self.val + Int32::max(0, n * self.val),
  )
  let mut base = self
  let mut k = n
  while k > 0 {
    if (k & 1) == 1 {
      result = result.mul(base)
    }
    k = k >> 1
    if k > 0 {
      base = base.mul(base)
    }
  }
  Some(result)
}

///|
fn Series::deriv(self : Series) -> Series {
  let cs = self.cs.mapi((i, c) => simp(@expr.mul([ex_int(self.val + i), c])))
  ({ val: self.val - 1, cs, prec: self.prec - 1, } : Series).normalize()
}

///|
/// Antiderivative with zero constant term; fails on a t^-1 term.
fn Series::integ(self : Series) -> Series? {
  let cs : Array[Expr] = []
  for i, c in self.cs {
    let k = self.val + i
    if k == -1 {
      if !c.is_zero() {
        return None
      }
      cs.push(@expr.zero)
    } else {
      cs.push(simp(@expr.mul([c, Expr::rat(1, k + 1)])))
    }
  }
  Some(({ val: self.val + 1, cs, prec: self.prec + 1, } : Series).normalize())
}

///|
/// Splits off the constant term: returns (s0, s - s0); requires val >= 0.
fn Series::split_const(self : Series) -> (Expr, Series)? {
  if self.val < 0 {
    return None
  }
  let c0 = self.coef(0)
  let rest = self.add(Series::constant(@expr.neg(c0), self.prec))
  Some((c0, rest))
}

///|
/// sum_k f_k * g^k for g with positive valuation.
fn compose(f : (Int32) -> Expr, g : Series, prec : Int32) -> Series {
  let mut acc = Series::constant(f(0), prec)
  if g.is_zero() {
    return acc
  }
  let mut gk = Series::constant(@expr.one, prec)
  let mut k = 1
  while k * g.val < prec {
    gk = gk.mul(g)
    let fk = f(k)
    if !fk.is_zero() {
      acc = acc.add(gk.scale(fk))
    }
    k += 1
    if k > 200 {
      break
    }
  }
  acc
}

///|
fn factorial_expr(k : Int32) -> Expr {
  Expr::integer(@num.Integer::factorial(k))
}

///|
fn series_exp(s : Series) -> Series? {
  guard s.split_const() is Some((c0, h)) else { return None }
  let e = compose(k => @expr.div(@expr.one, factorial_expr(k)), h, s.prec)
  Some(e.scale(@expr.exp(c0)))
}

///|
fn series_sin_cos(s : Series) -> (Series, Series)? {
  guard s.split_const() is Some((c0, h)) else { return None }
  let sin_h = compose(
    k => {
      if k % 2 == 1 {
        @expr.div(
          if k % 4 == 1 {
            @expr.one
          } else {
            @expr.minus_one
          },
          factorial_expr(k),
        )
      } else {
        @expr.zero
      }
    },
    h,
    s.prec,
  )
  let cos_h = compose(
    k => {
      if k % 2 == 0 {
        @expr.div(
          if k % 4 == 0 {
            @expr.one
          } else {
            @expr.minus_one
          },
          factorial_expr(k),
        )
      } else {
        @expr.zero
      }
    },
    h,
    s.prec,
  )
  let sc = @expr.sin(c0)
  let cc = @expr.cos(c0)
  let sin_s = sin_h.scale(cc).add(cos_h.scale(sc))
  let cos_s = cos_h.scale(cc).add(sin_h.scale(@expr.neg(sc)))
  Some((sin_s, cos_s))
}

///|
/// s = c t^v (1 + w); returns (c, v, w).
fn Series::factor_lead(self : Series) -> (Expr, Int32, Series)? {
  let s = self.normalize()
  if s.is_zero() {
    return None
  }
  let c = s.cs[0]
  let rel = s.prec - s.val
  let cinv = simp(@expr.pow(c, @expr.minus_one))
  let w_cs = Array::makei(rel, i => {
    if i == 0 {
      @expr.zero
    } else if i < s.cs.length() {
      simp(@expr.mul([s.cs[i], cinv]))
    } else {
      @expr.zero
    }
  })
  Some((c, s.val, ({ val: 0, cs: w_cs, prec: rel, } : Series).normalize()))
}

///|
/// (1 + w)^r for a symbolic or rational exponent r.
fn binomial_series(w : Series, r : Expr) -> Series {
  compose(
    k => {
      // binomial(r, k) = r (r-1) ... (r-k+1) / k!
      let fs : Array[Expr] = []
      for j in 0..<k {
        fs.push(@expr.sub(r, ex_int(j)))
      }
      @expr.div(@expr.mul(fs), factorial_expr(k))
    },
    w,
    w.prec,
  )
}

///|
fn series_pow(s : Series, r : Expr) -> Series? {
  guard s.factor_lead() is Some((c, v, w)) else { return None }
  let shift = if v == 0 {
    0
  } else {
    match @expr.mul([ex_int(v), r]) {
      Num(q) if q.is_integer() =>
        match q.to_int() {
          Some(i) => i
          None => return None
        }
      _ => return None
    }
  }
  let b = binomial_series(w, r).scale(@expr.pow(c, r))
  Some({ val: b.val + shift, cs: b.cs, prec: b.prec + shift, })
}

///|
fn series_log(s : Series) -> Series? {
  guard s.factor_lead() is Some((c, v, w)) else { return None }
  if v != 0 {
    return None
  }
  let l = compose(
    k => {
      if k == 0 {
        @expr.zero
      } else {
        Expr::rat(if k % 2 == 1 { 1 } else { -1 }, k)
      }
    },
    w,
    w.prec,
  )
  Some(l.add(Series::constant(@expr.log(c), l.prec)))
}

///|
/// f(s) = f(s0) + integral of f'(s) s' for analytic inverse functions.
fn series_by_derivative(s : Series, f0 : Expr, dfds : Series) -> Series? {
  let integrand = dfds.mul(s.deriv())
  guard integrand.integ() is Some(i) else { return None }
  Some(i.add(Series::constant(f0, i.prec)))
}

///|
/// Series expansion of e in t := x - a around t = 0.
fn series_of(e : Expr, x : String, a : Expr, prec : Int32) -> Series? {
  if !@expr.has_symbol(e, x) {
    return Some(Series::constant(e, prec))
  }
  match e {
    Sym(_) =>
      // x = a + t
      Some(({ val: 0, cs: [a, @expr.one], prec, } : Series).normalize())
    Add(ts) => {
      let mut acc = Series::constant(@expr.zero, prec)
      // Terms may cancel, so give each a little more precision.
      for t in ts {
        match series_of(t, x, a, prec) {
          Some(s) => acc = acc.add(s)
          None => return None
        }
      }
      Some(acc)
    }
    Mul(fs) => {
      // Valuations of the factors shift the required precision.
      let parts : Array[Series] = []
      let mut total_val = 0
      for f in fs {
        match series_of(f, x, a, prec) {
          Some(s) => {
            let s = s.normalize()
            total_val += if s.is_zero() { 0 } else { s.val }
            parts.push(s)
          }
          None => return None
        }
      }
      // Recompute with extra precision when some factors have poles.
      let mut acc = Series::constant(@expr.one, prec + parts.length() * 4)
      for i, s in parts {
        let extra = prec - total_val + (if s.is_zero() { 0 } else { s.val })
        let s = if s.prec < extra {
          match series_of(fs[i], x, a, extra) {
            Some(s2) => s2
            None => return None
          }
        } else {
          s
        }
        acc = acc.mul(s)
      }
      Some(acc)
    }
    Pow(Const("E"), g) =>
      match series_of(g, x, a, prec) {
        Some(s) => series_exp(s)
        None => None
      }
    Pow(b, n) if !@expr.has_symbol(n, x) => {
      let sb = match series_of(b, x, a, prec) {
        Some(s) => s
        None => return None
      }
      match n {
        Num(q) if q.is_integer() => {
          // Extra precision for negative valuations and powers.
          let k = q.to_int().unwrap_or(0)
          let sb2 = if sb.normalize().val != 0 && k != 0 {
            let lead = sb.normalize().val
            let need = prec - lead * (k - 1) + 2
            match series_of(b, x, a, Int32::max(need, prec)) {
              Some(s) => s
              None => return None
            }
          } else {
            sb
          }
          sb2.pow_int(k)
        }
        _ => series_pow(sb, n)
      }
    }
    Pow(b, n) => {
      // b^n = exp(n log b)
      let g = @expr.mul([n, @expr.log(b)])
      series_of(@expr.exp(g), x, a, prec)
    }
    Fn(name, [u]) => {
      let su = match series_of(u, x, a, prec) {
        Some(s) => s
        None => return None
      }
      match name {
        "exp" => series_exp(su)
        "sin" =>
          match series_sin_cos(su) {
            Some((s, _)) => Some(s)
            None => None
          }
        "cos" =>
          match series_sin_cos(su) {
            Some((_, c)) => Some(c)
            None => None
          }
        "tan" =>
          match series_sin_cos(su) {
            Some((s, c)) =>
              match c.inv() {
                Some(ci) => Some(s.mul(ci))
                None => None
              }
            None => None
          }
        "sinh" | "cosh" | "tanh" => {
          guard series_exp(su) is Some(ep) else { return None }
          guard series_exp(su.neg()) is Some(em) else { return None }
          let sh = ep.add(em.neg()).scale(@expr.half)
          let ch = ep.add(em).scale(@expr.half)
          match name {
            "sinh" => Some(sh)
            "cosh" => Some(ch)
            _ =>
              match ch.inv() {
                Some(ci) => Some(sh.mul(ci))
                None => None
              }
          }
        }
        "log" => series_log(su)
        "atan" | "asin" | "acos" | "asinh" | "atanh" => {
          guard su.val >= 0 else { return None }
          let u0 = su.coef(0)
          let sq = su.mul(su)
          let one = Series::constant(@expr.one, su.prec)
          let d = match name {
            "atan" => one.add(sq).inv()
            "asin" => series_pow(one.add(sq.neg()), Expr::rat(-1, 2))
            "acos" =>
              match series_pow(one.add(sq.neg()), Expr::rat(-1, 2)) {
                Some(v) => Some(v.neg())
                None => None
              }
            "asinh" => series_pow(one.add(sq), Expr::rat(-1, 2))
            _ => one.add(sq.neg()).inv()
          }
          guard d is Some(d) else { return None }
          series_by_derivative(su, @expr.func(name, [u0]), d)
        }
        _ => None
      }
    }
    _ => None
  }
}

///|
/// Taylor series by differentiation, for points where e is regular.
fn taylor_by_diff(e : Expr, x : String, a : Expr, prec : Int32) -> Series? {
  let cs : Array[Expr] = []
  let mut d = e
  for k in 0..<prec {
    let v = simp(@expr.subs(d, Sym(x), a))
    if v.is_nan() || v.is_infinite() || @expr.has(v, @expr.complex_infinity) {
      return None
    }
    cs.push(simp(@expr.div(v, factorial_expr(k))))
    d = diff(d, x)
  }
  Some(({ val: 0, cs, prec, } : Series).normalize())
}

///|
fn expand_series(e : Expr, x : String, a : Expr, prec : Int32) -> Series? {
  match series_of(e, x, a, prec) {
    Some(s) => Some(s)
    None => taylor_by_diff(e, x, a, prec)
  }
}

///|
/// Public entry: series of e in x around a up to O((x-a)^n). For a = oo the
/// expansion is in 1/x.
pub fn series(e : Expr, x : String, a : Expr, n : Int32) -> Expr {
  let t = "_t"
  let (body, point, back) = if a is Const("oo") {
    (
      @expr.subs(e, Sym(x), @expr.div(@expr.one, Sym(t))),
      @expr.zero,
      @expr.div(@expr.one, Sym(x)),
    )
  } else if a is Const("-oo") {
    (
      @expr.subs(e, Sym(x), @expr.div(@expr.minus_one, Sym(t))),
      @expr.zero,
      @expr.div(@expr.minus_one, Sym(x)),
    )
  } else {
    (
      @expr.subs(e, Sym(x), @expr.add([a, Sym(t)])),
      @expr.zero,
      @expr.sub(Sym(x), a),
    )
  }
  let expanded = match expand_series(body, t, point, n) {
    None => expand_series(rewrite_trig(body), t, point, n)
    r => r
  }
  match expanded {
    None => Fn("series", [e, Sym(x), a, ex_int(n)])
    Some(s) => {
      let terms : Array[Expr] = []
      let mut linear : Expr? = None
      for i, c in s.cs {
        let k = s.val + i
        if k >= s.prec || k >= n {
          break
        }
        // Keep (x - a) whole in the linear term: the canonical product would
        // distribute a numeric coefficient and merge it with the constant.
        match (k, back, c) {
          (1, Add(_), Num(r)) if r == @num.Rational::from_int(1) =>
            linear = Some(back)
          (1, Add(_), Num(r)) if !r.is_zero() => linear = Some(Mul([c, back]))
          _ => terms.push(@expr.mul([c, @expr.pow(back, ex_int(k))]))
        }
      }
      terms.push(Fn("O", [@expr.pow(back, ex_int(Int32::min(s.prec, n)))]))
      let sum = @expr.add(terms)
      match (linear, sum) {
        (None, _) => sum
        (Some(l), Add(ts)) => Add([..ts, l])
        (Some(l), t) => Add([t, l])
      }
    }
  }
}

///|
/// Leading term c * t^v of e around x = a (t = x - a), searching with
/// increasing precision.
fn leading_term(e : Expr, x : String, a : Expr) -> (Expr, Int32)? {
  for prec in [3, 6, 10, 16] {
    match expand_series(e, x, a, prec) {
      Some(s) => {
        let s = s.normalize()
        if !s.is_zero() {
          return Some((s.cs[0], s.val))
        }
      }
      None => return None
    }
  }
  None
}

///|
/// Coefficient of (x - a)^k in the Laurent expansion of e around x = a.
pub fn laurent_coeff(e : Expr, x : String, a : Expr, k : Int32) -> Expr? {
  let t = "_t"
  let body = @expr.subs(e, Sym(x), @expr.add([a, Sym(t)]))
  // Expansions requested at precision <= 0 can lose negative powers, so ask
  // for more and accept a coefficient once two precisions agree.
  let base = Int32::max(k + 1, 1)
  let mut prev : Expr? = None
  for extra in [2, 5, 9, 14] {
    match expand_series(body, t, @expr.zero, base + extra) {
      Some(s) =>
        if s.prec > k {
          let c = @poly.cancel(s.coef(k))
          match prev {
            Some(p) if @poly.cancel(@expr.sub(p, c)).is_zero() => return Some(c)
            _ => prev = Some(c)
          }
        }
      None => return None
    }
  }
  prev
}

///|
/// Exponent of the leading term of e around x = a: negative for a pole,
/// positive for a zero. None if no expansion was found.
pub fn laurent_order(e : Expr, x : String, a : Expr) -> Int32? {
  let t = "_t"
  let body = @expr.subs(e, Sym(x), @expr.add([a, Sym(t)]))
  match leading_term(body, t, @expr.zero) {
    Some((_, v)) => Some(v)
    None => None
  }
}
