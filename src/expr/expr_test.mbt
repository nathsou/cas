///|
fn x() -> @expr.Expr {
  @expr.Sym("x")
}

///|
fn y() -> @expr.Expr {
  @expr.Sym("y")
}

///|
fn n(i : Int32) -> @expr.Expr {
  @expr.Expr::int(i)
}

///|
test "collect like terms" {
  inspect(
    x() + x(),
    content=(
      #|2*x
    ),
  )
  inspect(
    x() + y() - x(),
    content=(
      #|y
    ),
  )
  inspect(
    n(2) * x() * x() + n(3) * x() + n(1) + x() * n(3),
    content=(
      #|2*x^2 + 6*x + 1
    ),
  )
  inspect(
    x() * y() * x(),
    content=(
      #|x^2*y
    ),
  )
  inspect(
    @expr.div(x(), x()),
    content=(
      #|1
    ),
  )
  inspect(
    n(2) * (x() + n(1)),
    content=(
      #|2*x + 2
    ),
  )
}

///|
test "radicals" {
  inspect(
    @expr.sqrt(n(8)),
    content=(
      #|2*sqrt(2)
    ),
  )
  inspect(
    @expr.sqrt(n(12)) * @expr.sqrt(n(3)),
    content=(
      #|6
    ),
  )
  inspect(
    @expr.sqrt(n(2)) * @expr.sqrt(n(3)),
    content=(
      #|sqrt(6)
    ),
  )
  inspect(
    @expr.div(n(1), @expr.sqrt(n(2))),
    content=(
      #|sqrt(2)/2
    ),
  )
  inspect(
    @expr.sqrt(n(-4)),
    content=(
      #|2*I
    ),
  )
  inspect(
    @expr.pow(n(8), @expr.Expr::rat(2, 3)),
    content=(
      #|4
    ),
  )
  inspect(
    @expr.pow(n(-8), @expr.Expr::rat(1, 3)),
    content=(
      #|2*(-1)^(1/3)
    ),
  )
  inspect(
    @expr.pow(@expr.imag, n(3)),
    content=(
      #|-I
    ),
  )
  inspect(
    @expr.sqrt(n(4) * x()),
    content=(
      #|2*sqrt(x)
    ),
  )
}

///|
test "functions" {
  inspect(
    @expr.sin(@expr.pi),
    content=(
      #|0
    ),
  )
  inspect(
    @expr.cos(@expr.mul([@expr.Expr::rat(1, 3), @expr.pi])),
    content=(
      #|1/2
    ),
  )
  inspect(
    @expr.sin(@expr.mul([@expr.Expr::rat(5, 4), @expr.pi])),
    content=(
      #|-sqrt(2)/2
    ),
  )
  inspect(
    @expr.sin(@expr.neg(x())),
    content=(
      #|-sin(x)
    ),
  )
  inspect(
    @expr.cos(@expr.neg(x())),
    content=(
      #|cos(x)
    ),
  )
  inspect(
    @expr.cos(x() + @expr.pi),
    content=(
      #|-cos(x)
    ),
  )
  inspect(
    @expr.log(@expr.e_const),
    content=(
      #|1
    ),
  )
  inspect(
    @expr.exp(@expr.log(x())),
    content=(
      #|x
    ),
  )
  inspect(
    @expr.exp(x()) * @expr.exp(y()),
    content=(
      #|exp(x + y)
    ),
  )
  inspect(
    @expr.exp(@expr.mul([@expr.imag, @expr.pi])),
    content=(
      #|-1
    ),
  )
  inspect(
    @expr.func("factorial", [n(20)]),
    content=(
      #|2432902008176640000
    ),
  )
  inspect(
    @expr.func("gamma", [@expr.Expr::rat(5, 2)]),
    content=(
      #|3*sqrt(pi)/4
    ),
  )
  inspect(
    @expr.tan(@expr.mul([@expr.Expr::rat(1, 6), @expr.pi])),
    content=(
      #|sqrt(3)/3
    ),
  )
}

///|
test "printing" {
  let e = @expr.div(x() + n(1), n(2) * y())
  inspect(
    e,
    content=(
      #|(x + 1)/(2*y)
    ),
  )
  inspect(
    @expr.to_latex(e),
    content=(
      #|\frac{x + 1}{2 y}
    ),
  )
  inspect(
    @expr.to_latex(@expr.sqrt(x()) + @expr.pow(@expr.sin(x()), n(2))),
    content=(
      #|\sin^{2}\left(x\right) + \sqrt{x}
    ),
  )
  inspect(
    @expr.to_mathml(@expr.div(n(1), x())),
    content=(
      #|<math display="block"><mfrac><mn>1</mn><mi>x</mi></mfrac></math>
    ),
  )
  inspect(
    x() - n(3) * y(),
    content=(
      #|x - 3*y
    ),
  )
  inspect(
    @expr.evalf(@expr.sqrt(n(2)) + @expr.pi),
    content=(
      #|4.55580621596289
    ),
  )
  inspect(
    @expr.pow(x(), @expr.Expr::rat(2, 3)),
    content=(
      #|x^(2/3)
    ),
  )
  inspect(
    @expr.neg(@expr.pow(x(), n(2))),
    content=(
      #|-x^2
    ),
  )
  inspect(
    @expr.pow(@expr.Expr::rat(-1, 2), x()),
    content=(
      #|(-1/2)^x
    ),
  )
}

///|
test "subs and compile" {
  let e = n(3) * x() * x() + y()
  inspect(
    @expr.subs(e, x(), n(2)),
    content=(
      #|y + 12
    ),
  )
  let f = @expr.compile_real(@expr.sin(x()) + x(), "x")
  inspect(
    f(0.0),
    content=(
      #|0
    ),
  )
  inspect(
    @expr.format_double(1.0 / 3.0),
    content=(
      #|0.333333333333333
    ),
  )
  inspect(
    @expr.format_double(1.0e20),
    content=(
      #|1.0e20
    ),
  )
  inspect(
    @expr.format_double(123.5),
    content=(
      #|123.5
    ),
  )
}
