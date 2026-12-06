///|
let x : @expr.Expr = @expr.Sym("x")

///|
fn n(i : Int32) -> @expr.Expr {
  @expr.Expr::int(i)
}

///|
test "diff" {
  inspect(
    @calc.diff(@expr.pow(x, n(3)) * @expr.sin(x), "x"),
    content=(
      #|x^3*cos(x) + 3*x^2*sin(x)
    ),
  )
  inspect(
    @calc.diff(@expr.exp(@expr.pow(x, n(2))), "x"),
    content=(
      #|2*x*exp(x^2)
    ),
  )
  inspect(
    @calc.diff(@expr.pow(x, x), "x"),
    content=(
      #|x^x*(log(x) + 1)
    ),
  )
  inspect(
    @calc.diff(@expr.func("atan", [x]), "x"),
    content=(
      #|1/(x^2 + 1)
    ),
  )
  inspect(
    @calc.diff(@expr.log(@expr.sin(x)), "x"),
    content=(
      #|cos(x)/sin(x)
    ),
  )
}

///|
test "series" {
  inspect(
    @calc.series(@expr.sin(x), "x", @expr.zero, 8),
    content=(
      #|x - x^3/6 + x^5/120 - x^7/5040 + O(x^8)
    ),
  )
  inspect(
    @calc.series(@expr.exp(x), "x", @expr.one, 3),
    content=(
      #|e + e*(x - 1) + e*(x - 1)^2/2 + O((x - 1)^3)
    ),
  )
  inspect(
    @calc.series(@expr.div(n(1), @expr.sin(x)), "x", @expr.zero, 4),
    content=(
      #|1/x + x/6 + 7*x^3/360 + O(x^4)
    ),
  )
  inspect(
    @calc.series(@expr.tan(x), "x", @expr.zero, 6),
    content=(
      #|x + x^3/3 + 2*x^5/15 + O(x^6)
    ),
  )
  inspect(
    @calc.series(@expr.log(n(1) + x), "x", @expr.zero, 5),
    content=(
      #|x - x^2/2 + x^3/3 - x^4/4 + O(x^5)
    ),
  )
  inspect(
    @calc.series(@expr.func("atan", [x]), "x", @expr.zero, 6),
    content=(
      #|x - x^3/3 + x^5/5 + O(x^6)
    ),
  )
  inspect(
    @calc.series(@expr.sqrt(n(1) + x), "x", @expr.zero, 3),
    content=(
      #|1 + x/2 - x^2/8 + O(x^3)
    ),
  )
}

///|
test "limits" {
  inspect(
    @calc.limit(@expr.div(@expr.sin(x), x), "x", @expr.zero),
    content=(
      #|1
    ),
  )
  inspect(
    @calc.limit(
      @expr.div(n(1) - @expr.cos(x), @expr.pow(x, n(2))),
      "x",
      @expr.zero,
    ),
    content=(
      #|1/2
    ),
  )
  inspect(
    @calc.limit(@expr.pow(n(1) + @expr.div(n(1), x), x), "x", @expr.infinity),
    content=(
      #|e
    ),
  )
  inspect(
    @calc.limit(
      @expr.div(@expr.pow(x, n(2)), @expr.exp(x)),
      "x",
      @expr.infinity,
    ),
    content=(
      #|0
    ),
  )
  inspect(
    @calc.limit(@expr.div(n(1), x), "x", @expr.zero),
    content=(
      #|zoo
    ),
  )
  inspect(
    @calc.limit(@expr.div(n(1), x), "x", @expr.zero, dir="+"),
    content=(
      #|oo
    ),
  )
  inspect(
    @calc.limit(
      @expr.div(x, @expr.sqrt(@expr.pow(x, n(2)) + n(1))),
      "x",
      @expr.infinity,
    ),
    content=(
      #|1
    ),
  )
  inspect(
    @calc.limit(x * @expr.log(x), "x", @expr.zero, dir="+"),
    content=(
      #|0
    ),
  )
  inspect(
    @calc.limit(@expr.div(@expr.pow(x, n(2)) - n(1), x - n(1)), "x", @expr.one),
    content=(
      #|2
    ),
  )
  inspect(
    @calc.limit(@expr.sqrt(@expr.pow(x, n(2)) + x) - x, "x", @expr.infinity),
    content=(
      #|1/2
    ),
  )
}

