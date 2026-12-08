# Programming

A program is a sequence of statements, one per line or separated by `;`. A statement ending with `;` is evaluated without showing its result, and `#` starts a comment.

- `x = e` assigns the value of *e* to the variable *x*. Variables can be redefined, and `clear(x)` makes *x* a symbol again.
- `f(x, y) = e` defines a function. Its body is evaluated at each call, with the arguments in place of the parameters; functions are **compiled** on definition, so loops and recursion run fast.
- `t -> e` (or `(a, b) -> e`) is an anonymous function, a **lambda**, for `map`, `select`, `fold`, `nest` and `while`.
- `if(c, a, b)` chooses; recursion and `while` repeat. A call that is the last thing a function does (a **tail call**) runs in a loop, so tail recursion has no depth limit.

With recursion or `while`, the language is Turing complete. Loops are limited to a million steps by default, so that a mistake ends with an error rather than a hang: `maxsteps` changes the limit.

```
> fact(n) = if(n == 0, 1, n fact(n - 1))
fact(n) = if(n = 0, 1, n*fact(n - 1))
> fact(20)
2432902008176640000
> nestlist(t -> if(mod(t, 2) == 0, t/2, 3t + 1), 6, 8)
[6, 3, 10, 5, 16, 8, 4, 2, 1]
```

## latex

`latex(e)` gives the LaTeX source of the expression *e*, as a string.

### Details
- The output uses standard LaTeX: `\frac`, `\sqrt`, `\left( \right)`, `\sin`, `\pi`, matrices as `bmatrix`, and the unevaluated forms `Integral`, `Sum` and `Derivative` as $\int$, $\sum$ and $\frac{d}{dx}$.
- *e* is evaluated first; use the inert forms (`Integral`, `Sum`) to typeset an integral or sum without computing it.
- `tex` is an alias.

### Examples
#### Basic examples
```
> latex(x^2/2)
\frac{{x}^{2}}{2}
```
#### Scope
Functions and constants:
```
> latex(sqrt(x) + sin(x)^2)
\sin^{2}\left(x\right) + \sqrt{x}
> latex(exp(x) + pi I)
{e}^{x} + i \pi
```
Matrices:
```
> latex([[1, 2], [3, 4]])
\begin{bmatrix}1 & 2 \\ 3 & 4\end{bmatrix}
```
Equations:
```
> latex(x = 1/2)
x = \frac{1}{2}
```
Integrals and sums that stay unevaluated:
```
> latex(integrate(f(x), x))
\int f\left(x\right)\,dx
> latex(Integral(f(x), x, 0, 1))
\int _{0}^{1} f\left(x\right)\,dx
> latex(Sum(k^2, k, 1, n))
\sum _{k = 1}^{n} {k}^{2}
```
#### Applications
Typeset a result:
```
> latex(integrate(1/(x^2 + 1), x))
\arctan\left(x\right)
> latex(series(exp(x), x, 0, 4))
1 + x + \frac{{x}^{2}}{2} + \frac{{x}^{3}}{6} + O\left({x}^{4}\right)
```

### See also
text

## text

`text(e)` gives the plain-text form of *e*, as a string.

### Details
- The plain-text form is the one shown as output in the REPL, and it can be read back as input.
- `string` is an alias.

### Examples
#### Basic examples
```
> text(x^2/2)
x^2/2
```
#### Scope
```
> text(series(exp(x), x, 0, 3))
1 + x + x^2/2 + O(x^3)
> length(text(2^1000))
302
```
#### Possible issues
A string is not an expression: arithmetic on it is undefined:
```
> text(x^2/2) + 1
nan
```

### See also
latex

## if

`if(c, a, b)` gives *a* if the condition *c* is true, and *b* if it is false.

`if(c, a)` gives *a* if *c* is true, and nothing otherwise.

### Details
- Only the chosen branch is evaluated, so `if` can guard a recursion or an error.
- The condition can be `true`/`false`, a comparison (`<`, `<=`, `>`, `>=`, `!=`), an equation (`==` or `=`), or a combination with `and`, `or` and `not`. An equation is true when the difference of its two sides simplifies to 0. A number counts as true when it is nonzero.
- A condition that cannot be decided, because it depends on a symbol, gives an error.
- A call to the function being defined in the last position of a branch is a tail call: it runs in a loop.

