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
