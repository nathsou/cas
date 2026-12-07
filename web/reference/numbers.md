# Numbers

Numbers are **exact** by default: integers of any size, and fractions in lowest terms. `1/3` stays $\frac13$, and `2^100` is computed exactly. Irrational numbers stay symbolic: `sqrt(2)`, `pi`, `log(3)`.

A number written with a decimal point, such as `0.5` or `1e-3`, is a **float**: an IEEE double, with about 15 significant digits. Arithmetic that involves a float gives a float. `N` turns an exact expression into a float.

```
> 1/3 + 1/6
1/2
> 2^100
1267650600228229401496703205376
> 1/3 + 0.5
0.833333333333333
> N(sqrt(2))
1.4142135623731
```

Rounding to integers is done by `floor`, `ceil`, `round` and `trunc` (see Elementary functions); the number-theoretic functions are in Number theory.

## N

`N(e)` gives the numerical value of *e*, as floats.

### Details
- Every exact number in *e* is replaced by a float: rationals, constants such as $\pi$ and $e$, and functions of numbers (`sqrt(2)`, `sin(1)`, `gamma(1/3)`). Complex values are given as $a + bi$.
- Symbols stay: `N(x + 1/3)` is $x + 0.333\ldots$; integer exponents stay exact.
- The precision is that of IEEE doubles, about 15 significant digits; there is no arbitrary precision. Values beyond about $1.8\times 10^{308}$ overflow to `oo`.
- Threads over lists and equations.
- `evalf`, `float` and `numeric` are aliases.

### Examples
#### Basic examples
```
> N(pi)
3.14159265358979
> N(1/7)
0.142857142857143
```
#### Scope
Functions of numbers:
```
> N(sqrt(2) + log(3))
2.51282585104121
> N(gamma(1/3))
2.67893853470775
```
Complex numbers:
```
> N(sqrt(2) + I)
1.4142135623731 + 1.0*I
> N(exp(I))
0.54030230586814 + 0.841470984807897*I
```
Expressions with symbols:
```
> N(sin(x)^2 + pi)
sin(x)^2 + 3.14159265358979
> N(2^(1/3) x)
1.25992104989487*x
```
Lists and equations:
```
> N([1/3, E, sqrt(5)])
[0.333333333333333, 2.71828182845905, 2.23606797749979]
> N(x = 1/3)
x = 0.333333333333333
```
#### Properties and relations
Floats are contagious: a float in a sum or product turns the exact numbers next to it into floats. Symbols stay:
```
> sqrt(2) + 1.0
2.4142135623731
> 2.0 pi
6.28318530717959
> 0.5 sqrt(2) x
0.707106781186548*x
```
`nsolve`, `nintegrate` and `roots` give floats directly:
```
> nintegrate(exp(-x^2), x, 0, 1)
0.746824132812427
> N(sqrt(pi)/2 erf(1))
0.746824132812427
```
#### Possible issues
Only double precision is available:
```
> N(pi, 50)
Error: N: numbers are IEEE doubles, with about 15 significant digits; other precisions are not available
```
Large exact numbers overflow:
```
> N(10^400)
oo
```
Floats are rounded in binary:
```
> 0.1 + 0.2
0.3
> 0.1 + 0.2 - 0.3
5.55111512312578e-17
> 1/10 + 2/10 - 3/10
0
```

### See also
round, floor, nsolve, nintegrate

## max

`max(x1, x2, …)` gives the largest of the numbers $x_i$.

`max(xs)` gives the largest element of the list *xs*.

### Details
- Exact numbers and real constants are compared by value: `max(pi, 3)` is $\pi$.
- If some argument is symbolic, the result stays unevaluated.
- An empty list gives an error.

### Examples
#### Basic examples
```
> max(3, 7, 5)
7
> max([3, 7, 5])
7
```
#### Scope
Exact and float values:
```
> max(pi, 22/7, sqrt(10))
sqrt(10)
> max(1/3, 0.3)
1/3
```
Symbols:
```
> max(x, 3)
max(x, 3)
```
#### Applications
The largest prime gap below 1000:
```
> ps = primes(1000);
> max(seq(ps[k + 1] - ps[k], k, 1, length(ps) - 1))
20
```

### See also
min, sort, abs

## min

`min(x1, x2, …)` gives the smallest of the numbers $x_i$.

`min(xs)` gives the smallest element of the list *xs*.

### Details
- As `max`: exact values are compared by value, and symbolic arguments leave the call unevaluated.

### Examples
#### Basic examples
```
> min(3, 7, 5)
3
> min([3, 7, 5])
3
```
#### Scope
```
> min(sqrt(2), 7/5)
7/5
> min(-1/2, -0.6)
-0.6
```
#### Applications
The minimum of a function on a grid of points:
```
> min(seq(x^2 - 2x, x, -2, 3, 1/4))
-1
```

### See also
max, sort
