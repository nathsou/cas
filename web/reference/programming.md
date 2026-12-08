# Programming

A program is a sequence of statements, one per line or separated by `;`. A statement ending with `;` is evaluated without showing its result, and `#` starts a comment.

- `x = e` assigns the value of *e* to the variable *x*. Variables can be redefined, and `clear(x)` makes *x* a symbol again.
- `f(x, y) = e` defines a function. Its body is evaluated at each call, with the arguments in place of the parameters; functions are **compiled** on definition, so loops and recursion run fast.
- `t -> e` (or `(a, b) -> e`) is an anonymous function, a **lambda**, for `map`, `select`, `fold`, `nest` and `while`.
- `if(c, a, b)` chooses; recursion and `while` repeat. A call that is the last thing a function does (a **tail call**) runs in a loop, so tail recursion has no depth limit.
- `{ … }` is a **block**: statements on separate lines or separated by `;`, with variables and functions local to the block. Its value is that of its last statement.
- `if c { … } else { … }`, `for x in xs { … }` and `while c { … }` are the usual **statements**, with `break`, `continue` and `return`. `[e for x in xs if c]` is a **list comprehension**, and `{e for x in xs}` and `{a, b, c}` are **sets**.
- A function with `yield` in its body is a **generator**: calling it gives an **iterator**, whose values are made one at a time as a loop goes through them.
- `x |> f(a)` is a **pipe**: it is `f(x, a)`, so that steps read from left to right instead of from the inside out. `x.f(a)` is the same as a **method call**.

With recursion or `while`, the language is Turing complete. Loops are limited to a million steps by default, so that a mistake ends with an error rather than a hang: `maxsteps` changes the limit.

```
> fact(n) = if(n == 0, 1, n fact(n - 1))
fact(n) = if(n = 0, 1, n*fact(n - 1))
> fact(20)
2432902008176640000
> nestlist(t -> if(mod(t, 2) == 0, t/2, 3t + 1), 6, 8)
[6, 3, 10, 5, 16, 8, 4, 2, 1]
```

### Blocks

A function whose body is a block computes in steps, with local variables, as in most programming languages:
```
> f(x) = {
|   a = x^2
|   b = a + 1
|   a b
| }
f(x) = x^2*(x^2 + 1)
> f(3)
90
> f(t)
t^2*(t^2 + 1)
```
On one line, separate the statements with `;`:
```
> g(x) = { s = sin(x); c = cos(x); s^2 - c^2 }
g(x) = sin(x)^2 - cos(x)^2
> g(pi/3)
1/2
```
Assignments in a block do not change the variables outside it, and a variable can be reassigned inside it:
```
> n = 5
n = 5
> m = { n = n + 1; n = 2n; n }
m = 12
> [n, m]
[5, 12]
```
`name(params) = …` inside a block defines a local function. It can call itself, and a call in tail position runs in a loop:
```
> fact(n) = {
|   go(k, acc) = if(k == 0, acc, go(k - 1, k acc))
|   go(n, 1)
| }
fact(n) = go(n, 1)
> fact(25)
15511210043330985984000000
```
Blocks are expressions, so they can also be a branch of `if`, the body of a lambda, or the right side of an assignment:
```
> h(x) = if(x < 0, { y = -x; y^2 }, { sqrt(x) })
h(x) = if(x < 0, x^2, sqrt(x))
> [h(-3), h(4)]
[9, 2]
> map(t -> { u = t + 1; u^2 }, [1, 2, 3])
[4, 9, 16]
```

### Conditions

`if c { … } else { … }` runs one of its two bodies; `else if` chains further tests, and `else` may start the next line. Its value is that of the body it runs, so it can also be used as an expression:
```
> sign(x) = if x > 0 { 1 } else if x < 0 { -1 } else { 0 }
sign(x) = if(x > 0, 1, if(x < 0, -1, 0))
> [sign(-3), sign(0), sign(2)]
[-1, 0, 1]
> grade(s) = if s >= 90 { "A" } else if s >= 80 { "B" } else { "C" }
grade(s) = if(s >= 90, A, if(s >= 80, B, C))
> map(grade, [95, 85, 50])
[A, B, C]
```
The condition is anything that `if(c, a, b)` accepts, `and`, `or`, `not` and `x in xs` included. The function form `if(c, a, b)` remains.

### Loops

`for x in xs { … }` runs its body for each element of a list. `a..b` is the range of integers from *a* to *b*, as `range(a, b)`; a loop through a range counts without building the list. `while c { … }` runs its body as long as *c* is true:
```
> s = 0
s = 0
> for k in 1..100 { s += k }
> s
5050
> n = 27; steps = 0
steps = 0
> while n != 1 { n = if mod(n, 2) == 0 { n/2 } else { 3n + 1 }; steps += 1 }
> steps
111
```
The bodies of `if`, `for` and `while` are not blocks of their own: assignments in them change the variables around them, those of the enclosing block or function, or, at top level, the notebook's variables. The variable of a `for` at top level lasts only for the loop.

