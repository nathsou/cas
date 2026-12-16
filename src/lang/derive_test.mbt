///|
test "derive: polynomial steps" {
  inspect(
    run(
      (
        #|derive (x + 1)^2 - (x - 1)^2
        #|  = (x^2 + 2x + 1) - (x^2 - 2x + 1)    by expand
        #|  = 4x
        #|  = 4x + 1
      ),
    ),
    content=(
      #|derive -(x - 1)^2 + (x + 1)^2
      #|  = 4*x  [proved expand]
      #|  = 4*x  [proved algebra]
      #|  = 4*x + 1  [wrong numeric at x = 0]
    ),
  )
}

///|
test "derive: integral by parts" {
  inspect(
    run(
      (
        #|goal integrate(x*exp(x), x) = (x - 1)*exp(x)
        #|derive integrate(x*exp(x), x)
        #|  = x*exp(x) - integrate(exp(x), x)    by parts(u = x)
        #|  = x*exp(x) - exp(x)
        #|  = (x - 1)*exp(x)                     by factor
      ),
    ),
    content=(
      #|goal #0
      #|derive Integral(x*exp(x), x)
      #|  = x*exp(x) - Integral(exp(x), x)  [proved by parts · d/dx]
      #|  = x*exp(x) - exp(x)  [proved d/dx, up to a constant]
      #|  = exp(x)*(x - 1)  [proved factor]
      #|goal #0: reached
    ),
  )
}

///|
test "derive: assumptions" {
  inspect(
    run(
      (
        #|derive sqrt(x^2)
        #|  = x
        #|assume x >= 0
        #|derive sqrt(x^2)
        #|  = x
      ),
    ),
    content=(
      #|derive sqrt(x^2)
      #|  = x  [wrong numeric at x = -1 holds if x >= 0]
      #|assume x >= 0
      #|derive sqrt(x^2)
      #|  = x  [proved using assumptions using x >= 0]
    ),
  )
}

///|
test "derive: trig goal and gap" {
  inspect(
    run(
      (
        #|goal sin(3x) = 3sin(x) - 4sin(x)^3
        #|derive sin(3x)
        #|  = sin(2x)cos(x) + cos(2x)sin(x)     by expand_trig
      ),
    ),
    content=(
      #|goal #0
      #|derive sin(3*x)
      #|  = cos(2*x)*sin(x) + cos(x)*sin(2*x)  [proved expand_trig]
      #|goal #0: open gap 0
    ),
  )
}

///|
test "derive: side conditions" {
  inspect(
    run(
      (
        #|derive (x^2 - 1)/(x - 1)
        #|  = x + 1
      ),
    ),
    content=(
      #|derive (x^2 - 1)/(x - 1)
      #|  = x + 1  [proved algebra if x - 1 != 0]
    ),
  )
}

///|
test "derive: inequalities and equations" {
  inspect(
    run(
      (
        #|derive x^2 + 1
        #|  >= 2x
        #|derive x^2 - 3x + 2 = 0
        #|  <=> (x - 1)(x - 2) = 0
        #|  <=> x = 1 or x = 2
        #|  <=> x = 1
      ),
    ),
    content=(
      #|derive x^2 + 1
      #|  >= 2*x  [proved sign]
      #|derive x^2 - 3*x + 2 = 0
      #|  <=> (x - 2)*(x - 1) = 0  [proved algebra]
      #|  <=> or(x = 1, x = 2)  [proved algebra]
      #|  <=> x = 1  [wrong solutions at x = 2]
    ),
  )
}

///|
test "derive: named result cited later" {
  inspect(
    run(
      (
        #|r = derive sin(x)^2 + cos(x)^2
        #|  = 1
        #|derive 3sin(x)^2 + 3cos(x)^2
        #|  = 3(sin(x)^2 + cos(x)^2)
        #|  = 3 by r
      ),
    ),
    content=(
      #|derive cos(x)^2 + sin(x)^2
      #|  = 1  [proved trigsimp]
      #|derive 3*cos(x)^2 + 3*sin(x)^2
      #|  = 3*cos(x)^2 + 3*sin(x)^2  [proved algebra]
      #|  = 3  [proved by r]
    ),
  )
}

///|
test "derive: logs need positivity" {
  inspect(
    run(
      (
        #|derive log(a*b)
        #|  = log(a) + log(b)
        #|assume a > 0, b > 0
        #|derive log(a*b)
        #|  = log(a) + log(b)
      ),
    ),
    content=(
      #|derive log(a*b)
      #|  = log(a) + log(b)  [plausible numeric 8 points if a > 0]
      #|assume a > 0, b > 0
      #|derive log(a*b)
      #|  = log(a) + log(b)  [proved using assumptions using a > 0, b > 0]
    ),
  )
}