///|
test "simplify" {
  let s2 = @expr.pow(@expr.sin(x), n(2))
  let c2 = @expr.pow(@expr.cos(x), n(2))
  inspect(
    @calc.simplify(s2 + c2),
    content=(
      #|1
    ),
  )
  inspect(
    @calc.simplify(@expr.div(@expr.pow(x, n(2)) - n(1), x + n(1))),
    content=(
      #|x - 1
    ),
  )
  inspect(
    @calc.simplify(@expr.mul([n(2), @expr.sin(x), @expr.cos(x)])),
    content=(
      #|sin(2*x)
    ),
  )
  inspect(
    @calc.exp_to_trig(@calc.trig_to_exp(@expr.sin(x))),
    content=(
      #|sin(x)
    ),
  )
  inspect(
    @calc.expand_trig(@expr.sin(n(2) * x)),
    content=(
      #|2*cos(x)*sin(x)
    ),
  )
}

///|
fn integ_check(f : @expr.Expr) -> String {
  let r = @calc.integrate(f, "x")
  // Verify by differentiation.
  let d = @calc.simplify(@calc.diff(r, "x") - f)
  let ok = if d.is_zero() { "ok" } else { "CHECK: " + @expr.to_text(d) }
  @expr.to_text(r) + "  [" + ok + "]"
}

///|
test "integrate" {
  inspect(
    integ_check(@expr.pow(x, n(3))),
    content=(
      #|x^4/4  [ok]
    ),
  )
  inspect(
    integ_check(@expr.div(n(1), x)),
    content=(
      #|log(x)  [ok]
    ),
  )
  inspect(
    integ_check(@expr.sin(n(2) * x)),
    content=(
      #|-cos(2*x)/2  [ok]
    ),
  )
  inspect(
    integ_check(x * @expr.exp(x)),
    content=(
      #|x*exp(x) - exp(x)  [ok]
    ),
  )
  inspect(
    integ_check(@expr.pow(@expr.sin(x), n(2))),
    content=(
      #|x/2 - sin(2*x)/4  [ok]
    ),
  )
  inspect(
    integ_check(x * @expr.sin(x)),
    content=(
      #|-x*cos(x) + sin(x)  [ok]
    ),
  )
  inspect(
    integ_check(@expr.exp(x) * @expr.sin(x)),
    content=(
      #|-cos(x)*exp(x)/2 + exp(x)*sin(x)/2  [ok]
    ),
  )
  inspect(
    integ_check(@expr.log(x)),
    content=(
      #|x*log(x) - x  [ok]
    ),
  )
  inspect(
    integ_check(x * @expr.log(x)),
    content=(
      #|x^2*log(x)/2 - x^2/4  [ok]
    ),
  )
  inspect(
    integ_check(@expr.div(n(1), @expr.pow(x, n(2)) + n(1))),
    content=(
      #|atan(x)  [ok]
    ),
  )
  inspect(
    integ_check(@expr.div(n(1), @expr.pow(x, n(2)) - n(1))),
    content=(
      #|log(x - 1)/2 - log(x + 1)/2  [ok]
    ),
  )
  inspect(
    integ_check(@expr.div(x, @expr.pow(x, n(2)) + n(1))),
    content=(
      #|log(x^2 + 1)/2  [ok]
    ),
  )
  inspect(
    integ_check(@expr.div(n(1), @expr.pow(@expr.pow(x, n(2)) + n(1), n(2)))),
    content=(
      #|atan(x)/2 + x/(2*(x^2 + 1))  [ok]
    ),
  )
  inspect(
    integ_check(x * @expr.sin(@expr.pow(x, n(2)))),
    content=(
      #|-cos(x^2)/2  [ok]
    ),
  )
  inspect(
    integ_check(@expr.div(@expr.log(x), x)),
    content=(
      #|log(x)^2/2  [ok]
    ),
  )
  inspect(
    integ_check(@expr.div(n(1), @expr.sqrt(n(1) - @expr.pow(x, n(2))))),
    content=(
      #|asin(x)  [ok]
    ),
  )
  inspect(
    integ_check(@expr.tan(x)),
    content=(
      #|-log(cos(x))  [ok]
    ),
  )
  inspect(
    integ_check(@expr.exp(@expr.neg(@expr.pow(x, n(2))))),
    content=(
      #|sqrt(pi)*erf(x)/2  [ok]
    ),
  )
  inspect(
    integ_check(@expr.func("atan", [x])),
    content=(
      #|x*atan(x) - log(x^2 + 1)/2  [ok]
    ),
  )
  inspect(
    integ_check(@expr.mul([@expr.pow(@expr.sin(x), n(3)), @expr.cos(x)])),
    content=(
      #|sin(x)^4/4  [ok]
    ),
  )
  inspect(
    integ_check(
      @expr.div(
        @expr.pow(x, n(3)) + n(1),
        @expr.mul([x, @expr.pow(x - n(1), n(2))]),
      ),
    ),
    content=(
      #|x + log(x) + log(x - 1) - 2/(x - 1)  [ok]
    ),
  )
  inspect(
    integ_check(@expr.div(@expr.exp(x), n(1) + @expr.exp(x))),
    content=(
      #|log(exp(x) + 1)  [ok]
    ),
  )
  inspect(
    @calc.integrate_definite(@expr.sin(x), "x", @expr.zero, @expr.pi),
    content=(
      #|2
    ),
  )
  inspect(
    @calc.integrate_definite(
      @expr.exp(@expr.neg(x)),
      "x",
      @expr.zero,
      @expr.infinity,
    ),
    content=(
      #|1
    ),
  )
  inspect(
    @calc.integrate_definite(
      @expr.exp(@expr.neg(@expr.pow(x, n(2)))),
      "x",
      @expr.neg_infinity,
      @expr.infinity,
    ),
    content=(
      #|sqrt(pi)
    ),
  )
}