`break` leaves a loop, `continue` goes on to the next pass, and `return` leaves the function with a value:
```
> first_prime_above(n) = {
|   for k in n + 1..2n {
|     if isprime(k) { return k }
|   }
| }
first_prime_above(n) = (defined)
> first_prime_above(1000)
1009
> odd_sum(n) = {
|   s = 0
|   for k in 1..n {
|     if mod(k, 2) == 0 { continue }
|     if k > 9 { break }
|     s += k
|   }
|   s
| }
odd_sum(n) = (defined)
> odd_sum(100)
25
```
`for [a, b] in pairs` takes the elements of a list of pairs apart, as with `enumerate` and `zip`:
```
> for [k, p] in enumerate(primes(10)) { print(k, p) }
1 2
2 3
3 5
4 7
```
A `while` loop stops with an error after a million passes, as recursion does; `maxsteps` changes the limit.

### Assignments

`x += a`, `x -= a`, `x *= a` and `x /= a` update a variable, `xs[k] = v` replaces an element of a list (and `m[i, j] = v` an entry of a matrix), and `[a, b] = [c, d]` assigns several variables at once, all values being computed first:
```
> fib(n) = {
|   [a, b] = [0, 1]
|   for k in 1..n { [a, b] = [b, a + b] }
|   a
| }
fib(n) = (defined)
> fib(100)
354224848179261915075
> v = [1, 2, 3]
v = [1, 2, 3]
> v[2] *= 10
v = [1, 20, 3]
```
Inside a block or a function, `i` and `e` can be variables, as in `for i in 1..n`: they then hide the imaginary unit (still `I`) and Euler's number (still `E`).

### Comprehensions and sets

`[e for x in xs]` is the list of the values of *e* for each element of *xs*; `if c` keeps only the elements for which *c* is true, and several `for` make every combination:
```
> [k^2 for k in 1..10]
[1, 4, 9, 16, 25, 36, 49, 64, 81, 100]
> [p for p in 1..60 if isprime(p) and isprime(p + 2)]
[3, 5, 11, 17, 29, 41, 59]
> [[a, b] for a in 1..3 for b in a..3]
[[1, 1], [1, 2], [1, 3], [2, 2], [2, 3], [3, 3]]
> [[a, b, c] for c in 1..20 for b in 1..c for a in 1..b if a^2 + b^2 == c^2]
[[3, 4, 5], [6, 8, 10], [5, 12, 13], [9, 12, 15], [8, 15, 17], [12, 16, 20]]
```
Braces make a set, sorted and without repetitions, as the set functions give: `{a, b, c}`, or a set comprehension `{e for x in xs}`. `{}` is the empty set. (`{x}` alone is a block; write `{x,}` for a set of one element.) `x in xs` tests membership:
```
> {3, 1, 2, 3}
[1, 2, 3]
> {mod(k^2, 10) for k in 1..100}
[0, 1, 4, 5, 6, 9]
> union({1, 2}, {2, 3})
[1, 2, 3]
> 7 in {k^2 + 3 for k in 1..5}
true
```

### Output

`print` shows values as outputs of the cell, from inside a loop or a function:
```
> for n in 1..4 { print("n =", n, "and n! =", n!) }
n = 1 and n! = 1
n = 2 and n! = 2
n = 3 and n! = 6
n = 4 and n! = 24
```

### Iterators

A function whose body has `yield v` is a **generator**. Calling it does not run its body but gives an **iterator**: a value that stands for the values the body yields. A `for` loop, a comprehension or a function going through the iterator runs the body, and each `yield` hands its value to the loop right away, without building a list. `take(it, n)` gives the first *n* values and `first(it)` the first; the generator stops there, so an iterator can be infinite:
```
> naturals() = {
|   n = 1
|   while true { yield n; n += 1 }
| }
naturals() = (defined)
> naturals()
iterator(naturals())
> take(naturals(), 5)
[1, 2, 3, 4, 5]
> fibs() = {
|   [a, b] = [0, 1]
|   while true { yield a; [a, b] = [b, a + b] }
| }
fibs() = (defined)
> first(fibs() |> select(t -> t > 1000))
1597
```
A generator can go through another iterator, so that steps chain without building intermediate lists, and it can call itself:
```
> evens(it) = { for x in it { if mod(x, 2) == 0 { yield x } } }
evens(it) = (defined)
> take(evens(1..oo |> map(n -> n^2 + 1)), 5)
[2, 10, 26, 50, 82]
> ruler(n) = {
|   if n > 0 {
|     for x in ruler(n - 1) { yield x }
|     yield n
|     for x in ruler(n - 1) { yield x }
|   }
| }
ruler(n) = (defined)
> list(ruler(3))
[1, 2, 1, 3, 1, 2, 1]
```
`map`, `select`, `takewhile`, `drop` and `enumerate` on an iterator give another iterator, computed as it is gone through; `a..oo` counts from *a* without end. Other functions, such as `sum` or `length`, take the list of all the values, as `list(it)` gives it:
```
> 1..oo |> select(isprime) |> map(p -> p^2) |> take(5)
[4, 9, 25, 49, 121]
> 1..oo |> map(n -> n^2) |> takewhile(s -> s < 50) |> sum
140
> for k in 1..oo { if 2^k > 10^6 { print(k); break } }
20
```
The values are computed again each time the iterator is gone through. Going through an infinite iterator without stopping ends with an error after a million values, as a `while` loop does.

