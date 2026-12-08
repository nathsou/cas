// Exact rationals in lowest terms with a positive denominator.

///|
#derive(Eq, Hash)
pub struct Rational {
  num : Integer
  den : Integer
}

///|
pub fn Rational::new(num : Integer, den : Integer) -> Rational {
  if den.is_zero() {
    abort("Rational with zero denominator")
  }
  if num.is_zero() {
    return { num: Integer::zero(), den: Integer::one(), }
  }
  let g = Integer::gcd(num, den)
  let mut n = num
  let mut d = den
  if !g.is_one() {
    n = n.exact_div(g)
    d = d.exact_div(g)
  }
  if d.is_neg() {
    n = n.neg()
    d = d.neg()
  }
  { num: n, den: d, }
}

///|
pub fn Rational::from_integer(n : Integer) -> Rational {
  { num: n, den: Integer::one(), }
}

///|
pub fn Rational::from_int(n : Int32) -> Rational {
  { num: Integer::from_int(n), den: Integer::one(), }
}

///|
pub fn Rational::frac(n : Int32, d : Int32) -> Rational {
  Rational::new(Integer::from_int(n), Integer::from_int(d))
}

///|
pub fn Rational::zero() -> Rational {
  Rational::from_int(0)
}

///|
pub fn Rational::one() -> Rational {
  Rational::from_int(1)
}

///|
pub fn Rational::num(self : Rational) -> Integer {
  self.num
}

///|
pub fn Rational::den(self : Rational) -> Integer {
  self.den
}

///|
pub fn Rational::is_zero(self : Rational) -> Bool {
  self.num.is_zero()
}

///|
pub fn Rational::is_one(self : Rational) -> Bool {
  self.num.is_one() && self.den.is_one()
}

///|
pub fn Rational::is_minus_one(self : Rational) -> Bool {
  self.num == Integer::from_int(-1) && self.den.is_one()
}

///|
pub fn Rational::is_integer(self : Rational) -> Bool {
  self.den.is_one()
}

///|
pub fn Rational::is_neg(self : Rational) -> Bool {
  self.num.is_neg()
}

///|
pub fn Rational::sign(self : Rational) -> Int32 {
  self.num.sign()
}

///|
pub fn Rational::to_int(self : Rational) -> Int32? {
  if self.den.is_one() {
    self.num.to_int()
  } else {
    None
  }
}

///|
pub fn Rational::to_double(self : Rational) -> Double {
  let n = self.num.to_double()
  let d = self.den.to_double()
  if n.is_inf() || d.is_inf() {
    // Scale down both parts to avoid inf/inf.
    let shift = Int32::max(self.num.bit_length(), self.den.bit_length()) - 1000
    let ns = Integer::from_big(big_shr(self.num.to_big(), shift)).to_double()
    let ds = Integer::from_big(big_shr(self.den.to_big(), shift)).to_double()
    ns / ds
  } else {
    n / d
  }
}

///|
/// The natural logarithm of |n|, also when n is beyond the range of a
/// double (from its leading bits and its bit length).
pub fn Integer::ln_abs(n : Integer) -> Double {
  let bits = n.bit_length()
  if bits <= 1000 {
    return @math.ln(n.abs().to_double())
  }
  let shift = bits - 64
  let top = Integer::from_big(big_shr(n.abs().to_big(), shift)).to_double()
  @math.ln(top) + shift.to_double() * 0.6931471805599453
}

///|
/// The natural logarithm of |r|, also when its parts are beyond the range
/// of a double.
pub fn Rational::ln_abs(self : Rational) -> Double {
  self.num.ln_abs() - self.den.ln_abs()
}

///|
/// Whether the numerator or the denominator has more than `bits` bits.
pub fn Rational::is_huge(self : Rational, bits : Int) -> Bool {
  self.num.bit_length() > bits || self.den.bit_length() > bits
}

///|
pub fn Rational::add(self : Rational, o : Rational) -> Rational {
  if self.den.is_one() && o.den.is_one() {
    return { num: self.num + o.num, den: Integer::one(), }
  }
  Rational::new(self.num * o.den + o.num * self.den, self.den * o.den)
}

///|
pub fn Rational::neg(self : Rational) -> Rational {
  { num: self.num.neg(), den: self.den, }
}

///|
pub fn Rational::sub(self : Rational, o : Rational) -> Rational {
  self.add(o.neg())
}

///|
pub fn Rational::mul(self : Rational, o : Rational) -> Rational {
  if self.den.is_one() && o.den.is_one() {
    return { num: self.num * o.num, den: Integer::one(), }
  }
  Rational::new(self.num * o.num, self.den * o.den)
}

///|
pub fn Rational::inv(self : Rational) -> Rational {
  Rational::new(self.den, self.num)
}

///|
pub fn Rational::div(self : Rational, o : Rational) -> Rational {
  Rational::new(self.num * o.den, self.den * o.num)
}

///|
pub fn Rational::abs(self : Rational) -> Rational {
  { num: self.num.abs(), den: self.den, }
}

///|
pub fn Rational::pow(self : Rational, e : Int32) -> Rational {
  if e >= 0 {
    { num: self.num.pow(e), den: self.den.pow(e), }
  } else {
    Rational::new(self.den.pow(-e), self.num.pow(-e))
  }
}

///|
pub fn Rational::floor(self : Rational) -> Integer {
  self.num.fdiv(self.den)
}

///|
pub fn Rational::compare(self : Rational, o : Rational) -> Int32 {
  (self.num * o.den).compare(o.num * self.den)
}

///|
pub impl Compare for Rational with fn compare(a, b) {
  Rational::compare(a, b)
}

///|
pub impl Add for Rational with fn add(a, b) {
  Rational::add(a, b)
}

///|
pub impl Sub for Rational with fn sub(a, b) {
  Rational::sub(a, b)
}

///|
pub impl Mul for Rational with fn mul(a, b) {
  Rational::mul(a, b)
}

///|
pub impl Div for Rational with fn div(a, b) {
  Rational::div(a, b)
}

///|
pub impl Neg for Rational with fn neg(a) {
  Rational::neg(a)
}

///|
pub fn Rational::to_string(self : Rational) -> String {
  if self.den.is_one() {
    self.num.to_string()
  } else {
    "\{self.num}/\{self.den}"
  }
}

///|
pub impl Show for Rational with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
/// Converts a finite double to the exact rational it represents.
pub fn Rational::from_double(x : Double) -> Rational? {
  if x.is_nan() || x.is_inf() {
    return None
  }
  if x == 0.0 {
    return Some(Rational::zero())
  }
  let mut m = x.abs()
  let mut e = 0
  while m != m.floor() && e < 1100 {
    m = m * 2.0
    e += 1
  }
  let mut n = Integer::zero()
  // m is now an integer-valued double; rebuild it exactly.
  let parts : Array[Int32] = []
  let mut mm = m
  while mm > 0.0 {
    let r = mm % 1073741824.0
    parts.push(r.to_int())
    mm = (mm - r) / 1073741824.0
  }
  for i = parts.length() - 1; i >= 0; i = i - 1 {
    n = n * Integer::from_int(1073741824) + Integer::from_int(parts[i])
  }
  if x < 0.0 {
    n = n.neg()
  }
  Some(Rational::new(n, Integer::one().shl(e)))
}
