// Big integers on JavaScript (and native backends): MoonBit's BigInt, which
// on JavaScript is the engine's own BigInt.

///|
type Big = BigInt

///|
fn big_of_int(i : Int) -> Big {
  BigInt::from_int(i)
}

///|
fn big_add(a : Big, b : Big) -> Big {
  a + b
}

///|
fn big_sub(a : Big, b : Big) -> Big {
  a - b
}

///|
fn big_mul(a : Big, b : Big) -> Big {
  a * b
}

///|
/// Truncating division.
fn big_div(a : Big, b : Big) -> Big {
  a / b
}

///|
fn big_neg(a : Big) -> Big {
  -a
}

///|
fn big_compare(a : Big, b : Big) -> Int {
  a.compare(b)
}

///|
fn big_is_even(a : Big) -> Bool {
  (a % BigInt::from_int(2)).is_zero()
}

///|
fn big_to_int(a : Big) -> Int {
  a.to_int()
}

///|
fn big_to_double(a : Big) -> Double {
  a.to_double()
}

///|
fn big_to_string(a : Big) -> String {
  a.to_string()
}

///|
fn big_bit_length(a : Big) -> Int {
  a.abs().bit_length()
}

///|
fn big_shl(a : Big, k : Int) -> Big {
  a << k
}

///|
fn big_shr(a : Big, k : Int) -> Big {
  a >> k
}

///|
fn big_powmod(b : Big, e : Big, m : Big) -> Big {
  b.pow(e, modulus=m)
}