///|
test "derive: definite integral and sums" {
  inspect(
    run(
      (
        #|derive integrate(x^2, x, 0, 1)
        #|  = 1/3
        #|derive sum(k, k, 1, n)
        #|  = n*(n + 1)/2
        #|derive sum(k, k, 1, n)
        #|  = n^2/2
        #|assume n in Integers
        #|derive cos(n*pi)
        #|  = (-1)^n
      ),
    ),
    content=(
      #|derive Integral(x^2, x, 0, 1)
      #|  = 1/3  [proved antiderivative · algebra]
      #|derive Sum(k, k, 1, n)
      #|  = n*(n + 1)/2  [proved telescoping]
      #|derive Sum(k, k, 1, n)
      #|  = n^2/2  [wrong telescoping · numeric at n = 1]
      #|assume member(n, Integers)
      #|derive cos(pi*n)
      #|  = (-1)^n  [proved using assumptions using member(n, Integers)]

    ),
  )
}

///|
/// False steps, common slips among them: none may be proved. Some are
/// true under a condition, which may show as plausible with it, never as
/// proved.
test "derive: false steps are never proved" {
  let corpus = [
    "derive (a + b)^2 = a^2 + b^2", "derive sqrt(a + b) = sqrt(a) + sqrt(b)",
    "derive sqrt(x^2) = x", "derive (x^2)^(1/2) = x", "derive (x^3)^(1/3) = x",
    "derive log(a + b) = log(a)*log(b)", "derive log(a*b) = log(a)*log(b)",
    "derive exp(a + b) = exp(a) + exp(b)", "derive sin(2x) = 2 sin(x)",
    "derive sin(x + y) = sin(x) + sin(y)", "derive cos(x)^2 - sin(x)^2 = 1",
    "derive 1/(a + b) = 1/a + 1/b", "derive (a + b)/(a + c) = b/c",
    "derive x^(1/3) = -(-x)^(1/3)", "derive (-8)^(1/3) = -2",
    "derive sin(a) = sin(b)", "derive x - y = x + y", "derive a*b = b*a + 1",
    "derive asin(sin(x)) = x", "derive atan(tan(x)) = x", "derive exp(log(x)) = x + 0*log(x) + 1",
    "derive abs(x + y) = abs(x) + abs(y)", "derive (x*y)^(1/2) = x^(1/2) + y^(1/2)",
    "derive diff(x^3, x) = 3x^3", "derive diff(sin(x)*cos(x), x) = cos(x)*(-sin(x))",
    "derive integrate(x^2, x) = x^3", "derive integrate(1/x, x) = 1/x^2",
    "derive integrate(x*e^x, x) = x*e^x", "derive integrate(x^2, x, 0, 1) = 1/2",
    "derive sum(k, k, 1, n) = n^2/2", "derive sum(2^k, k, 0, n) = 2^n - 1",
    "derive sum(1/(k*(k + 1)), k, 1, n) = 1", "derive cos(n*pi) = 1",
    "derive x^2 + 1 >= 2x + 1", "derive x^2 >= x", "derive sin(x) <= x",
    "derive 2x + 3 = 7 <=> x = 3", "derive x^2 = 4 <=> x = 2",
    "derive x^2 = 2x <=> x = 2", "derive (x - 1)*(x + 1) = 0 <=> x = 1",
  ]
  let bad : Array[String] = []
  for src in corpus {
    let out = run(src)
    if out.contains("[proved") {
      bad.push(out)
    }
  }
  inspect(bad.length(), content="0")
  if bad.length() > 0 {
    println(bad.join("\n"))
  }
}

///|
test "derive: several variables and principal roots" {
  inspect(
    run(
      (
        #|derive sin(a) = sin(b)
        #|derive x^(1/3) = -(-x)^(1/3)
        #|derive cos(n*pi) = (-1)^n
      ),
    ),
    content=(
      #|derive sin(a)
      #|  = sin(b)  [wrong numeric at a = 0, b = 2]
      #|derive x^(1/3)
      #|  = -(-x)^(1/3)  [unknown numeric 1 points]
      #|derive cos(pi*n)
      #|  = (-1)^n  [plausible numeric 6 points if member(n, Integers)]

    ),
  )
}

