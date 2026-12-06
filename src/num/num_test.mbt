///|
test "integer overflow promotes to big" {
  let a = @num.Integer::from_int(2147483647)
  inspect(a + @num.Integer::one(), content="2147483648")
  inspect(a * a, content="4611686014132420609")
  inspect((a * a).exact_div(a) == a, content="true")
  inspect(@num.Integer::from_int(-2147483648).neg(), content="2147483648")
}

///|
test "parse and pow" {
  let n = @num.Integer::parse("123456789012345678901234567890").unwrap()
  inspect(n, content="123456789012345678901234567890")
  inspect(@num.Integer::from_int(3).pow(50), content="717897987691852588770249")
  inspect(@num.Integer::factorial(25), content="15511210043330985984000000")
}

///|
test "divmod floors" {
  let (q, r) = @num.Integer::from_int(-7).divmod(@num.Integer::from_int(2))
  inspect((q, r), content="(-4, 1)")
}

///|
test "gcd and roots" {
  let a = @num.Integer::parse("600851475143").unwrap()
  inspect(
    @num.Integer::gcd(a, @num.Integer::from_int(6857 * 71)),
    content="486847",
  )
  inspect(
    @num.Integer::isqrt(@num.Integer::parse("1000000000000000000000").unwrap()),
    content="31622776601",
  )
  inspect(
    @num.Integer::exact_root(@num.Integer::from_int(1 << 30), 3),
    content="Some(1024)",
  )
}

///|
test "rationals" {
  let x = @num.Rational::frac(6, -4)
  inspect(x, content="-3/2")
  inspect(x + @num.Rational::frac(1, 2), content="-1")
  inspect(x * x, content="9/4")
  inspect(@num.Rational::from_double(0.375), content="Some(3/8)")
}

///|
test "factorization" {
  let (fs, ok) = @num.Integer::factor(
    @num.Integer::parse("600851475143").unwrap(),
  )
  inspect(fs, content="[(71, 1), (839, 1), (1471, 1), (6857, 1)]")
  inspect(ok, content="true")
  let (gs, _) = @num.Integer::factor(
    @num.Integer::parse("1000000016000000063").unwrap(),
  )
  inspect(
    gs,
    content=(
      #|[(1000000007, 1), (1000000009, 1)]
    ),
  )
}

///|
test "modular primes are prime" {
  for p in @num.modular_primes() {
    assert_true(@num.Integer::from_int(p).is_prime())
  }
  inspect(@num.mulmod(67108858, 67108858, 67108859), content="1")
  inspect(@num.mulmod(@num.invmod(3, 67108859), 3, 67108859), content="1")
}
