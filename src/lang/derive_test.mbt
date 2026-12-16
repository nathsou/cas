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
      #|  = n*(n + 1)/2  [proved telescoping · algebra]
      #|derive Sum(k, k, 1, n)
      #|  = n^2/2  [wrong telescoping · numeric at n = 1]
      #|assume member(n, Integers)
      #|derive cos(pi*n)
      #|  = (-1)^n  [proved using assumptions using member(n, Integers)]
    ),
  )
}