///|
test "derive: substitution there and back, a sum the CAS cannot do" {
  inspect(
    run(
      (
        #|derive int(2x cos(x^2), x)
        #|  = int(cos(u), u)   by subs(u = x^2)
        #|  = sin(u)
        #|  = sin(x^2)   by subs(u = x^2)
        #|derive sum(1/(k*(k + 1)), k, 1, n)
        #|  = 1 - 1/(n + 1)
      ),
    ),
    content=(
      #|derive Integral(2*x*cos(x^2), x)
      #|  = Integral(cos(u), u)  [proved substitution u]
      #|  = sin(u)  [proved d/du, up to a constant]
      #|  = sin(x^2)  [proved substitution u]
      #|derive Sum(1/(k*(k + 1)), k, 1, n)
      #|  = 1 - 1/(n + 1)  [proved telescoping if n + 1 != 0]

    ),
  )
}

///|
test "derive: the quadratic formula by completing the square" {
  inspect(
    run(
      (
        #|derive x*(x - 2) = 0 <=> x - 2 = 0
        #|assume a != 0
        #|derive a x^2 + b x + c = 0
        #|  <=> x^2 + (b/a) x + c/a = 0
        #|  <=> (x + b/(2a))^2 = (b^2 - 4a c)/(4a^2)
        #|  <=> x + b/(2a) = sqrt(b^2 - 4a c)/(2a) or x + b/(2a) = -sqrt(b^2 - 4a c)/(2a)
        #|  <=> x = (-b + sqrt(b^2 - 4a c))/(2a) or x = (-b - sqrt(b^2 - 4a c))/(2a)
      ),
    ),
    content=(
      #|derive x*(x - 2) = 0
      #|  <=> x - 2 = 0  [wrong solutions at x = 0]
      #|assume a != 0
      #|derive a*x^2 + b*x + c = 0
      #|  <=> x^2 + b*x/a + c/a = 0  [proved nonzero factor using a != 0]
      #|  <=> (x + b/(2*a))^2 = (b^2 - 4*a*c)/(4*a^2)  [proved algebra]
      #|  <=> or(x + b/(2*a) = sqrt(b^2 - 4*a*c)/(2*a), x + b/(2*a) = -sqrt(b^2 - 4*a*c)/(2*a))  [proved algebra]
      #|  <=> or(x = (-b + sqrt(b^2 - 4*a*c))/(2*a), x = (-b - sqrt(b^2 - 4*a*c))/(2*a))  [proved algebra]

    ),
  )
}

///|
test "derive: the roots from their sum and product" {
  inspect(
    run(
      (
        #|assume a != 0
        #|s = x1 + x2 = -b/a
        #|p = x1 x2 = c/a
        #|derive (x1 - x2)^2
        #|  = (x1 + x2)^2 - 4 x1 x2
        #|  = (-b/a)^2 - 4 x1 x2   by s
        #|  = (-b/a)^2 - 4 c/a   by p
        #|  = (b^2 - 4a c)/a^2
        #|d = x1 - x2 = sqrt(b^2 - 4a c)/a
        #|derive x1
        #|  = ((x1 + x2) + (x1 - x2))/2
        #|  = (-b/a + (x1 - x2))/2   by s
        #|  = (-b/a + sqrt(b^2 - 4a c)/a)/2   by d
        #|  = (-b + sqrt(b^2 - 4a c))/(2a)
        #|derive x1 = b/a - x2   by s
      ),
    ),
    content=(
      #|assume a != 0
      #|s := x1 + x2 = -b/a
      #|p := x1*x2 = c/a
      #|derive (x1 - x2)^2
      #|  = -4*x1*x2 + (x1 + x2)^2  [proved algebra]
      #|  = -4*x1*x2 + b^2/a^2  [proved by s using a != 0]
      #|  = b^2/a^2 - 4*c/a  [proved by p]
      #|  = (b^2 - 4*a*c)/a^2  [proved algebra]
      #|d := x1 - x2 = sqrt(b^2 - 4*a*c)/a
      #|derive x1
      #|  = x1  [proved algebra]
      #|  = x1/2 - x2/2 - b/(2*a)  [proved by s using a != 0]
      #|  = -b/(2*a) + sqrt(b^2 - 4*a*c)/(2*a)  [proved by d]
      #|  = (-b + sqrt(b^2 - 4*a*c))/(2*a)  [proved algebra]
      #|derive x1
      #|  = -x2 + b/a  [wrong numeric at a = 1, b = 2, x1 = 3, x2 = 3/2 using a != 0]

    ),
  )
}
