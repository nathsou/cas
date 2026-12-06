///|
fn z(i : Int) -> @num.Integer {
  @num.Integer::from_int(i)
}

///|
fn show_ints(xs : Array[@num.Integer]) -> String {
  xs.map(x => x.to_string()).join(",")
}

///|
test "prime counting" {
  let pis = [10.0, 100.0, 1.0e6, 1.0e7, 1.0e9, 1.0e10].map(@num.prime_pi)
  inspect(pis.map(x => x.to_int64().to_string()).join(","), content=(
    #|4,25,78498,664579,50847534,455052511
  ))
  let ps = [1.0, 6.0, 1.0e4, 1.0e6, 1.0e7].map(@num.nth_prime)
  inspect(ps.map(x => x.to_int64().to_string()).join(","), content=(
    #|2,13,104729,15485863,179424691
  ))
  inspect(
    @num.primes_between(90.0, 130.0).map(x => x.to_int().to_string()).join(","),
    content=(
      #|97,101,103,107,109,113,127
    ),
  )
}

///|
test "arithmetic functions" {
  inspect(z(36).totient(), content=(
    #|12
  ))
  inspect(z(561).carmichael(), content=(
    #|80
  ))
  inspect(show_ints(z(28).divisors()), content=(
    #|1,2,4,7,14,28
  ))
  inspect(z(28).divisor_sigma(1), content=(
    #|56
  ))
  inspect(z(12).divisor_sigma(0), content=(
    #|6
  ))
  inspect([z(30).mobius(), z(12).mobius(), z(1).mobius()], content=(
    #|[-1, 0, 1]
  ))
  inspect(@num.Integer::jacobi(z(1001), z(9907)), content=(
    #|Some(-1)
  ))
  inspect(z(3).modinv(z(7)), content=(
    #|Some(5)
  ))
  inspect(@num.crt([z(2), z(3), z(2)], [z(3), z(5), z(7)]), content=(
    #|Some((23, 105))
  ))
  inspect(@num.crt([z(1), z(2)], [z(4), z(6)]), content=(
    #|None
  ))
  inspect(z(2).mult_order(z(7)), content=(
    #|Some(3)
  ))
  inspect([z(7), z(18), z(8)].map(n => n.primitive_root()), content=(
    #|[Some(3), Some(5), None]
  ))
  inspect(@num.Integer::discrete_log(z(3), z(13), z(17)), content=(
    #|Some(4)
  ))
  inspect(show_ints(z(10).sqrt_mod_prime(z(13))), content=(
    #|6,7
  ))
  inspect(@num.fibonacci(100), content=(
    #|354224848179261915075
  ))
  inspect(@num.lucas(10), content=(
    #|123
  ))
  inspect(@num.primorial(20), content=(
    #|9699690
  ))
  inspect(z(255).digits(2), content=(
    #|[1, 1, 1, 1, 1, 1, 1, 1]
  ))
  inspect(z(100).prev_prime(), content=(
    #|Some(97)
  ))
}
