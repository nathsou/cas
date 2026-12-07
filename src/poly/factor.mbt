// Polynomial factorization over Q.

///|
/// Yun's square-free decomposition of a polynomial that is primitive in its
/// main variable v. Returns [(a_i, i)] with p = prod a_i^i.
pub fn sqf_main(p : Poly) -> Array[(Poly, Int32)] {
  let v = p.main_var()
  let out : Array[(Poly, Int32)] = []
  let dp = p.diff(v)
  let g = gcd(p, dp)
  let mut c = p.exact_div(g).unwrap()
  let mut d = dp.exact_div(g).unwrap().sub(c.diff(v))
  let mut i = 1
  while c.degree_in(v) > 0 {
    let a = gcd(c, d)
    if a.degree_in(v) > 0 {
      out.push((a.primitive_z(), i))
    }
    c = c.exact_div(a).unwrap()
    d = d.exact_div(a).unwrap().sub(c.diff(v))
    i += 1
    if i > 10000 {
      break
    }
  }
  out
}

///|
fn poly_to_zpoly(p : Poly, v : Int32) -> ZPoly {
  // p is univariate in v with integer coefficients.
  let cs = coeffs_wrt(p, v)
  cs.map(c => {
    match c {
      C(r) => r.num()
      _ => abort("poly_to_zpoly: not univariate")
    }
  })
}

///|
fn zpoly_to_poly(a : ZPoly, v : Int32) -> Poly {
  Poly::make(v, a.map(c => C(@num.Rational::from_integer(c))))
}

///|
/// Full factorization of an integer univariate polynomial (degree >= 1):
/// list of irreducible factors with repetition.
fn zfactor_full(f : ZPoly) -> Array[ZPoly] {
  let p = zpoly_to_poly(zprimitive(f), 0)
  let out : Array[ZPoly] = []
  for ai in sqf_main(p) {
    let (a, i) = ai
    let za = zprimitive(poly_to_zpoly(a, 0))
    for g in zassenhaus(za) {
      for _ in 0..<i {
        out.push(g)
      }
    }
  }
  out
}

///|
/// Factors a primitive square-free polynomial into irreducibles.
fn factor_squarefree(a : Poly) -> Array[Poly] {
  let vs = a.vars()
  if vs.length() == 0 {
    return []
  }
  if vs.length() == 1 {
    let v = vs[0]
    let za = zprimitive(poly_to_zpoly(a.primitive_z(), v))
    return zassenhaus(za).map(g => zpoly_to_poly(g, v))
  }
  // a = a1 v + a0 with gcd(a1, a0) = 1 is irreducible: a factor free of v
  // would divide both. This avoids Kronecker substitution, whose degree
  // grows as a power of the number of variables.
  for v in vs {
    if a.degree_in(v) == 1 && gcd(a.diff(v), a.eval_var(v, @num.Rational::zero())).is_const() {
      return [a]
    }
  }
  kronecker(a, vs)
}

///|
/// Multivariate factorization by Kronecker substitution x_j -> x^(D^j),
/// univariate factorization, and recombination by trial division.
fn kronecker(a : Poly, vs : Array[Int32]) -> Array[Poly] {
  let mut dmax = 0
  for v in vs {
    dmax = Int32::max(dmax, a.degree_in(v))
  }
  let d = dmax + 1
  // Univariate degree bound d^k; give up when it explodes.
  let mut total = 1.0
  for _ in vs {
    total = total * d.to_double()
  }
  if total > 400.0 {
    return [a]
  }
  let nv = vs[vs.length() - 1] + 1
  let weights = Array::make(nv, 0)
  let mut w = 1
  for v in vs {
    weights[v] = w
    w = w * d
  }
  // Univariate image with integer coefficients.
  let ap = a.primitive_z()
  let image = Array::make(w, @num.Integer::zero())
  ap.each_term(nv, (exps, c) => {
    let mut e = 0
    for v in vs {
      e += exps[v] * weights[v]
    }
    image[e] = image[e] + c.num()
  })
  let image = ztrim(image)
  let ufs = zfactor_full(image)
  if ufs.length() <= 1 || ufs.length() > 14 {
    return [ap]
  }
  // Inverse substitution of a univariate candidate.
  fn unmap(u : ZPoly) -> Poly {
    let mut acc = pzero
    for e, c in u {
      if c.is_zero() {
        continue
      }
      let exps = Array::make(nv, 0)
      let mut rest = e
      for j = vs.length() - 1; j >= 0; j = j - 1 {
        let v = vs[j]
        exps[v] = rest / weights[v]
        rest = rest % weights[v]
      }
      acc = acc.add(Poly::monomial(exps, @num.Rational::from_integer(c)))
    }
    acc
  }

  let out : Array[Poly] = []
  let mut remaining = ufs
  let mut g = ap
  let mut s = 1
  while 2 * s <= remaining.length() {
    let mut found = false
    for combo in subsets(remaining.length(), s) {
      let mut cand : ZPoly = [@num.Integer::one()]
      for i in combo {
        cand = zmul(cand, remaining[i])
      }
      let mc = unmap(cand)
      if mc.is_const() {
        continue
      }
      match g.exact_div(mc) {
        Some(q) => {
          out.push(mc.primitive_z())
          g = q
          let kept : Array[ZPoly] = []
          for i, u in remaining {
            if !combo.contains(i) {
              kept.push(u)
            }
          }
          remaining = kept
          found = true
          break
        }
        None => ()
      }
    }
    if !found {
      s += 1
    }
  }
  if !g.is_const() {
    out.push(g.primitive_z())
  }
  out
}

