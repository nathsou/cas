// Number theory: primality, factorization, modular arithmetic.

///|
/// (a * b) mod p for 0 <= a, b < p < 2^26, exact through double arithmetic.
/// Doubles keep this fast on every backend (on JS, Int64 is a BigInt).
pub fn mulmod(a : Int32, b : Int32, p : Int32) -> Int32 {
  let prod = a.to_double() * b.to_double()
  let q = (prod / p.to_double()).floor()
  let mut r = (prod - q * p.to_double()).to_int()
  if r < 0 {
    r += p
  } else if r >= p {
    r -= p
  }
  r
}

///|
pub fn addmod(a : Int32, b : Int32, p : Int32) -> Int32 {
  let s = a + b
  if s >= p {
    s - p
  } else {
    s
  }
}

///|
pub fn submod(a : Int32, b : Int32, p : Int32) -> Int32 {
  let s = a - b
  if s < 0 {
    s + p
  } else {
    s
  }
}

///|
pub fn powmod(a : Int32, e : Int32, p : Int32) -> Int32 {
  let mut result = 1 % p
  let mut base = a % p
  let mut k = e
  while k > 0 {
    if (k & 1) == 1 {
      result = mulmod(result, base, p)
    }
    base = mulmod(base, base, p)
    k = k >> 1
  }
  result
}

///|
/// Modular inverse of a modulo prime p.
pub fn invmod(a : Int32, p : Int32) -> Int32 {
  let mut r0 = p
  let mut r1 = a % p
  let mut t0 = 0
  let mut t1 = 1
  while r1 != 0 {
    let q = r0 / r1
    let r = r0 - q * r1
    r0 = r1
    r1 = r
    let t = t0 - q * t1
    t0 = t1
    t1 = t
  }
  if r0 != 1 {
    abort("invmod: not invertible")
  }
  if t0 < 0 {
    t0 + p
  } else {
    t0
  }
}

///|
/// Reduces an integer into [0, p).
pub fn Integer::mod_small(self : Integer, p : Int32) -> Int32 {
  match self.fmod(Integer::from_int(p)) {
    Small(r) => r
    Big(_) => abort("mod_small: unexpected big remainder")
  }
}

///|
pub fn Integer::powmod(self : Integer, e : Integer, m : Integer) -> Integer {
  Integer::from_big(self.to_big().pow(e.to_big(), modulus=m.to_big()))
}

///|
let small_primes : Array[Int32] = {
  let ps : Array[Int32] = []
  let sieve = FixedArray::make(1000, true)
  for i in 2..<1000 {
    if sieve[i] {
      ps.push(i)
      let mut j = i * i
      while j < 1000 {
        sieve[j] = false
        j += i
      }
    }
  }
  ps
}

///|
fn miller_rabin(n : Integer, a : Integer) -> Bool {
  // n odd > 2
  let one = Integer::one()
  let nm1 = n - one
  let mut d = nm1
  let mut s = 0
  while d.is_even() {
    d = d.exact_div(Integer::from_int(2))
    s += 1
  }
  let mut x = a.powmod(d, n)
  if x == one || x == nm1 {
    return true
  }
  for _ in 1..<s {
    x = (x * x).fmod(n)
    if x == nm1 {
      return true
    }
  }
  false
}

///|
/// Deterministic for n < 3.3e24; a strong probable-prime test beyond.
pub fn Integer::is_prime(n : Integer) -> Bool {
  if n < Integer::from_int(2) {
    return false
  }
  for p in small_primes {
    let pi = Integer::from_int(p)
    if n == pi {
      return true
    }
    if Integer::divides(pi, n) {
      return false
    }
  }
  if n < Integer::from_int(1000000) {
    return true
  }
  for a in [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41] {
    if !miller_rabin(n, Integer::from_int(a)) {
      return false
    }
  }
  true
}

///|
pub fn Integer::next_prime(n : Integer) -> Integer {
  let mut k = if n < Integer::from_int(2) {
    Integer::from_int(2)
  } else {
    n + Integer::one()
  }
  while !k.is_prime() {
    k = k + Integer::one()
  }
  k
}

///|
fn pollard_rho(n : Integer, c : Int32, max_iter : Int32) -> Integer? {
  let cc = Integer::from_int(c)
  let f = fn(x : Integer) { (x * x + cc).fmod(n) }
  let mut x = Integer::from_int(2)
  let mut y = Integer::from_int(2)
  let mut d = Integer::one()
  let mut iter = 0
  while d.is_one() && iter < max_iter {
    x = f(x)
    y = f(f(y))
    d = Integer::gcd((x - y).abs(), n)
    iter += 1
  }
  if d.is_one() || d == n {
    None
  } else {
    Some(d)
  }
}

