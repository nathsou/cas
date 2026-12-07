// Arithmetic functions, prime counting and modular arithmetic on Integers.

///|
fn int(i : Int32) -> Integer {
  Integer::from_int(i)
}

///|
/// Sieve of Eratosthenes: `flags[i]` tells whether i is prime, for i <= n.
pub fn sieve(n : Int32) -> FixedArray[Bool] {
  let flags = FixedArray::make(n + 1, true)
  flags[0] = false
  if n >= 1 {
    flags[1] = false
  }
  let mut p = 2
  while p * p <= n {
    if flags[p] {
      let mut m = p * p
      while m <= n {
        flags[m] = false
        m += p
      }
    }
    p += 1
  }
  flags
}

///|
/// Largest n for which primes are listed by sieving.
pub let sieve_limit : Int32 = 50_000_000

///|
/// Primes in [lo, hi] by a segmented sieve (hi - lo must be moderate).
pub fn primes_between(lo : Double, hi : Double) -> Array[Double] {
  let out : Array[Double] = []
  let lo = if lo < 2.0 { 2.0 } else { lo.ceil() }
  let hi = hi.floor()
  if hi < lo {
    return out
  }
  let root = hi.sqrt().floor().to_int() + 1
  let base = sieve(root)
  let len = (hi - lo).to_int() + 1
  let seg = FixedArray::make(len, true)
  for p = 2; p <= root; p = p + 1 {
    if !base[p] {
      continue
    }
    let pd = p.to_double()
    if pd * pd > hi {
      break
    }
    let mut start = (lo / pd).ceil() * pd
    if start < pd * pd {
      start = pd * pd
    }
    let mut m = start
    while m <= hi {
      seg[(m - lo).to_int()] = false
      m += pd
    }
  }
  for i in 0..<len {
    if seg[i] {
      out.push(lo + i.to_double())
    }
  }
  out
}

///|
/// floor(n / d) for non-negative doubles holding integers below 2^53.
fn fdiv_exact(n : Double, d : Double) -> Double {
  let mut q = (n / d).floor()
  while q * d > n {
    q -= 1.0
  }
  while (q + 1.0) * d <= n {
    q += 1.0
  }
  q
}

///|
/// Number of primes <= n (Lucy Hedgehog's method, about n^(3/4) steps).
pub fn prime_pi(n : Double) -> Double {
  if n < 2.0 {
    return 0.0
  }
  let n = n.floor()
  if n <= 1.0e6 {
    let f = sieve(n.to_int())
    let mut c = 0
    for b in f {
      if b {
        c += 1
      }
    }
    return c.to_double()
  }
  let r = n.sqrt().floor()
  let ri = r.to_int()
  // Values n / i for i = 1..r, then the integers r'..1 below them.
  let vals : Array[Double] = []
  for i = 1; i <= ri; i = i + 1 {
    vals.push(fdiv_exact(n, i.to_double()))
  }
  let last = vals[vals.length() - 1]
  let mut v = last - 1.0
  while v >= 1.0 {
    vals.push(v)
    v -= 1.0
  }
  let s = vals.map(x => x - 1.0)
  // Index of value w: large values w > r sit at n / w - 1, small ones after.
  let nv = vals.length()
  let idx = fn(w : Double) -> Int32 {
    if w > last - 1.0 && w >= last {
      fdiv_exact(n, w).to_int() - 1
    } else {
      nv - w.to_int()
    }
  }
  for p = 2; p <= ri; p = p + 1 {
    let pd = p.to_double()
    let sp = s[idx(pd)]
    let sp1 = s[idx(pd - 1.0)]
    if sp <= sp1 {
      continue
    }
    let p2 = pd * pd
    for i in 0..<nv {
      let w = vals[i]
      if w < p2 {
        break
      }
      s[i] = s[i] - (s[idx(fdiv_exact(w, pd))] - sp1)
    }
  }
  s[0]
}

