// Arbitrary-precision integers with a 32-bit fast path.
//
// Invariant: a value that fits in `Int` is always stored as `Small`, so
// structural equality and hashing agree with numeric equality.

///|
#derive(Eq, Hash)
pub(all) enum Integer {
  Small(Int32)
  Big(Big)
}

///|
let big_min_int : Big = big_of_int(-2147483648)

///|
let big_max_int : Big = big_of_int(2147483647)

///|
/// Normalizes a `BigInt` into the canonical `Integer` representation.
fn Integer::from_big(b : Big) -> Integer {
  if big_compare(b, big_min_int) >= 0 && big_compare(b, big_max_int) <= 0 {
    Small(big_to_int(b))
  } else {
    Big(b)
  }
}

///|
pub fn Integer::from_int(i : Int32) -> Integer {
  Small(i)
}

///|
pub fn Integer::from_int64(i : Int64) -> Integer {
  if i >= -2147483648L && i <= 2147483647L {
    Small(i.to_int())
  } else {
    // hi * 2^32 + lo, with Int32 parts.
    let hi = (i >> 32).to_int()
    let lo = (i & 0xFFFFFFFFL).to_int()
    let lo_big = if lo < 0 {
      big_add(big_of_int(lo), big_shl(big_of_int(1), 32))
    } else {
      big_of_int(lo)
    }
    Big(big_add(big_shl(big_of_int(hi), 32), lo_big))
  }
}

///|
fn Integer::to_big(self : Integer) -> Big {
  match self {
    Small(i) => big_of_int(i)
    Big(b) => b
  }
}

///|
pub fn Integer::zero() -> Integer {
  Small(0)
}

///|
pub fn Integer::one() -> Integer {
  Small(1)
}

///|
pub fn Integer::is_zero(self : Integer) -> Bool {
  self is Small(0)
}

///|
pub fn Integer::is_one(self : Integer) -> Bool {
  self is Small(1)
}

///|
pub fn Integer::is_small(self : Integer) -> Bool {
  self is Small(_)
}

///|
pub fn Integer::sign(self : Integer) -> Int32 {
  match self {
    Small(i) => if i > 0 { 1 } else if i < 0 { -1 } else { 0 }
    Big(b) => if big_compare(b, big_of_int(0)) > 0 { 1 } else { -1 }
  }
}

///|
pub fn Integer::is_neg(self : Integer) -> Bool {
  self.sign() < 0
}

///|
pub fn Integer::is_even(self : Integer) -> Bool {
  match self {
    Small(i) => (i & 1) == 0
    Big(b) => big_is_even(b)
  }
}

///|
pub fn Integer::to_int(self : Integer) -> Int32? {
  match self {
    Small(i) => Some(i)
    Big(_) => None
  }
}

///|
pub fn Integer::to_double(self : Integer) -> Double {
  match self {
    Small(i) => i.to_double()
    Big(b) => big_to_double(b)
  }
}

///|
pub fn Integer::add(self : Integer, other : Integer) -> Integer {
  match (self, other) {
    (Small(a), Small(b)) => {
      let s = a + b
      // Overflow iff both operands share a sign that the sum does not.
      if ((a ^ s) & (b ^ s)) < 0 {
        Big(big_add(big_of_int(a), big_of_int(b)))
      } else {
        Small(s)
      }
    }
    _ => Integer::from_big(big_add(self.to_big(), other.to_big()))
  }
}

///|
pub fn Integer::neg(self : Integer) -> Integer {
  match self {
    Small(-2147483648) => Big(big_neg(big_of_int(-2147483648)))
    Small(a) => Small(-a)
    Big(b) => Integer::from_big(big_neg(b))
  }
}

///|
pub fn Integer::sub(self : Integer, other : Integer) -> Integer {
  self.add(other.neg())
}

///|
pub fn Integer::mul(self : Integer, other : Integer) -> Integer {
  match (self, other) {
    (Small(a), Small(b)) => {
      // The double product is exact whenever it is below 2^53, which
      // covers every product that fits in 32 bits.
      let p = a.to_double() * b.to_double()
      if p >= -2147483648.0 && p <= 2147483647.0 {
        Small(a * b)
      } else {
        Integer::from_big(big_mul(big_of_int(a), big_of_int(b)))
      }
    }
    _ => Integer::from_big(big_mul(self.to_big(), other.to_big()))
  }
}