### Examples
#### Basic examples
```
> if(3 > 2, "yes", "no")
yes
> if(2 > 3, 1)
```
#### Scope
Equations are decided by simplification:
```
> if(sin(pi/6) == 1/2, "exact", "no")
exact
> if(sqrt(8) == 2sqrt(2), 1, 0)
1
```
Only one branch is evaluated:
```
> if(true, 1, 1/0)
1
```
Piecewise functions:
```
> h(t) = if(t < 0, -t, t^2)
h(t) = if(t < 0, -t, t^2)
> map(h, [-2, -1, 0, 1, 2])
[2, 1, 0, 1, 4]
```
#### Applications
Recursion:
```
> fib(n) = if(n < 2, n, fib(n - 1) + fib(n - 2))
fib(n) = if(n < 2, n, fib(n - 2) + fib(n - 1))
> map(fib, range(15))
[1, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610]
```
Tail recursion runs in a loop, without depth limit:
```
> count(n, acc) = if(n == 0, acc, count(n - 1, acc + 1))
count(n, acc) = if(n = 0, acc, count(n - 1, acc + 1))
> count(100000, 0)
100000
```
Euclid's algorithm:
```
> g(a, b) = if(b == 0, a, g(b, mod(a, b)))
g(a, b) = if(b = 0, a, g(b, mod(a, b)))
> g(1071, 462)
21
```
#### Possible issues
Conditions on symbols cannot be decided:
```
> if(x > 2, 1, 0)
Error: if: cannot decide the condition x > 2
```
So a function defined with `if` cannot be plotted with `plot`, which evaluates its argument with a symbolic *x*. Plot its values at points instead:
```
> h(t) = if(t < 0, -t, t^2)
h(t) = if(t < 0, -t, t^2)
> plot(h(x), x, -2, 2)
Error: if: cannot decide the condition x < 0
> listplot(seq([t, h(t)], t, -2, 2, 1/20))
(plot of points)
```

### See also
and, or, not, while, select

## and

`and(c1, c2, …)` is true when every condition $c_i$ is true.

`c1 and c2` is the same as `and(c1, c2)`.

### Details
- The conditions are evaluated from left to right, and evaluation stops at the first false one.
- In the infix forms, `not` binds tighter than `and`, which binds tighter than `or`, and all three bind looser than comparisons: `x > 0 and not x == 2 or x < -5` is `or(and(x > 0, not(x == 2)), x < -5)`.
- Conditions that cannot be decided are kept: `and(x > 0, 1 > 0)` gives `x > 0`, and the result is false as soon as one condition is false.

### Examples
#### Basic examples
```
> and(3 > 2, 2 > 1)
true
> and(3 > 2, 1 > 2)
false
```
The infix form:
```
> x = 3
x = 3
> x > 1 and x < 5
true
```
#### Scope
Undecided conditions:
```
> and(x > 0, 1 > 0)
x > 0
> and(x > 0, 1 < 0)
false
```
#### Applications
Twin primes:
```
> select(n -> isprime(n) and isprime(n + 2), range(100))
[3, 5, 11, 17, 29, 41, 59, 71]
```
Carmichael numbers: composite *n* with $\lambda(n) \mid n - 1$:
```
> select(n -> not isprime(n) and mod(n - 1, carmichael(n)) == 0, range(3, 3000, 2))
[561, 1105, 1729, 2465, 2821]
```

### See also
or, not, if, select

## or

`or(c1, c2, …)` is true when some condition $c_i$ is true.

`c1 or c2` is the same as `or(c1, c2)`.

### Details
- Evaluated from left to right, stopping at the first true condition. Undecided conditions are kept, as for `and`.
- `or` binds looser than `and`: `a or b and c` is `or(a, and(b, c))`.

### Examples
#### Basic examples
```
> or(1 > 2, 2 > 1)
true
> or(1 > 2, 3 > 4)
false
```
#### Scope
```
> or(x > 0, true)
true
> or(x > 0, 1 < 0)
x > 0
```
#### Applications
Numbers divisible by 3 or 5, as in Project Euler's first problem:
```
> total(select(n -> mod(n, 3) == 0 or mod(n, 5) == 0, range(999)))
233168
```

### See also
and, not, if

## not

`not(c)` is true when the condition *c* is false, and false when it is true.

`not c` is the same as `not(c)`.

### Details
- A condition that cannot be decided stays as `not(c)`.
- `not` binds looser than comparisons, so `not x > 1` is `not(x > 1)`, and tighter than `and` and `or`.

### Examples
#### Basic examples
```
> not(2 > 3)
true
> not(true)
false
```
#### Scope
```
> not(x > 0)
not(x > 0)
```
#### Applications
The composite numbers below 30:
```
> select(n -> not isprime(n), range(2, 30))
[4, 6, 8, 9, 10, 12, 14, 15, 16, 18, 20, 21, 22, 24, 25, 26, 27, 28, 30]
```

### See also
and, or, if

## nest

`nest(f, x, n)` applies the function *f* to *x*, *n* times: $f(f(\ldots f(x)\ldots))$.

### Details
- *f* can be a lambda, a builtin or a function you defined. `nest(f, x, 0)` is *x*.
- `nestlist` gives all the intermediate values; `while` repeats until a condition fails.