///|
fn push_factor(acc : Map[Integer, Int32], p : Integer, k : Int32) -> Unit {
  acc[p] = acc.get(p).unwrap_or(0) + k
}

///|
fn factor_rec(n : Integer, acc : Map[Integer, Int32], budget : Int32) -> Bool {
  if n.is_one() {
    return true
  }
  if n.is_prime() {
    push_factor(acc, n, 1)
    return true
  }
  // Perfect powers first: rho is slow on them.
  for k in [2, 3, 5, 7] {
    match Integer::exact_root(n, k) {
      Some(r) => {
        let sub : Map[Integer, Int32] = Map([])
        let ok = factor_rec(r, sub, budget)
        for p, e in sub {
          push_factor(acc, p, e * k)
        }
        return ok
      }
      None => ()
    }
  }
  for c in 1..<20 {
    match pollard_rho(n, c, budget) {
      Some(d) =>
        return factor_rec(d, acc, budget) &&
          factor_rec(n.exact_div(d), acc, budget)
      None => ()
    }
  }
  // Give up: record the remaining cofactor as if it were prime.
  push_factor(acc, n, 1)
  false
}

///|
/// Factors |n| into primes. Returns the factorization sorted by prime and
/// whether it is complete (a large composite cofactor may be left over).
pub fn Integer::factor(n : Integer) -> (Array[(Integer, Int32)], Bool) {
  let acc : Map[Integer, Int32] = Map([])
  let mut m = n.abs()
  if m.is_zero() {
    return ([], true)
  }
  for p in small_primes {
    let pi = Integer::from_int(p)
    if pi * pi > m {
      break
    }
    while Integer::divides(pi, m) {
      m = m.exact_div(pi)
      push_factor(acc, pi, 1)
    }
  }
  let complete = factor_rec(m, acc, 20000)
  let out = acc.iter().collect()
  out.sort_by((a, b) => a.0.compare(b.0))
  (out, complete)
}

///|
/// Trial-division-only factorization used for radical simplification, where
/// speed matters more than completeness. Returns (factors, unfactored rest).
pub fn Integer::factor_trial(
  n : Integer,
  limit : Int32,
) -> (Array[(Integer, Int32)], Integer) {
  let out : Array[(Integer, Int32)] = []
  let mut m = n.abs()
  if m.is_zero() {
    return (out, m)
  }
  let mut p = 2
  while p <= limit {
    let pi = Integer::from_int(p)
    if pi * pi > m {
      break
    }
    let mut k = 0
    while Integer::divides(pi, m) {
      m = m.exact_div(pi)
      k += 1
    }
    if k > 0 {
      out.push((pi, k))
    }
    p = if p == 2 { 3 } else { p + 2 }
  }
  if m > Integer::one() &&
    m < Integer::from_int(limit) * Integer::from_int(limit) {
    out.push((m, 1))
    m = Integer::one()
  }
  (out, m)
}

///|
pub fn Integer::factorial(n : Int32) -> Integer {
  // Binary splitting keeps the multiplicands balanced.
  fn prod(lo : Int32, hi : Int32) -> Integer {
    if lo > hi {
      Integer::one()
    } else if hi - lo < 8 {
      let mut r = Integer::one()
      for i in lo..<=hi {
        r = r * Integer::from_int(i)
      }
      r
    } else {
      let mid = (lo + hi) / 2
      prod(lo, mid) * prod(mid + 1, hi)
    }
  }

  prod(2, n)
}

///|
pub fn Integer::binomial(n : Integer, k : Integer) -> Integer {
  if k.is_neg() || k > n {
    return Integer::zero()
  }
  let kk = if n - k < k { n - k } else { k }
  match kk.to_int() {
    None => abort("binomial: k too large")
    Some(ki) => {
      let mut r = Integer::one()
      for i in 0..<ki {
        r = (r * (n - Integer::from_int(i))).exact_div(Integer::from_int(i + 1))
      }
      r
    }
  }
}

///|
let modular_prime_list : Array[Int32] = {
  let ps : Array[Int32] = []
  let mut k = 67108863 // 2^26 - 1
  while ps.length() < 64 {
    if Integer::from_int(k).is_prime() {
      ps.push(k)
    }
    k -= 2
  }
  ps
}

///|
/// Primes for modular algorithms: below 2^26 so that `mulmod` stays exact.
pub fn modular_primes() -> Array[Int32] {
  modular_prime_list
}

///|
pub fn small_prime_list() -> Array[Int32] {
  small_primes
}
