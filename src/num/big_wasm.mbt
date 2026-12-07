// Big integers on WebAssembly: the host's BigInt, through imports that the
// loader (web/kernel-wasm.js) provides. Native BigInt multiplication and
// division are far faster on large numbers than an implementation compiled
// to WebAssembly; small integers never get here (see Integer::Small).

///|
#external
type Big

///|
fn big_of_int(i : Int) -> Big = "bigint" "of_int"

///|
fn big_add(a : Big, b : Big) -> Big = "bigint" "add"

///|
fn big_sub(a : Big, b : Big) -> Big = "bigint" "sub"

///|
fn big_mul(a : Big, b : Big) -> Big = "bigint" "mul"

///|
/// Truncating division.
fn big_div(a : Big, b : Big) -> Big = "bigint" "div"

///|
fn big_neg(a : Big) -> Big = "bigint" "neg"

///|
fn big_compare(a : Big, b : Big) -> Int = "bigint" "compare"

///|
fn big_is_even(a : Big) -> Bool = "bigint" "is_even"

///|
fn big_to_int(a : Big) -> Int = "bigint" "to_int"

///|
fn big_to_double(a : Big) -> Double = "bigint" "to_double"

///|
fn big_to_string(a : Big) -> String = "bigint" "to_string"

///|
fn big_bit_length(a : Big) -> Int = "bigint" "bit_length"

///|
fn big_shl(a : Big, k : Int) -> Big = "bigint" "shl"

///|
fn big_shr(a : Big, k : Int) -> Big = "bigint" "shr"

///|
fn big_powmod(b : Big, e : Big, m : Big) -> Big = "bigint" "powmod"

///|
fn big_hash32(a : Big) -> Int = "bigint" "hash"

///|
impl Eq for Big with equal(a, b) {
  big_compare(a, b) == 0
}

///|
impl Hash for Big with hash_combine(self, hasher) {
  hasher.combine_int(big_hash32(self))
}