### Examples
#### Basic examples
```
> nest(t -> t^2 + 1, x, 2)
(x^2 + 1)^2 + 1
```
#### Scope
Builtins:
```
> nest(sin, x, 3)
sin(sin(sin(x)))
```
Exact iteration:
```
> nest(t -> t/2, 1, 10)
1/1024
```
#### Applications
Newton's method for $\sqrt 2$, exactly (the number of correct digits doubles at each step):
```
> nest(t -> (t + 2/t)/2, 1, 4)
665857/470832
> N(nest(t -> (t + 2/t)/2, 1, 4) - sqrt(2))
1.59472435257158e-12
```
The golden ratio as the fixed point of $1 + 1/t$:
```
> nest(t -> 1 + 1/t, 1, 10)
144/89
> N((1 + sqrt(5))/2)
1.6180339887499
```

### See also
nestlist, while, fold

## nestlist

`nestlist(f, x, n)` gives the list $[x, f(x), f(f(x)), \ldots]$ of *x* and the results of applying *f* to it 1 to *n* times.

### Details
- The list has $n + 1$ elements; the last is `nest(f, x, n)`.

### Examples
#### Basic examples
```
> nestlist(t -> (t + 2/t)/2, 1, 3)
[1, 3/2, 17/12, 577/408]
```
#### Scope
Floats:
```
> nestlist(sqrt, 2.0, 4)
[2.0, 1.4142135623731, 1.18920711500272, 1.09050773266526, 1.04427378242741]
```
#### Applications
The logistic map in its chaotic regime:
```
> nestlist(t -> 4 t (1 - t), 0.3, 5)
[0.3, 0.84, 0.5376, 0.99434496, 0.0224922420903938, 0.0879453645445638]
```
A Collatz sequence:
```
> nestlist(t -> if(mod(t, 2) == 0, t/2, 3t + 1), 7, 16)
[7, 22, 11, 34, 17, 52, 26, 13, 40, 20, 10, 5, 16, 8, 4, 2, 1]
```

### See also
nest, foldlist, listplot

## while

`while(test, f, x)` applies *f* to *x* repeatedly, as long as `test` is true for the current value, and gives the final value.

`while(test, f, x, max)` stops with an error after *max* steps.

### Details
- `test` and *f* are functions of one argument. If `test(x)` is false at the start, *x* is returned unchanged.
- The number of steps is limited by `maxsteps()` (a million by default) unless *max* is given; `oo` removes the limit.
- `nestwhile` is an alias.

### Examples
#### Basic examples
```
> while(t -> t > 1, t -> t/2, 100)
25/32
```
#### Scope
The smallest integer whose square exceeds 1000:
```
> while(t -> t^2 <= 1000, t -> t + 1, 1)
32
```
A step limit:
```
> while(t -> true, t -> t + 1, 0, 1000)
Error: while: still running after 1000 steps; give a larger limit as a fourth argument, or call maxsteps(oo) for none
```
#### Applications
The number of steps of a Collatz sequence, counting with a pair:
```
> while(p -> p[1] != 1, p -> [if(mod(p[1], 2) == 0, p[1]/2, 3p[1] + 1), p[2] + 1], [27, 0])
[1, 111]
```
The first Fibonacci number with 100 digits:
```
> while(k -> fibonacci(k) < 10^99, k -> k + 1, 1)
476
```

### See also
nest, nestlist, maxsteps, if

## maxsteps

`maxsteps(n)` sets the largest number of steps a loop may take, and returns it.

`maxsteps()` gives the current limit.

### Details
- Loops are `while` and recursion through tail calls. The default limit is a million steps.
- `maxsteps(oo)` removes the limit. In the notebook, **Stop** interrupts any computation.
- Recursion that is not a tail call is limited by the stack instead: it stops with "recursion too deep" after about 500 to 800 levels.

### Examples
#### Basic examples
```
> maxsteps()
1000000
> maxsteps(10)
10
```
#### Scope
```
> maxsteps(100)
100
> while(t -> true, t -> t + 1, 0)
Error: while: still running after 100 steps; give a larger limit as a fourth argument, or call maxsteps(oo) for none
```

### See also
while, if

## clear

`clear(x, …)` forgets the values of variables and the definitions of functions, which become symbols again.

### Details
- Clearing a name that has no value does nothing.
- `unset` is an alias.

### Examples
#### Basic examples
```
> x = 3
x = 3
> x^2
9
> clear(x)
cleared x
> x^2
x^2
```
#### Scope
Functions:
```
> f(t) = t + 1
f(t) = t + 1
> clear(f)
cleared f
> f(2)
f(2)
```

### See also
help

## help

`help(name)` describes the builtin function *name*: its arguments with their types, a description and an example.

`help()` lists the functions by topic.

### Details
- In the REPL, `?name` shows the same, and in the notebook clicking a function name or pressing F1 opens its reference page.

### Examples
#### Basic examples
```
> help(nest)
nest(f: function, x: expr, n: integer)
Apply f to x n times.
Arguments:
  f: function
  x: expr
  n: integer
Types:
  function — A lambda such as t -> t^2, or the name of a function.
  expr — Any expression, such as x^2 + sin(x).
  integer — A whole number, such as 12 or -3.
Example: nest(t -> t^2 + 1, x, 2)
```

### See also
clear