///|
test "sums" {
  let k = @expr.Sym("k")
  let nn = @expr.Sym("n")
  inspect(
    @calc.summation(k, "k", n(1), nn),
    content=(
      #|n*(n + 1)/2
    ),
  )
  inspect(
    @calc.summation(@expr.pow(k, n(2)), "k", n(1), nn),
    content=(
      #|n*(n + 1)*(2*n + 1)/6
    ),
  )
  inspect(
    @calc.summation(@expr.pow(n(2), k), "k", n(0), nn),
    content=(
      #|2^(n + 1) - 1
    ),
  )
  inspect(
    @calc.summation(@expr.pow(k, n(-2)), "k", n(1), @expr.infinity),
    content=(
      #|pi^2/6
    ),
  )
  inspect(
    @calc.summation(
      @expr.pow(@expr.Expr::rat(1, 2), k),
      "k",
      n(0),
      @expr.infinity,
    ),
    content=(
      #|2
    ),
  )
  inspect(
    @calc.summation(@expr.pow(k, n(3)), "k", n(1), n(10)),
    content=(
      #|3025
    ),
  )
  inspect(
    @expr.format_double(
      @calc.nintegrate(
        @expr.exp(@expr.neg(@expr.pow(x, n(2)))),
        "x",
        @expr.neg_infinity,
        @expr.infinity,
      ),
      digits=12,
    ),
    content=(
      #|1.77245385091
    ),
  )
  inspect(
    @expr.format_double(
      @calc.nintegrate(@expr.div(n(1), @expr.sqrt(x)), "x", n(0), n(1)),
      digits=12,
    ),
    content=(
      #|2.0
    ),
  )
  inspect(
    integ_check(@expr.mul([@expr.pow(@expr.sin(x), n(3)), @expr.cos(x)])),
    content=(
      #|sin(x)^4/4  [ok]
    ),
  )
}
