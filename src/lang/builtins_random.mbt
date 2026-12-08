///|
/// Pseudo-random numbers: xoshiro128** (Blackman and Vigna), a small,
/// fast generator with a period of 2^128 - 1 that passes the usual
/// statistical test suites. It is not suitable for cryptography.
struct Rng {
  s : FixedArray[UInt]
}

///|
/// MurmurHash3's finalizer, to spread a seed over the state.
fn mix32(z : UInt) -> UInt {
  let z = (z ^ (z >> 16)) * 0x85ebca6bU
  let z = (z ^ (z >> 13)) * 0xc2b2ae35U
  z ^ (z >> 16)
}

///|
fn Rng::new(seed : @num.Integer) -> Rng {
  // The seed, as 16-bit chunks (the sign is one more chunk).
  let chunks : Array[UInt] = [if seed.is_neg() { 1U } else { 0U }]
  let mut n = seed.abs()
  let base = @num.Integer::from_int(65536)
  while !n.is_zero() {
    chunks.push(n.fmod(base).to_int().unwrap().reinterpret_as_uint())
    n = n.fdiv(base)
  }
  let s = FixedArray::make(4, 0U)
  for i in 0..<4 {
    let mut h = mix32(0x9e3779b9U * (i + 1).reinterpret_as_uint())
    for c in chunks {
      h = mix32(h ^ c) + 0x7f4a7c15U
    }
    s[i] = h
  }
  if s[0] == 0 && s[1] == 0 && s[2] == 0 && s[3] == 0 {
    s[0] = 1
  }
  { s, }
}

///|
fn rotl(x : UInt, k : Int) -> UInt {
  (x << k) | (x >> (32 - k))
}

///|
/// The next 32 random bits.
fn Rng::next(self : Rng) -> UInt {
  let s = self.s
  let r = rotl(s[1] * 5U, 7) * 9U
  let t = s[1] << 9
  s[2] = s[2] ^ s[0]
  s[3] = s[3] ^ s[1]
  s[1] = s[1] ^ s[2]
  s[0] = s[0] ^ s[3]
  s[2] = s[2] ^ t
  s[3] = rotl(s[3], 11)
  r
}

///|
/// A double uniform in [0, 1), with 53 random bits.
fn Rng::uniform(self : Rng) -> Double {
  let hi = (self.next() >> 5).to_double()
  let lo = (self.next() >> 6).to_double()
  (hi * 67108864.0 + lo) / 9007199254740992.0
}

///|
/// An integer uniform in [0, m), for m > 0.
fn Rng::below(self : Rng, m : @num.Integer) -> @num.Integer {
  if m.bit_length() <= 31 {
    let mm = m.to_int().unwrap().reinterpret_as_uint()
    // Rejects the few values that would make the remainder biased.
    let threshold = (0U - mm) % mm
    while true {
      let r = self.next()
      if r >= threshold {
        return @num.Integer::from_int((r % mm).reinterpret_as_int())
      }
    }
  }
  // Large ranges: 64 more bits than needed, so the bias is below 2^-64.
  let words = m.bit_length() / 32 + 3
  let mut r = @num.Integer::zero()
  for _ in 0..<words {
    let w = self.next()
    let w = @num.Integer::from_int((w >> 16).reinterpret_as_int())
      .shl(16)
      .add(@num.Integer::from_int((w & 0xffffU).reinterpret_as_int()))
    r = r.shl(32).add(w)
  }
  r.fmod(m)
}

///|
/// The shape of the result of random(a, b, n) and randint(a, b, n): a
/// count, or a list of dimensions.
fn random_dims(name : String, e : Expr) -> Array[Int] raise EvalError {
  let dims = match e {
    List(xs) => xs.map(x => x.as_int().unwrap_or(-1))
    _ => [e.as_int().unwrap_or(-1)]
  }
  let mut total = 1.0
  for d in dims {
    if d < 0 {
      raise EvalError(
        "\{name}: the count must be a non-negative integer or a list of them",
      )
    }
    total = total * d.to_double()
  }
  if total > 10000000.0 {
    raise EvalError("\{name}: too many values (at most 10^7)")
  }
  dims
}

