///|
fn run(src : String) -> String {
  let s = @lang.Session::new()
  let out : Array[String] = []
  try {
    for st in @lang.parse_program(src) {
      match s.run_stmt(st) {
        Value(v) => out.push(@expr.to_text(v))
        Assigned(n, v) => out.push("\{n} := \{@expr.to_text(v)}")
        Defined(n, ps, v) => out.push("\{n}(\{ps.join(", ")}) := \{@expr.to_text(v)}")
        Derived(d) => out.push(show_derivation(s, d))
        Assumed(fs) => out.push("assume " + fs.map(@expr.to_text).join(", "))
        GoalStated(i) => out.push("goal #\{i}")
      }
    }
  } catch {
    @lang.LangError(msg, l, c) => out.push("syntax error \{l}:\{c}: \{msg}")
    @lang.EvalError(msg) => out.push("error: \{msg}")
    e => out.push("other: \{e}")
  }
  for i, g in s.cell_goals() {
    out.push(
      "goal #\{i}: \{g.status}" +
      (match g.gap {
        Some(x) => " gap " + @expr.to_text(x)
        None => ""
      }) +
      (if g.note == "" { "" } else { " (" + g.note + ")" }),
    )
  }
  out.join("\n")
}

///|
fn show_derivation(s : @lang.Session, d : @lang.Derivation) -> String {
  let _ = s
  let lines = ["derive " + @expr.to_text(d.start)]
  for st in d.steps {
    let c = st.check
    let mut line = "  \{st.rel} \{@expr.to_text(st.expr)}  [\{c.verdict.name()}"
    if c.how != "" {
      line = line + " " + c.how
    }
    if c.points > 0 {
      line = line + " \{c.points} points"
    }
    if c.at.length() > 0 {
      line = line +
        " at " +
        c.at.map(p => "\{p.0} = \{@expr.to_text(p.1)}").join(", ")
    }
    if c.conditions.length() > 0 {
      line = line + " if " + c.conditions.map(@expr.to_text).join(", ")
    }
    if c.used.length() > 0 {
      line = line + " using " + c.used.map(@expr.to_text).join(", ")
    }
    if c.suggest.length() > 0 {
      line = line + " holds if " + c.suggest.map(@expr.to_text).join(", ")
    }
    lines.push(line + "]")
  }
  lines.join("\n")
}

///|
test "smoke" {
  inspect(run("2x + 3x\nexpand((x+1)^2)"), content=(
    #|5*x
    #|x^2 + 2*x + 1
  ))
}