///|
/// The n-th prime (n >= 1).
pub fn nth_prime(n : Double) -> Double {
  if n < 1.0 {
    abort("nth_prime: n must be positive")
  }
  if n < 6.0 {
    return [2.0, 3.0, 5.0, 7.0, 11.0][n.to_int() - 1]
  }
  let ln = @math.ln(n)
  let upper = n * (ln + @math.ln(ln))
  if upper <= 2.0e6 {
    let f = sieve(upper.to_int() + 1)
    let mut c = 0.0
    for i, b in f {
      if b {
        c += 1.0
        if c == n {
          return i.to_double()
        }
      }
    }
  }
  // Count primes up to an estimate, then sieve the gap.
  let lower = n * (ln + @math.ln(ln) - 1.0)
  let mut x = lower.floor()
  let mut count = prime_pi(x)
  let step = 4.0 * ln * 1000.0
  while count < n {
    let ps = primes_between(x + 1.0, x + step)
    if count + ps.length().to_double() >= n {
      return ps[(n - count).to_int() - 1]
    }
    count += ps.length().to_double()
    x += step
  }
  // The estimate overshot: walk back.
  while true {
    let ps = primes_between(x - step + 1.0, x)
    let k = ps.length().to_double()
    if count - k < n {
      return ps[(n - (count - k)).to_int() - 1]
    }
    count -= k
    x -= step
  }
  0.0
}

///|
pub fn Integer::prev_prime(n : Integer) -> Integer? {
  if n <= int(2) {
    return None
  }
  let mut m = n - Integer::one()
  while m >= int(2) {
    if m.is_prime() {
      return Some(m)
    }
    m = m - Integer::one()
  }
  None
}

///|
/// Euler's totient.
pub fn Integer::totient(n : Integer) -> Integer {
  let (fs, _) = n.abs().factor()
  let mut r = n.abs()
  for pk in fs {
    r = r.exact_div(pk.0) * (pk.0 - Integer::one())
  }
  r
}

///|
/// Carmichael's function: the exponent of the group of units mod n.
pub fn Integer::carmichael(n : Integer) -> Integer {
  let (fs, _) = n.abs().factor()
  let mut r = Integer::one()
  for pk in fs {
    let (p, k) = pk
    let l = if p == int(2) && k >= 3 {
      int(2).pow(k - 2)
    } else {
      p.pow(k - 1) * (p - Integer::one())
    }
    r = r.lcm(l)
  }
  r
}

///|
/// Positive divisors in increasing order.
pub fn Integer::divisors(n : Integer) -> Array[Integer] {
  let (fs, _) = n.abs().factor()
  let mut ds = [Integer::one()]
  for pk in fs {
    let next : Array[Integer] = []
    for d in ds {
      let mut q = d
      for _ in 0..<=pk.1 {
        next.push(q)
        q = q * pk.0
      }
    }
    ds = next
  }
  ds.sort_by((a, b) => a.compare(b))
  ds
}

///|
/// Sum of the k-th powers of the divisors.
pub fn Integer::divisor_sigma(n : Integer, k : Int32) -> Integer {
  let (fs, _) = n.abs().factor()
  let mut r = Integer::one()
  for pk in fs {
    if k == 0 {
      r = r * int(pk.1 + 1)
    } else {
      let pkp = pk.0.pow(k)
      let mut s = Integer::one()
      let mut t = Integer::one()
      for _ in 0..<pk.1 {
        t = t * pkp
        s = s + t
      }
      r = r * s
    }
  }
  r
}

///|
/// Möbius function.
pub fn Integer::mobius(n : Integer) -> Int32 {
  let (fs, _) = n.abs().factor()
  for pk in fs {
    if pk.1 > 1 {
      return 0
    }
  }
  if fs.length() % 2 == 0 {
    1
  } else {
    -1
  }
}

///|
/// Jacobi symbol (a/n) for odd positive n; the Legendre symbol when n is prime.
pub fn Integer::jacobi(a : Integer, n : Integer) -> Int32? {
  if n <= Integer::zero() || n.is_even() {
    return None
  }
  let mut a = a.fmod(n)
  let mut n = n
  let mut r = 1
  let three = int(3)
  let four = int(4)
  let five = int(5)
  let eight = int(8)
  while !a.is_zero() {
    while a.is_even() {
      a = a.exact_div(int(2))
      let m = n.fmod(eight)
      if m == three || m == five {
        r = -r
      }
    }
    let t = a
    a = n
    n = t
    if a.fmod(four) == three && n.fmod(four) == three {
      r = -r
    }
    a = a.fmod(n)
  }
  if n.is_one() {
    Some(r)
  } else {
    Some(0)
  }
}