### Pipes and method calls

`x |> f` is `f(x)`, and `x |> f(a, b)` is `f(x, a, b)`: the value on the left becomes the first argument. A chain of pipes reads in the order the steps happen:
```
> x^4 - 1 |> factor
(x - 1)*(x + 1)*(x^2 + 1)
> sin(x)^2 |> diff(x) |> integrate(x, 0, pi/2)
1
> range(30) |> select(isprime) |> map(p -> p^2) |> sum
2397
```
`map`, `select`, `fold`, `any`, `all`, `nest` and `while` take their function first, but also accept the list or start value first, as a pipe gives it. Where the value should go elsewhere, write `_`, and the value goes there; `_` can appear in any expression:
```
> pi |> N(_, 40)
3.141592653589793238462643383279502884197
> x^3 |> diff(_, x) |> _ + 1
3*x^2 + 1
```
A lambda on the right of a pipe is applied to the value:
```
> 5 |> t -> t^2 |> t -> t + 1
26
```
`x.f(a)` is the same as `x |> f(a)`, and `x.f` as `x |> f`:
```
> [3, 1, 2].sort.reverse
[3, 2, 1]
> range(20).select(isprime).sum
77
```
After a pipe, a method call applies to the whole pipeline, as another pipe would:
```
> range(5) |> map(k -> k^2).sum
55
```
Otherwise a method call binds as tightly as an index, so `(x + 1)^3.expand` expands only the 3. Put the expression in parentheses, or use a pipe, whose left side is the whole expression:
```
> ((x + 1)^3).expand
x^3 + 3*x^2 + 3*x + 1
> (x + 1)^3 |> expand
x^3 + 3*x^2 + 3*x + 1
```
A line that starts with `|>` or `.f` continues the previous one, so that a pipeline can be written one step per line:
```
> range(1, 10)
|   |> map(k -> 1/k^2)
|   |> sum
|   |> N
1.54976773116654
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

## print

`print(e)` shows the value of *e* as an output of the cell, and gives nothing.

`print(a, b, …)` shows its arguments on one line, separated by spaces.

### Details
- Outputs of `print` appear in order, before the output of the statement that printed them, and also when that statement then fails.
- Use it to show values from inside a loop or a function, which otherwise show only their final value.
- One argument is shown as any result is: a formula, or a plot. Several are joined as text.

### Examples
#### Basic examples
```
> print(x^2/2)
x^2/2
> print("x =", 3)
x = 3
```
#### Scope
In a loop:
```
> for n in 1..4 { print(n, n!) }
1 1
2 2
3 6
4 24
```
Plots:
```
> for k in 1..2 { print(plot(sin(k x), x, 0, pi)) }
(plot of sin(x))
(plot of sin(2*x))
```
#### Applications
The steps of Euclid's algorithm:
```
> euclid(a, b) = {
|   while b != 0 {
|     print(a, "=", floor(a/b), "*", b, "+", mod(a, b))
|     [a, b] = [b, mod(a, b)]
|   }
|   a
| }
euclid(a, b) = (defined)
> euclid(1071, 462)
1071 = 2 * 462 + 147
462 = 3 * 147 + 21
147 = 7 * 21 + 0
21
```

### See also
text


## if

`if(c, a, b)` gives *a* if the condition *c* is true, and *b* if it is false.

`if(c, a)` gives *a* if *c* is true, and nothing otherwise.

### Details
- `if c { … } else if d { … } else { … }` is the same function, written with bodies of statements: see the overview of this topic.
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
- `nest(x, f, n)`, with the start value first, is the same, so that `x |> nest(f, n)` works.
- *f* can be a lambda, a builtin or a function you defined. `nest(f, x, 0)` is *x*.
- `nestlist` gives all the intermediate values; `while` repeats until a condition fails.

### Examples
#### Basic examples
```
> nest(t -> t^2 + 1, x, 2)
(x^2 + 1)^2 + 1
```
#### Scope
In a pipe:
```
> 1 |> nest(t -> 1 + 1/t, 6)
21/13
```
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
- `nestlist(x, f, n)`, with the start value first, is the same, so that `x |> nestlist(f, n)` works.
- The list has $n + 1$ elements; the last is `nest(f, x, n)`.

### Examples
#### Basic examples
```
> nestlist(t -> (t + 2/t)/2, 1, 3)
[1, 3/2, 17/12, 577/408]
```
#### Scope
In a pipe:
```
> 1 |> nestlist(t -> 3t, 4)
[1, 3, 9, 27, 81]
```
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
- The statement `while c { … }` repeats statements as long as *c* is true; this function form repeats a function on a value.
- `while(x, test, f)`, with the start value first, is the same, so that `x |> while(test, f)` works.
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
In a pipe:
```
> 1000 |> while(t -> t > 1, t -> t/3)
1000/2187
```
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
