///|
fn p(s : String) -> @expr.Expr {
  // Tiny helper: build expressions with the expr API.
  ignore(s)
  @expr.zero
}

///|
let x : @expr.Expr = @expr.Sym("x")

///|
let y : @expr.Expr = @expr.Sym("y")

///|
fn n(i : Int32) -> @expr.Expr {
  @expr.Expr::int(i)
}

///|
test "expand" {
  ignore(p(""))
  inspect(
    @poly.expand(@expr.pow(x + n(1), n(3))),
    content=(
      #|x^3 + 3*x^2 + 3*x + 1
    ),
  )
  inspect(
    @poly.expand((x + y) * (x - y)),
    content=(
      #|x^2 - y^2
    ),
  )
  inspect(
    @poly.expand(@expr.div(@expr.pow(x + n(1), n(2)), y)),
    content=(
      #|x^2/y + 2*x/y + 1/y
    ),
  )
  inspect(
    @poly.expand(@expr.sin(x * (x + n(1)))),
    content=(
      #|sin(x^2 + x)
    ),
  )
  let big = @poly.expand(@expr.pow(x + y + @expr.Sym("z") + n(1), n(10)))
  inspect(
    big.args().length(),
    content=(
      #|286
    ),
  )
}

///|
test "cancel and gcd" {
  let num = @expr.pow(x, n(2)) - n(1)
  let den = x - n(1)
  inspect(
    @poly.cancel(@expr.div(num, den)),
    content=(
      #|x + 1
    ),
  )
  inspect(
    @poly.cancel(@expr.div(n(1), x) + @expr.div(n(1), y)),
    content=(
      #|(x + y)/(x*y)
    ),
  )
  inspect(
    @poly.gcd_expr(
      @poly.expand((x + y) * (x - n(2) * y)),
      @poly.expand((x + y) * (x + n(3))),
    ),
    content=(
      #|x + y
    ),
  )
  inspect(
    @poly.cancel(
      @expr.div(
        @expr.pow(x, n(3)) - @expr.pow(y, n(3)),
        @expr.pow(x, n(2)) - @expr.pow(y, n(2)),
      ),
    ),
    content=(
      #|(x^2 + y^2 + x*y)/(x + y)
    ),
  )
  inspect(
    @poly.cancel(@expr.div(n(2) * x + n(2), n(4) * y)),
    content=(
      #|(x + 1)/(2*y)
    ),
  )
}

///|
test "coeffs and division" {
  inspect(
    @poly.coeffs_in(@expr.pow(x + y, n(2)), x),
    content=(
      #|Some([y^2, 2*y, 1])
    ),
  )
  inspect(
    @poly.poly_divide(@expr.pow(x, n(3)) - n(1), x - n(1), x),
    content=(
      #|Some((x^2 + x + 1, 0))
    ),
  )
  inspect(
    @poly.resultant_expr(@expr.pow(x, n(2)) - y, x - n(1), x),
    content=(
      #|Some(1 - y)

    ),
  )
}

///|
test "factor univariate" {
  inspect(
    @poly.factor(@expr.pow(x, n(2)) - n(1)),
    content=(
      #|(x - 1)*(x + 1)
    ),
  )
  inspect(
    @poly.factor(n(2) * @expr.pow(x, n(2)) + n(4) * x + n(2)),
    content=(
      #|2*(x + 1)^2
    ),
  )
  inspect(
    @poly.factor(@expr.pow(x, n(4)) - n(1)),
    content=(
      #|(x - 1)*(x + 1)*(x^2 + 1)
    ),
  )
  inspect(
    @poly.factor(@expr.pow(x, n(6)) - n(1)),
    content=(
      #|(x - 1)*(x + 1)*(x^2 + x + 1)*(x^2 - x + 1)
    ),
  )
  inspect(
    @poly.factor(@expr.pow(x, n(4)) + n(4)),
    content=(
      #|(x^2 - 2*x + 2)*(x^2 + 2*x + 2)
    ),
  )
  inspect(
    @poly.factor(
      @poly.expand((n(3) * x - n(2)) * (x + n(5)) * @expr.pow(x - n(1), n(3))),
    ),
    content=(
      #|(x - 1)^3*(x + 5)*(3*x - 2)
    ),
  )
  inspect(
    @poly.factor(@expr.pow(x, n(4)) - n(10) * @expr.pow(x, n(2)) + n(1)),
    content=(
      #|x^4 - 10*x^2 + 1
    ),
  )
  inspect(
    @poly.factor(@expr.pow(x, n(12)) - n(1)),
    content=(
      #|(x - 1)*(x + 1)*(x^2 + 1)*(x^2 + x + 1)*(x^2 - x + 1)*(x^4 - x^2 + 1)
    ),
  )
  inspect(
    @poly.factor(
      @expr.div(@expr.pow(x, n(2)) - n(4), @expr.pow(x, n(2)) + n(4) * x + n(4)),
    ),
    content=(
      #|(x - 2)/(x + 2)
    ),
  )
}

///|
test "factor multivariate" {
  inspect(
    @poly.factor(@expr.pow(x, n(2)) - @expr.pow(y, n(2))),
    content=(
      #|(x + y)*(x - y)
    ),
  )
  inspect(
    @poly.factor(@poly.expand((x + y + n(1)) * (x * y - n(2)))),
    content=(
      #|(x + y + 1)*(x*y - 2)
    ),
  )
  inspect(
    @poly.factor(@poly.expand(@expr.pow(x + y, n(3)))),
    content=(
      #|(x + y)^3
    ),
  )
  inspect(
    @poly.factor(@expr.pow(x, n(3)) - @expr.pow(y, n(3))),
    content=(
      #|(x - y)*(x^2 + y^2 + x*y)
    ),
  )
  inspect(
    @poly.factor(@poly.expand(n(6) * x * y + n(9) * y)),
    content=(
      #|3*y*(2*x + 3)
    ),
  )
}

///|
test "apart" {
  inspect(
    @poly.apart(@expr.div(n(1), @expr.pow(x, n(2)) - n(1)), x),
    content=(
      #|1/(2*(x - 1)) - 1/(2*(x + 1))
    ),
  )
  inspect(
    @poly.apart(
      @expr.div(
        @expr.pow(x, n(3)) + n(1),
        @expr.mul([x, @expr.pow(x - n(1), n(2))]),
      ),
      x,
    ),
    content=(
      #|1/x + 1/(x - 1) + 2/(x - 1)^2 + 1
    ),
  )
  inspect(
    @poly.apart(@expr.div(n(1), @expr.mul([x, @expr.pow(x, n(2)) + n(1)])), x),
    content=(
      #|1/x - x/(x^2 + 1)
    ),
  )
}