///|
/// Inverse of a modulo m, if it exists.
pub fn Integer::modinv(a : Integer, m : Integer) -> Integer? {
  let m = m.abs()
  let (g, s, _) = Integer::xgcd(a.fmod(m), m)
  if g.is_one() {
    Some(s.fmod(m))
  } else {
    None
  }
}

///|
/// Chinese remainder theorem: x = r_i (mod m_i). Returns (x, lcm of moduli),
/// or None when the congruences are inconsistent.
pub fn crt(rs : Array[Integer], ms : Array[Integer]) -> (Integer, Integer)? {
  let mut x = Integer::zero()
  let mut m = Integer::one()
  for i in 0..<rs.length() {
    let mi = ms[i].abs()
    let ri = rs[i].fmod(mi)
    // Solve x + m t = ri (mod mi).
    let g = m.gcd(mi)
    let diff = ri - x
    if !g.divides(diff) {
      return None
    }
    let mg = mi.exact_div(g)
    let inv = match m.exact_div(g).modinv(mg) {
      Some(v) => v
      None => Integer::zero()
    }
    let t = (diff.exact_div(g) * inv).fmod(mg)
    x = x + m * t
    m = m * mg
    x = x.fmod(m)
  }
  Some((x, m))
}

///|
/// Multiplicative order of a modulo n (gcd(a, n) must be 1).
pub fn Integer::mult_order(a : Integer, n : Integer) -> Integer? {
  let n = n.abs()
  if n.is_one() {
    return Some(Integer::one())
  }
  if !a.gcd(n).is_one() {
    return None
  }
  let lam = n.carmichael()
  let (fs, _) = lam.factor()
  let mut ord = lam
  for pk in fs {
    for _ in 0..<pk.1 {
      let cand = ord.exact_div(pk.0)
      if a.fmod(n).powmod(cand, n).is_one() {
        ord = cand
      } else {
        break
      }
    }
  }
  Some(ord)
}

///|
/// Smallest primitive root modulo n, if n has one (n = 1, 2, 4, p^k, 2p^k).
pub fn Integer::primitive_root(n : Integer) -> Integer? {
  let n = n.abs()
  if n <= int(4) {
    return match n.to_int() {
      Some(1) => Some(Integer::zero())
      Some(2) => Some(Integer::one())
      Some(3) => Some(int(2))
      Some(4) => Some(int(3))
      _ => None
    }
  }
  let phi = n.totient()
  if phi != n.carmichael() {
    return None
  }
  let (fs, _) = phi.factor()
  let mut g = int(2)
  while g < n {
    if g.gcd(n).is_one() {
      let mut ok = true
      for pk in fs {
        if g.powmod(phi.exact_div(pk.0), n).is_one() {
          ok = false
          break
        }
      }
      if ok {
        return Some(g)
      }
    }
    g = g + Integer::one()
  }
  None
}

///|
/// Smallest x >= 0 with a^x = b (mod n), by baby-step giant-step.
/// Raises when n is too large for the search.
pub fn Integer::discrete_log(
  a : Integer,
  b : Integer,
  n : Integer,
) -> Integer? raise {
  let n = n.abs()
  if n > int(10).pow(14) {
    fail("discrete_log: the modulus is too large (limit 10^14)")
  }
  let a = a.fmod(n)
  let b = b.fmod(n)
  if n.is_one() {
    return Some(Integer::zero())
  }
  // Small exponents first, which also handles gcd(a, n) > 1 for x < 40.
  let mut p = Integer::one().fmod(n)
  for x in 0..<40 {
    if p == b {
      return Some(int(x))
    }
    p = (p * a).fmod(n)
  }
  if !a.gcd(n).is_one() {
    return None
  }
  let order = match a.mult_order(n) {
    Some(o) => o
    None => n
  }
  let m = order.isqrt() + Integer::one()
  let mi = match m.to_int() {
    Some(v) => v
    None => fail("discrete_log: the search is too large")
  }
  let table : Map[Integer, Int32] = Map([])
  let mut e = Integer::one()
  for j in 0..<mi {
    if !table.contains(e) {
      table[e] = j
    }
    e = (e * a).fmod(n)
  }
  // a^(-m)
  let factor = match a.powmod(m, n).modinv(n) {
    Some(v) => v
    None => return None
  }
  let mut gamma = b
  for i in 0..<mi {
    match table.get(gamma) {
      Some(j) => return Some(int(i) * m + int(j))
      None => ()
    }
    gamma = (gamma * factor).fmod(n)
  }
  None
}

