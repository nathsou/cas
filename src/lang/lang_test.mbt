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
      }
    }
  } catch {
    @lang.LangError(msg, l, c) => out.push("syntax error \{l}:\{c}: \{msg}")
    @lang.EvalError(msg) => out.push("error: \{msg}")
    e => out.push("other: \{e}")
  }
  out.join("\n")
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
      #|g := Lambda([x], sin(x)^2)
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
      #|[-sqrt(33)/2 + 5/2, sqrt(33)/2 + 5/2]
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