///|
pub fn Integer::abs(self : Integer) -> Integer {
  if self.is_neg() {
    self.neg()
  } else {
    self
  }
}

///|
pub fn Integer::compare(self : Integer, other : Integer) -> Int32 {
  match (self, other) {
    (Small(a), Small(b)) => a.compare(b)
    _ => big_compare(self.to_big(), other.to_big())
  }
}

///|
pub impl Compare for Integer with fn compare(a, b) {
  Integer::compare(a, b)
}

///|
pub impl Add for Integer with fn add(a, b) {
  Integer::add(a, b)
}

///|
pub impl Sub for Integer with fn sub(a, b) {
  Integer::sub(a, b)
}

///|
pub impl Mul for Integer with fn mul(a, b) {
  Integer::mul(a, b)
}

///|
pub impl Neg for Integer with fn neg(a) {
  Integer::neg(a)
}

///|
/// Truncating division and remainder (sign of remainder follows dividend).
pub fn Integer::tdivrem(self : Integer, d : Integer) -> (Integer, Integer) {
  match (self, d) {
    (_, Small(0)) => abort("Integer division by zero")
    (Small(a), Small(b)) if !(a == -2147483648 && b == -1) =>
      (Small(a / b), Small(a % b))
    _ => {
      let a = self.to_big()
      let b = d.to_big()
      let q = big_div(a, b)
      (Integer::from_big(q), Integer::from_big(big_sub(a, big_mul(q, b))))
    }
  }
}

///|
/// Floor division and modulo (remainder has the sign of the divisor).
pub fn Integer::divmod(self : Integer, d : Integer) -> (Integer, Integer) {
  let (q, r) = self.tdivrem(d)
  if !r.is_zero() && r.sign() != d.sign() {
    (q - Small(1), r + d)
  } else {
    (q, r)
  }
}

///|
pub fn Integer::fdiv(self : Integer, d : Integer) -> Integer {
  self.divmod(d).0
}

///|
pub fn Integer::fmod(self : Integer, d : Integer) -> Integer {
  self.divmod(d).1
}

///|
/// Exact division; the caller guarantees `d` divides `self`.
pub fn Integer::exact_div(self : Integer, d : Integer) -> Integer {
  self.tdivrem(d).0
}

///|
pub fn Integer::divides(d : Integer, n : Integer) -> Bool {
  if d.is_zero() {
    n.is_zero()
  } else {
    n.tdivrem(d).1.is_zero()
  }
}

///|
pub fn Integer::gcd(a : Integer, b : Integer) -> Integer {
  match (a, b) {
    (Small(x), Small(y)) if x != -2147483648 && y != -2147483648 => {
      let mut x = x.abs()
      let mut y = y.abs()
      while y != 0 {
        let t = x % y
        x = y
        y = t
      }
      Small(x)
    }
    _ => {
      let mut x = a.abs()
      let mut y = b.abs()
      while !y.is_zero() {
        // Drop back to the fast path as soon as both values fit.
        if x.is_small() && y.is_small() {
          return Integer::gcd(x, y)
        }
        let t = x.tdivrem(y).1
        x = y
        y = t
      }
      x
    }
  }
}

///|
pub fn Integer::lcm(a : Integer, b : Integer) -> Integer {
  if a.is_zero() || b.is_zero() {
    Small(0)
  } else {
    (a.exact_div(Integer::gcd(a, b)) * b).abs()
  }
}

///|
/// Extended gcd: returns (g, s, t) with s*a + t*b = g.
pub fn Integer::xgcd(a : Integer, b : Integer) -> (Integer, Integer, Integer) {
  let mut r0 = a
  let mut r1 = b
  let mut s0 = Integer::one()
  let mut s1 = Integer::zero()
  let mut t0 = Integer::zero()
  let mut t1 = Integer::one()
  while !r1.is_zero() {
    let (q, r) = r0.divmod(r1)
    r0 = r1
    r1 = r
    let s = s0 - q * s1
    s0 = s1
    s1 = s
    let t = t0 - q * t1
    t0 = t1
    t1 = t
  }
  if r0.is_neg() {
    (r0.neg(), s0.neg(), t0.neg())
  } else {
    (r0, s0, t0)
  }
}

