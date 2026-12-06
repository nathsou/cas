// Partial fraction decomposition over Q.

///|
/// Partial fraction decomposition of a rational function in x with rational
/// coefficients. Returns e unchanged when it is not of that form.
pub fn apart(e : Expr, x : Expr) -> Expr {
  match e {
    List(xs) => return List(xs.map(t => apart(t, x)))
    _ => ()
  }
  if has_float(e) {
    return e
  }
  let gens = find_gens(e)
  if gens.length() != 1 || gens[0] != x {
    return e
  }
  guard to_ratfunc(e, gens) is Some((n, d)) else { return e }
  let (n, d) = ratfunc_reduce(n, d)
  if d.is_const() {
    return from_poly(n, gens)
  }
  let (q, r) = n.divrem(d.monic())
  // n / d with d = lc * monic(d): adjust the quotient.
  let lcd = d.lnum()
  let q = q.scale(lcd.inv())
  let r = r
  let (c, fs) = factor_poly(d)
  let terms : Array[Expr] = [from_poly(q, gens)]
  let powers = fs.map(fk => fk.0.pow(fk.1))
  // r / d = (1/c) * sum_i A_i / P_i, with A_i = r * Q_i^-1 mod P_i
  for i, fk in fs {
    let (f, k) = fk
    let pi = powers[i]
    let mut qi = pone
    for j, pj in powers {
      if j != i {
        qi = qi.mul(pj)
      }
    }
    let (_, s, _) = xgcd(qi, pi)
    let mut a = r.mul(s).divrem(pi).1
    let fe = from_poly(f, gens)
    for m in 0..<k {
      let (quot, am) = a.divrem(f)
      a = quot
      if am.is_zero() {
        continue
      }
      terms.push(
        @expr.mul([
          Num(c.inv()),
          from_poly(am, gens),
          @expr.pow(fe, Expr::int(m - k)),
        ]),
      )
    }
  }
  @expr.add(terms)
}
