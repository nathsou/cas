///|
let x : @expr.Expr = @expr.Sym("x")

///|
let y : @expr.Expr = @expr.Sym("y")

///|
fn n(i : Int32) -> @expr.Expr {
  @expr.Expr::int(i)
}

///|
fn show(r : Array[@expr.Expr]?) -> String {
  match r {
    Some(vs) => "[" + vs.map(@expr.to_text).join(", ") + "]"
    None => "unsolved"
  }
}

///|
test "solve" {
  inspect(
    show(@solve.solve(@expr.pow(x, n(2)) - n(4), "x")),
    content=(
      #|[-2, 2]
    ),
  )
  inspect(
    show(@solve.solve(@expr.pow(x, n(2)) + x - n(1), "x")),
    content=(
      #|[-sqrt(5)/2 - 1/2, sqrt(5)/2 - 1/2]
    ),
  )
  inspect(
    show(@solve.solve(@expr.pow(x, n(2)) + n(1), "x")),
    content=(
      #|[-I, I]
    ),
  )
  inspect(
    show(
      @solve.solve(
        @expr.pow(x, n(3)) - n(6) * @expr.pow(x, n(2)) + n(11) * x - n(6),
        "x",
      ),
    ),
    content=(
      #|[1, 2, 3]
    ),
  )
  inspect(
    show(@solve.solve(@expr.pow(x, n(3)) - n(2) * x - n(5), "x")),
    content=(
      #|[2.09455148154233, -1.04727574077116 - 1.13593988908893*I, -1.04727574077116 + 1.13593988908893*I]
    ),
  )
  inspect(
    show(@solve.solve(@expr.exp(x) - n(3), "x")),
    content=(
      #|[log(3)]
    ),
  )
  inspect(
    show(@solve.solve(@expr.Rel("=", @expr.sin(x), @expr.half), "x")),
    content=(
      #|[pi/6, 5*pi/6]
    ),
  )
  inspect(
    show(@solve.solve(@expr.Rel("=", @expr.log(x + n(1)), n(2)), "x")),
    content=(
      #|[exp(2) - 1]
    ),
  )
  inspect(
    show(@solve.solve(@expr.Rel("=", @expr.sqrt(x), n(3)), "x")),
    content=(
      #|[9]
    ),
  )
  inspect(
    show(@solve.solve(@expr.pow(x, n(4)) - n(1), "x")),
    content=(
      #|[-1, 1, -I, I]
    ),
  )
  inspect(
    show(
      @solve.solve(
        @expr.pow(@expr.exp(x), n(2)) - n(3) * @expr.exp(x) + n(2),
        "x",
      ),
    ),
    content=(
      #|[0, log(2)]
    ),
  )
  inspect(
    show(
      @solve.solve(
        @expr.Sym("a") * @expr.pow(x, n(2)) +
        @expr.Sym("b") * x +
        @expr.Sym("c"),
        "x",
      ),
    ),
    content=(
      #|[-(b + sqrt(b^2 - 4*a*c))/(2*a), -(b - sqrt(b^2 - 4*a*c))/(2*a)]
    ),
  )
  inspect(
    show(@solve.solve(@expr.div(@expr.pow(x, n(2)) - n(1), x - n(1)), "x")),
    content=(
      #|[-1]
    ),
  )
}

///|
test "systems" {
  let sys = [@expr.Rel("=", x + y, n(3)), @expr.Rel("=", x - y, n(1))]
  inspect(
    @solve.solve_system(sys, ["x", "y"]).map(s => {
      s.map(r => r.map(@expr.to_text))
    }),
    content=(
      #|Some([[x = 2, y = 1]])
    ),
  )
  let sys2 = [@expr.Rel("=", x + y, n(3)), @expr.Rel("=", x * y, n(2))]
  inspect(
    @solve.solve_system(sys2, ["x", "y"]).map(s => {
      s.map(r => r.map(@expr.to_text))
    }),
    content=(
      #|Some([[x = 2, y = 1], [x = 1, y = 2]])
    ),
  )
  let sys3 = [
    @expr.Rel("=", @expr.pow(x, n(2)) + @expr.pow(y, n(2)), n(1)),
    @expr.Rel("=", x, y),
  ]
  inspect(
    @solve.solve_system(sys3, ["x", "y"]).map(s => {
      s.map(r => r.map(@expr.to_text))
    }),
    content=(
      #|Some([[x = -sqrt(2)/2, y = -sqrt(2)/2], [x = sqrt(2)/2, y = sqrt(2)/2]])
    ),
  )
}

///|
test "linalg" {
  let m = [[n(2), n(1)], [n(1), n(2)]]
  inspect(
    @solve.det(m),
    content=(
      #|Some(3)
    ),
  )
  inspect(
    @solve.inverse(m).map(@solve.from_matrix),
    content=(
      #|Some([[2/3, -1/3], [-1/3, 2/3]])
    ),
  )
  inspect(
    @solve.eigenvals(m).map(vs => vs.map(v => (@expr.to_text(v.0), v.1))),
    content=(
      #|Some([(3, 1), (1, 1)])
    ),
  )
  let s = [[x, y], [y, x]]
  inspect(
    @solve.det(s),
    content=(
      #|Some((x + y)*(x - y))
    ),
  )
  inspect(
    @solve.rank([[n(1), n(2)], [n(2), n(4)]]),
    content=(
      #|1
    ),
  )
  inspect(
    @solve.nullspace([[n(1), n(2)], [n(2), n(4)]]).map(r => r.map(@expr.to_text)),
    content=(
      #|[[-2, 1]]
    ),
  )
  let rot = [[n(0), n(-1)], [n(1), n(0)]]
  inspect(
    @solve.eigenvals(rot).map(vs => vs.map(v => @expr.to_text(v.0))),
    content=(
      #|Some([-I, I])
    ),
  )
}