///|
pub fn Integer::pow(self : Integer, e : Int32) -> Integer {
  if e < 0 {
    abort("Integer::pow: negative exponent")
  }
  let mut result = Integer::one()
  let mut base = self
  let mut k = e
  while k > 0 {
    if (k & 1) == 1 {
      result = result * base
    }
    k = k >> 1
    if k > 0 {
      base = base * base
    }
  }
  result
}

///|
pub fn Integer::bit_length(self : Integer) -> Int32 {
  match self {
    // Int32 operations only: on JavaScript, Int64 is emulated with BigInt.
    Small(i) => 32 - (if i < 0 { i.reinterpret_as_uint().lnot() + 1 } else { i.reinterpret_as_uint() }).clz()
    Big(b) => big_bit_length(b)
  }
}

///|
/// Integer square root: floor(sqrt(n)) for n >= 0.
pub fn Integer::isqrt(self : Integer) -> Integer {
  if self.is_neg() {
    abort("isqrt of negative number")
  }
  match self {
    Small(i) => {
      // Squares below 2^62 are exact in doubles only up to 2^53, but r is
      // below 2^16 here, so r*r is exact.
      let n = i.to_double()
      let mut r = n.sqrt().to_int()
      while r.to_double() * r.to_double() > n {
        r -= 1
      }
      while (r + 1).to_double() * (r + 1).to_double() <= n {
        r += 1
      }
      Small(r)
    }
    Big(_) => Integer::iroot(self, 2)
  }
}

///|
/// floor(n^(1/k)) for n >= 0, k >= 1, by Newton iteration.
pub fn Integer::iroot(n : Integer, k : Int32) -> Integer {
  if n.is_neg() {
    abort("iroot of negative number")
  }
  if n.is_zero() || n.is_one() || k == 1 {
    return n
  }
  let bits = n.bit_length()
  // Start from a power of two that is >= the root.
  let mut x = Integer::one().shl(bits / k + 1)
  let kk = Integer::from_int(k)
  let km1 = Integer::from_int(k - 1)
  for ;; {
    // y = ((k-1) x + n / x^(k-1)) / k
    let y = (km1 * x + n.fdiv(x.pow(k - 1))).fdiv(kk)
    if y >= x {
      break
    }
    x = y
  }
  while x.pow(k) > n {
    x = x - Integer::one()
  }
  while (x + Integer::one()).pow(k) <= n {
    x = x + Integer::one()
  }
  x
}

///|
pub fn Integer::shl(self : Integer, k : Int32) -> Integer {
  Integer::from_big(big_shl(self.to_big(), k))
}

///|
/// Returns Some(r) when n = r^k exactly (n >= 0).
pub fn Integer::exact_root(n : Integer, k : Int32) -> Integer? {
  let r = Integer::iroot(n, k)
  if r.pow(k) == n {
    Some(r)
  } else {
    None
  }
}

///|
pub fn Integer::to_string(self : Integer) -> String {
  match self {
    Small(i) => i.to_string()
    Big(b) => big_to_string(b)
  }
}

///|
pub impl Show for Integer with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
/// Parses a decimal integer literal (optional leading '-').
pub fn Integer::parse(s : String) -> Integer? {
  if s.length() == 0 {
    return None
  }
  let mut neg = false
  let mut start = 0
  if s[0] == '-' {
    neg = true
    start = 1
  }
  if start >= s.length() {
    return None
  }
  // Accumulate in chunks of 4 digits to keep the fast path busy.
  let mut acc = Integer::zero()
  let mut chunk = 0
  let mut chunk_len = 0
  for i in start..<s.length() {
    let c = s[i]
    if c < '0' || c > '9' {
      return None
    }
    chunk = chunk * 10 + (c.to_int() - 48)
    chunk_len += 1
    if chunk_len == 4 {
      acc = acc * Integer::from_int(10000) + Integer::from_int(chunk)
      chunk = 0
      chunk_len = 0
    }
  }
  if chunk_len > 0 {
    acc = acc * Integer::from_int(10).pow(chunk_len) + Integer::from_int(chunk)
  }
  Some(if neg { acc.neg() } else { acc })
}