///|
test "language" {
  inspect(
    run(
      #|f(x) = x^2 + 1
      #|f(3)
      #|g := x -> sin(x)^2
      #|g(pi/4)
      #|expand((a+b)^3)
      #|factor(x^4 - 1)
      #|diff(x^3 sin(x), x)
      #|integrate(1/(1+x^2), x)
      #|integrate(x e^x, x, 0, 1)
      #|limit(sin(x)/x, x, 0)
      #|series(exp(x), x, 0, 5)
      #|solve(x^2 - 5x + 6 = 0, x)
      #|solve([x + y = 3, x - y = 1], [x, y])
      #|M = [[1, 2], [3, 4]]
      #|det(M)
      #|inv(M)
      #|M * M
      #|M^2
      #|M'
      #|eigenvals(M)
      #|sum(k^2, k, 1, n)
      #|sum(1/k^2, k, 1, oo)
      #|N(pi)
      #|1.5 + 1/2
      #|10!
      #|fib(n) = if(n < 2, n, fib(n-1) + fib(n-2))
      #|fib(15)
      #|seq(k^2, k, 1, 5)
      #|map(x -> 2x, [1, 2, 3])
      #|[1,2,3][2]
      #|subs(x^2 + y, x = 3)
      #|x == 3
      #|3 < 4
      #|gcd(12, 18)
      #|isprime(2^61 - 1)
      #|plot(sin(x), x, -pi, pi)
      #|nsolve(cos(x) = x, x, 1)
      #|roots(x^3 - 2x - 5)
      #|latex(sqrt(x)/2)
      #|re((1+2I)*(3-I))
      ,
    ),
    content=(
      #|f(x) := x^2 + 1
      #|10
      #|g := x -> sin(x)^2
      #|1/2
      #|a^3 + b^3 + 3*a^2*b + 3*a*b^2
      #|(x - 1)*(x + 1)*(x^2 + 1)
      #|x^3*cos(x) + 3*x^2*sin(x)
      #|atan(x)
      #|1
      #|1
      #|1 + x + x^2/2 + x^3/6 + x^4/24 + O(x^5)
      #|[2, 3]
      #|[[x = 2, y = 1]]
      #|M := [[1, 2], [3, 4]]
      #|-2
      #|[[-2, 1], [3/2, -1/2]]
      #|[[7, 10], [15, 22]]
      #|[[7, 10], [15, 22]]
      #|[[1, 3], [2, 4]]
      #|[5/2 - sqrt(33)/2, sqrt(33)/2 + 5/2]
      #|n*(n + 1)*(2*n + 1)/6
      #|pi^2/6
      #|3.14159265358979
      #|2.0
      #|3628800
      #|fib(n) := if(n < 2, n, fib(n - 2) + fib(n - 1))
      #|610
      #|[1, 4, 9, 16, 25]
      #|[2, 4, 6]
      #|2
      #|y + 9
      #|x = 3
      #|true
      #|6
      #|true
      #|Plot([sin(x)], x, -pi, pi)
      #|0.739085133215161
      #|[2.09455148154233, -1.04727574077116 - 1.13593988908893*I, -1.04727574077116 + 1.13593988908893*I]
      #|\frac{\sqrt{x}}{2}
      #|5





    ),
  )
}

///|
test "complex analysis" {
  inspect(
    run(
      #|(1 + 2I)*(3 - I)
      #|sqrt(-4)
      #|(-1)^(1/3)
      #|re(exp(I pi/3))
      #|abs(1 + I)
      #|residue(cot(z), z, 0)
      #|residues(1/(z^4 + 1), z, 0, 2)
      #|contour_integral(exp(z)/z^3, z, 0, 1)
      #|is_analytic(abs(z)^2, z)
    ),
    content=(
      #|5 + 5*I
      #|2*I
      #|1/2 + sqrt(3)*I/2
      #|1/2
      #|sqrt(2)
      #|1
      #|[[sqrt(2)*(1 + I)/2, -sqrt(2)*(1 + I)/8], [sqrt(2)*(-1 + I)/2, -sqrt(2)*(-1 + I)/8], [-sqrt(2)*(1 + I)/2, sqrt(2)*(1 + I)/8], [-sqrt(2)*(-1 + I)/2, sqrt(2)*(-1 + I)/8]]
      #|I*pi
      #|false

    ),
  )
}

///|
test "linear algebra" {
  inspect(
    run(
      #|A = [[2, 1], [1, 2]]
      #|A[2, 1]
      #|qr(A)
      #|expm(A)
      #|minpoly(A, x)
      #|jordan([[3, 1, 0], [0, 3, 0], [0, 0, 3]])
      #|linsolve([[1, 1, 1]], [1])
      #|pinv([[1], [1]])
      #|diag(diagonalize(A)[2])
    ),
    content=(
      #|A := [[2, 1], [1, 2]]
      #|1
      #|[[[2*sqrt(5)/5, -sqrt(5)/5], [sqrt(5)/5, 2*sqrt(5)/5]], [[sqrt(5), 4*sqrt(5)/5], [0, 3*sqrt(5)/5]]]
      #|[[e/2 + exp(3)/2, -e/2 + exp(3)/2], [-e/2 + exp(3)/2, e/2 + exp(3)/2]]
      #|x^2 - 4*x + 3
      #|[[3, 1, 0], [0, 3, 0], [0, 0, 3]]
      #|[-t1 - t2 + 1, t1, t2]
      #|[[1/2, 1/2]]
      #|[3, 1]
    ),
  )
}