///|
/// Square roots of a modulo an odd prime p (Tonelli–Shanks), or modulo 2.
pub fn Integer::sqrt_mod_prime(a : Integer, p : Integer) -> Array[Integer] {
  let a = a.fmod(p)
  if a.is_zero() {
    return [Integer::zero()]
  }
  if p == int(2) {
    return [a]
  }
  if Integer::jacobi(a, p) != Some(1) {
    return []
  }
  let one = Integer::one()
  // p - 1 = q 2^s
  let mut q = p - one
  let mut s = 0
  while q.is_even() {
    q = q.exact_div(int(2))
    s += 1
  }
  let mut z = int(2)
  while Integer::jacobi(z, p) != Some(-1) {
    z = z + one
  }
  let mut m = s
  let mut c = z.powmod(q, p)
  let mut t = a.powmod(q, p)
  let mut r = a.powmod((q + one).exact_div(int(2)), p)
  while !t.is_one() {
    let mut i = 0
    let mut tt = t
    while !tt.is_one() {
      tt = (tt * tt).fmod(p)
      i += 1
    }
    let mut b = c
    for _ in 0..<(m - i - 1) {
      b = (b * b).fmod(p)
    }
    m = i
    c = (b * b).fmod(p)
    t = (t * c).fmod(p)
    r = (r * b).fmod(p)
  }
  let r2 = p - r
  if r < r2 {
    [r, r2]
  } else {
    [r2, r]
  }
}

///|
/// Fibonacci and Lucas numbers by fast doubling: (F(n), F(n+1)).
fn fib_pair(n : Int32) -> (Integer, Integer) {
  if n == 0 {
    return (Integer::zero(), Integer::one())
  }
  let (a, b) = fib_pair(n / 2)
  let c = a * (b * int(2) - a)
  let d = a * a + b * b
  if n % 2 == 0 {
    (c, d)
  } else {
    (d, c + d)
  }
}

///|
pub fn fibonacci(n : Int32) -> Integer {
  if n < 0 {
    let f = fib_pair(-n).0
    if n % 2 == 0 {
      f.neg()
    } else {
      f
    }
  } else {
    fib_pair(n).0
  }
}

///|
pub fn lucas(n : Int32) -> Integer {
  let (a, b) = fib_pair(n.abs())
  let l = b * int(2) - a
  if n < 0 && n % 2 != 0 {
    l.neg()
  } else {
    l
  }
}

///|
/// Digits of |n| in the given base, most significant first.
pub fn Integer::digits(n : Integer, base : Int32) -> Array[Int32] {
  let out : Array[Int32] = []
  let mut m = n.abs()
  if m.is_zero() {
    return [0]
  }
  if base == 10 {
    // The decimal string comes from the host's (subquadratic) conversion.
    let s = m.to_string()
    return Array::makei(s.length(), i => s[i].to_int() - 48)
  }
  // Divide by base^k at a time, the largest power below 2^30, and split
  // each remainder into k digits: k times fewer big divisions.
  let mut k = 1
  let mut bk = base
  while bk.to_double() * base.to_double() < 1073741824.0 {
    bk = bk * base
    k += 1
  }
  let big_bk = int(bk)
  while !m.is_zero() {
    let (q, r) = m.divmod(big_bk)
    let mut chunk = r.to_int().unwrap()
    for j in 0..<k {
      if q.is_zero() && chunk == 0 && j > 0 {
        break
      }
      out.push(chunk % base)
      chunk = chunk / base
    }
    m = q
  }
  while out.length() > 1 && out[out.length() - 1] == 0 {
    ignore(out.pop())
  }
  out.rev()
}

///|
/// Product of the primes <= n.
pub fn primorial(n : Int32) -> Integer {
  let f = sieve(n)
  let mut r = Integer::one()
  for i, b in f {
    if b {
      r = r * int(i)
    }
  }
  r
}