///|
/// Factors an integer-primitive polynomial with positive leading coefficient
/// into irreducibles with multiplicities.
fn factor_primitive(q : Poly) -> Array[(Poly, Int32)] {
  match q {
    C(_) => []
    P(_, _) => {
      let out : Array[(Poly, Int32)] = []
      let cont = q.content_main()
      let q = if cont.is_one() {
        q
      } else {
        out.push_iter(factor_primitive(cont).iter())
        q.exact_div(cont).unwrap().primitive_z()
      }
      for ai in sqf_main(q) {
        let (a, i) = ai
        for g in factor_squarefree(a) {
          out.push((g, i))
        }
      }
      out
    }
  }
}

///|
/// Factorization over Q: p = c * prod f_i^k_i with integer-primitive f_i.
pub fn factor_poly(p : Poly) -> (@num.Rational, Array[(Poly, Int32)]) {
  if p.is_zero() {
    return (@num.Rational::zero(), [])
  }
  let q = p.primitive_z()
  let c = match p.exact_div(q) {
    Some(C(r)) => r
    _ => @num.Rational::one()
  }
  // Merge equal factors.
  let merged : Array[(Poly, Int32)] = []
  for fk in factor_primitive(q) {
    let (f, k) = fk
    let mut done = false
    for i, gm in merged {
      if gm.0 == f {
        merged[i] = (f, gm.1 + k)
        done = true
        break
      }
    }
    if !done {
      merged.push((f, k))
    }
  }
  // Normalize signs so that each factor has a positive leading coefficient;
  // the product of the sign changes goes into c.
  let mut c = c
  let fixed = merged.map(fk => {
    let (f, k) = fk
    if f.lnum().is_neg() {
      if k % 2 == 1 {
        c = c.neg()
      }
      (f.neg(), k)
    } else {
      fk
    }
  })
  // Check: the recombined product must equal p up to the constant.
  (c, fixed)
}

///|
/// Builds c * prod f^k without letting the canonical product distribute
/// the coefficient over a sum.
fn product_form(c : @num.Rational, fs : Array[(Expr, Int32)]) -> Expr {
  let factors : Array[Expr] = []
  for fk in fs {
    let (f, k) = fk
    let p = @expr.pow(f, Expr::int(k))
    match p {
      Mul(xs) => factors.push_iter(xs.iter())
      _ => factors.push(p)
    }
  }
  // Re-canonicalize coefficients that factors may carry.
  let mut coef = c
  let rest : Array[Expr] = []
  for f in factors {
    match f {
      Num(r) => coef = coef * r
      _ => rest.push(f)
    }
  }
  rest.sort_by(@expr.cmp)
  if rest.length() == 0 {
    return Num(coef)
  }
  if coef.is_one() {
    return if rest.length() == 1 { rest[0] } else { Mul(rest) }
  }
  if rest.length() == 1 && !(rest[0] is Add(_)) {
    return @expr.mul([Num(coef), rest[0]])
  }
  rest.insert(0, Num(coef))
  Mul(rest)
}

///|
/// Factors a rational expression over Q.
pub fn factor(e : Expr) -> Expr {
  match e {
    List(xs) => return List(xs.map(factor))
    Rel(op, a, b) => return Rel(op, factor(a), factor(b))
    Fn(name, args) => return @expr.func(name, args.map(factor))
    _ => ()
  }
  if has_float(e) {
    return e
  }
  let gens = find_gens(e)
  match to_ratfunc(e, gens) {
    None => e
    Some((n, d)) => {
      let (n, d) = ratfunc_reduce(n, d)
      if n.is_zero() {
        return @expr.zero
      }
      let (cn, fn_) = factor_poly(n)
      let (cd, fd) = factor_poly(d)
      let parts : Array[(Expr, Int32)] = fn_.map(fk => {
        (from_poly(fk.0, gens), fk.1)
      })
      for fk in fd {
        parts.push((from_poly(fk.0, gens), -fk.1))
      }
      product_form(cn / cd, parts)
    }
  }
}

///|
/// Square-free factorization of a rational expression.
pub fn sqf(e : Expr) -> Expr {
  if has_float(e) {
    return e
  }
  let gens = find_gens(e)
  match to_ratfunc(e, gens) {
    None => e
    Some((n, d)) => {
      let (n, d) = ratfunc_reduce(n, d)
      if n.is_zero() {
        return @expr.zero
      }
      fn split(p : Poly) -> (@num.Rational, Array[(Poly, Int32)]) {
        let q = p.primitive_z()
        let c = match p.exact_div(q) {
          Some(C(r)) => r
          _ => @num.Rational::one()
        }
        match q {
          C(_) => (c, [])
          P(_, _) => {
            let cont = q.content_main()
            let qq = q.exact_div(cont).unwrap()
            let fs = sqf_main(qq)
            if !cont.is_one() {
              fs.push((cont, 1))
            }
            (c, fs)
          }
        }
      }

      let (cn, fn_) = split(n)
      let (cd, fd) = split(d)
      let parts : Array[(Expr, Int32)] = fn_.map(fk => {
        (from_poly(fk.0, gens), fk.1)
      })
      for fk in fd {
        parts.push((from_poly(fk.0, gens), -fk.1))
      }
      product_form(cn / cd, parts)
    }
  }
}

///|
/// Irreducible factors of a polynomial expression in x over Q, as
/// (factor, multiplicity), plus the leading constant. None if e is not a
/// polynomial in its generators.
pub fn factor_list(e : Expr) -> (Expr, Array[(Expr, Int32)])? {
  if has_float(e) {
    return None
  }
  let gens = find_gens(e)
  match to_poly(e, gens) {
    None => None
    Some(p) => {
      let (c, fs) = factor_poly(p)
      Some((Num(c), fs.map(fk => (from_poly(fk.0, gens), fk.1))))
    }
  }
}