///|
test "number theory" {
  inspect(
    run(
      #|primepi(10^7)
      #|prime(100)
      #|totient(10^12)
      #|crt([3, 5], [4, 6])
      #|discrete_log(2, 3, 11)
      #|lucas(10)
      #|digits(255, 16)
      #|primorial(10)
      #|iroot(10^30, 3)
    ),
    content=(
      #|664579
      #|541
      #|400000000000
      #|11
      #|8
      #|123
      #|[15, 15]
      #|210
      #|10000000000

    ),
  )
}

///|
test "blocks and pipes" {
  inspect(
    run(
      #|f(x) = {
      #|  a = x^2
      #|  b = a + 1
      #|  a b
      #|}
      #|f(3)
      #|n = 5
      #|m = { n = n + 1; 2n }
      #|n
      #|h(n) = { go(k, acc) = if(k == 0, acc, go(k - 1, k acc)); go(n, 1) }
      #|h(10)
      #|x^2 - 1 |> factor
      #|[1, 2, 3] |> map(t -> t^2) |> sum
      #|x^3 |> diff(_, x)
      #|range(10).select(isprime).sum
      #|p = range(4)
      #|  |> map(t -> 2t)
      #|  .reverse
      #|2.5.floor
    ),
    content=(
      #|f(x) := x^2*(x^2 + 1)
      #|90
      #|n := 5
      #|m := 12
      #|5
      #|h(n) := go(n, 1)
      #|3628800
      #|(x - 1)*(x + 1)
      #|14
      #|3*x^2
      #|17
      #|p := [8, 6, 4, 2]
      #|2
    ),
  )
  let s = @lang.analyze("y = { a = 2; a b }") catch { _ => ([], []) }
  inspect(s, content="([y], [b])")
}

///|
test "statements and comprehensions" {
  inspect(
    run(
      #|[k^2 for k in 1..4 if k != 2]
      #|{mod(k, 3) for k in 1..10}
      #|s = 0
      #|for k in 1..10 { s += k }
      #|s
      #|f(n) = {
      #|  t = 0
      #|  for k in 1..n {
      #|    if k > 4 { break }
      #|    t += k
      #|  }
      #|  t
      #|}
      #|f(100)
      #|g(n) = { while n > 10 { n = n/2 }; return n }
      #|g(100)
      #|[a, b] = [1, 2]
      #|xs = [1, 2, 3]
      #|xs[1] = a + b
      #|3 in xs
    ),
    content=(
      #|[1, 9, 16]
      #|[0, 1, 2]
      #|s := 0
      #|
      #|55
      #|f(n) := (defined)
      #|10
      #|g(n) := (defined)
      #|25/4
      #|[1, 2]
      #|xs := [1, 2, 3]
      #|xs := [3, 2, 3]
      #|true
    ),
  )
  let (defs, _) = @lang.analyze("for k in 1..3 { total = k }") catch {
    _ => ([], [])
  }
  inspect(defs, content="[total]")
}

///|
test "generators and appends" {
  inspect(
    run(
      #|nat() = { n = 1; while true { yield n; n += 1 } }
      #|take(nat() |> select(isprime), 5)
      #|up(n) = { for k in 1..n { yield k } }
      #|sum(up(10))
      #|f(n) = { xs = []; for k in up(n) { append(xs, k^2) }; xs }
      #|f(4)
      #|xs = [1]; ys = xs
      #|append(xs, 2)
      #|ys
    ),
    content=(
      #|nat() := (defined)
      #|[2, 3, 5, 7, 11]
      #|up(n) := (defined)
      #|55
      #|f(n) := (defined)
      #|[1, 4, 9, 16]
      #|xs := [1]
      #|ys := [1]
      #|xs := [1, 2]
      #|[1]
    ),
  )
}