///|
fn random_array(dims : ArrayView[Int], gen : () -> Expr) -> Expr {
  match dims {
    [] => gen()
    [n, .. rest] => List(Array::makei(n, _ => random_array(rest, gen)))
  }
}

///|
fn real_bound(name : String, e : Expr) -> Double raise EvalError {
  match @expr.to_double(@expr.evalf(e)) {
    Some(d) if !d.is_nan() && !d.is_inf() => d
    _ => raise EvalError("\{name}: the bounds must be real numbers")
  }
}

///|
fn integer_bound(name : String, e : Expr) -> @num.Integer raise EvalError {
  match integer_of(e) {
    Some(n) => n
    None => raise EvalError("\{name}: the bounds must be integers")
  }
}

///|
/// random, randint, seed and shuffle; None for other names.
fn Session::random_builtin(
  self : Session,
  name : String,
  a : Array[Expr],
) -> Expr? raise EvalError {
  // The preview of a definition (quote_user) must not draw numbers: it
  // would show one draw as if it were the value, and use up the sequence.
  if self.quote_user && name != "seed" && name != "seed_random" &&
    (name == "random" || name == "randint" || name == "random_integer" ||
    name == "shuffle") {
    raise EvalError("\{name} is drawn when called")
  }
  let r = match name {
    "random" if a.length() >= 1 && a.length() <= 2 && is_distribution(a[0]) => {
      let d = a[0]
      let rng = self.rng
      if a.length() == 2 {
        let dims = random_dims(name, a[1])
        let out = random_array(dims[:], () => Str(""))
        fn fill(e : Expr) -> Expr raise EvalError {
          match e {
            List(xs) => List(xs.map(fill))
            _ => dist_draw(d, rng)
          }
        }
        fill(out)
      } else {
        dist_draw(d, rng)
      }
    }
    "random" => {
      arity(name, a, 0, 3)
      let (lo, hi) = match a.length() {
        0 => (0.0, 1.0)
        1 => raise EvalError("random expects (), (a, b) or (a, b, n)")
        _ => (real_bound(name, a[0]), real_bound(name, a[1]))
      }
      let rng = self.rng
      let gen = () => Expr::Float(lo + (hi - lo) * rng.uniform())
      if a.length() == 3 {
        random_array(random_dims(name, a[2])[:], gen)
      } else {
        gen()
      }
    }
    "randint" | "random_integer" => {
      arity(name, a, 2, 3)
      let lo = integer_bound(name, a[0])
      let hi = integer_bound(name, a[1])
      let m = hi.sub(lo).add(@num.Integer::one())
      if m.sign() <= 0 {
        raise EvalError("randint: the range \{lo}..\{hi} is empty")
      }
      let rng = self.rng
      let gen = () => Expr::integer(lo.add(rng.below(m)))
      if a.length() == 3 {
        random_array(random_dims(name, a[2])[:], gen)
      } else {
        gen()
      }
    }
    "seed" | "seed_random" => {
      arity(name, a, 1, 1)
      match integer_of(a[0]) {
        Some(n) => self.rng = Rng::new(n)
        None => raise EvalError("seed expects an integer")
      }
      Str("")
    }
    "shuffle" => {
      arity(name, a, 1, 1)
      guard a[0] is List(xs) else { raise EvalError("shuffle expects a list") }
      let ys = xs.copy()
      for i = ys.length() - 1; i > 0; i = i - 1 {
        let j = self.rng.below(@num.Integer::from_int(i + 1)).to_int().unwrap()
        let t = ys[i]
        ys[i] = ys[j]
        ys[j] = t
      }
      List(ys)
    }
    _ => return None
  }
  Some(r)
}

///|
test "xoshiro128** reference outputs" {
  let rng : Rng = { s: [1U, 2U, 3U, 4U] }
  let got = [rng.next(), rng.next(), rng.next(), rng.next(), rng.next()]
  inspect(got, content="[11520, 0, 5927040, 70819200, 2031721883]")
}
