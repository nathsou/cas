# Algebra

Expressions are kept in a **canonical form** as they are built: sums and products are flattened and sorted, like terms are collected ($2x + 3x$ becomes $5x$), numbers are folded, and powers of the same base in a product are merged ($x^2 x^3$ becomes $x^5$). Expressions that differ only in the order of their terms are therefore identical, and comparing them is cheap.

Anything beyond that, such as multiplying out a product, cancelling a common factor or applying a trigonometric identity, happens only when you ask for it. The functions of this section are those requests. Each is a rewriting with a precise meaning, except `simplify`, which tries several of them and keeps the shortest result.

```
> (x + 1)^2 - (x + 1)^2
0
> expand((x + 1)^2) - x^2
2*x + 1
> cancel((x^2 - 1)/(x - 1))
x + 1
```

## expand

`expand(e)` multiplies out products and integer powers of sums in *e*, giving a sum of monomials.

### Details
- Powers $(a + b)^n$ with a positive integer $n$ are expanded with the multinomial theorem. Negative powers are not expanded: a quotient is distributed term by term over its denominator. Use `cancel` or `together` to keep a single fraction.
- `expand` works on every part of the expression: products inside function arguments are expanded too.
- `expand` threads over lists and both sides of equations.

### Examples
#### Basic examples
Expand a power of a sum:
```
> expand((x + 1)^5)
x^5 + 5*x^4 + 10*x^3 + 10*x^2 + 5*x + 1
```
Expand a product of sums:
```
> expand((x + y)(x - y)(x^2 + y^2))
x^4 - y^4
```
#### Scope
Several variables:
```
> expand((a + b + c)^3)
a^3 + b^3 + c^3 + 3*a^2*b + 3*a*b^2 + 3*a^2*c + 6*a*b*c + 3*b^2*c + 3*a*c^2 + 3*b*c^2
```
A quotient is distributed over its denominator:
```
> expand((x + 1)^2/(x - 1))
x^2/(x - 1) + 2*x/(x - 1) + 1/(x - 1)
```
Arguments of functions are expanded too:
```
> expand(sin((x + 1)^2))
sin(x^2 + 2*x + 1)
```
Lists and equations:
```
> expand([(x + 1)^2, (x - 1)^2])
[x^2 + 2*x + 1, x^2 - 2*x + 1]
> expand((x + 1)^2 = 0)
x^2 + 2*x + 1 = 0
```
#### Properties and relations
`factor` undoes `expand` for polynomials:
```
> factor(expand((x - 1)(x + 2)^2))
(x - 1)*(x + 2)^2
```
The coefficients of $(x + 1)^n$ are binomial coefficients:
```
> coeffs(expand((x + 1)^6), x)
[1, 6, 15, 20, 15, 6, 1]
> map(k -> binomial(6, k), range(0, 6))
[1, 6, 15, 20, 15, 6, 1]
```
#### Possible issues
Expansion can make an expression much larger: $(x + y)^{n}$ has $n + 1$ terms, and $(x + y + z)^{n}$ has $\binom{n + 2}{2}$, so $(x + y + z)^{20}$ has 231.
```
> expand((x + y)^8)
x^8 + y^8 + 8*x^7*y + 28*x^6*y^2 + 56*x^5*y^3 + 70*x^4*y^4 + 56*x^3*y^5 + 28*x^2*y^6 + 8*x*y^7
```

### See also
factor, expand_trig, expand_log, expand_complex, cancel, coeffs

## factor

`factor(p)` factors the polynomial *p* into irreducible factors over the rational numbers.

`factor(p/q)` factors the numerator and the denominator of a rational function.

### Details
- Factors are irreducible over $\mathbb{Q}$: $x^2 - 2$ stays as it is, because $\sqrt{2}$ is irrational.
- The algorithm, for one variable: Yun's square-free decomposition, then Cantor–Zassenhaus factoring modulo a small prime (distinct-degree factorization with a Frobenius matrix, then equal-degree splitting), Hensel lifting of the modular factors, and recombination of the lifted factors by trial division.
- The modulus is chosen among several small primes as the one giving the fewest modular factors, and the lifting goes until the power of the prime exceeds Mignotte's bound on the coefficients of a factor.
- Multivariate polynomials are reduced to one variable by Kronecker substitution $y \to x^D$ (with $D$ larger than every degree), factored, and the factors are recombined by trial division. A polynomial of degree 1 in some variable whose coefficients are coprime is recognized as irreducible without any of this.
- A rational content is pulled out first: `factor(6x^2 - 3/2)` gives $\frac{3}{2}(2x - 1)(2x + 1)$.
- Numbers are left as they are: `factorint` gives the prime factorization of an integer.

### Examples
#### Basic examples
Factor a polynomial:
```
> factor(x^4 - 5x^2 + 4)
(x - 2)*(x - 1)*(x + 1)*(x + 2)
```
For an integer, use `factorint`:
```
> factorint(360)
[[2, 3], [3, 2], [5, 1]]
```
#### Scope
Multivariate polynomials:
```
> factor(x^3 - y^3)
(x - y)*(x^2 + y^2 + x*y)
> factor(x^2 y - y + x^2 z - z)
(x - 1)*(x + 1)*(y + z)
```
Repeated factors:
```
> factor(x^5 - 3x^4 + 3x^3 - x^2)
x^2*(x - 1)^3
```
Rational functions:
```
> factor((x^2 - 1)/(x^2 + 2x + 1))
(x - 1)/(x + 1)
```
Cyclotomic factors of $x^n - 1$:
```
> factor(x^12 - 1)
(x - 1)*(x + 1)*(x^2 + 1)*(x^2 + x + 1)*(x^2 - x + 1)*(x^4 - x^2 + 1)
```
#### Applications
Find the rational roots of a polynomial:
```
> factor(6x^3 - 11x^2 + 6x - 1)
(x - 1)*(2*x - 1)*(3*x - 1)
```
#### Properties and relations
`expand` is the inverse of `factor`:
```
> expand(factor(x^6 - 1))
x^6 - 1
```
`sqf` only separates factors of different multiplicities, which is cheaper:
```
> sqf(x^4 - 2x^2 + 1)
(x^2 - 1)^2
> factor(x^4 - 2x^2 + 1)
(x - 1)^2*(x + 1)^2
```
#### Possible issues
Factoring is over the rationals, not the reals or complex numbers; use `solve` or `roots` to find irrational and complex roots:
```
> factor(x^2 - 2)
x^2 - 2
> solve(x^2 - 2, x)
[-sqrt(2), sqrt(2)]
```
Swinnerton-Dyer polynomials are irreducible but split into many factors modulo every prime, which makes recombination try many subsets; this one has $2^4$ modular factors:
```
> factor(x^8 - 40x^6 + 352x^4 - 960x^2 + 576)
x^8 - 40*x^6 + 352*x^4 - 960*x^2 + 576
```
Multivariate factoring gives up, and returns its input unfactored, when the Kronecker substitution would create a univariate polynomial of degree above 400 (for example, with three variables of degree 7 or more).

### See also
expand, sqf, factorint, roots, solve, gcd

## simplify

`simplify(e)` tries several rewritings of *e* and returns the simplest result.

### Details
- The candidates are: *e* itself, `cancel(e)`, `factor` of that, `expand(e)` and `powsimp`. With trigonometric or hyperbolic functions, `trigsimp` and a round trip through complex exponentials are tried too. With logarithms, `logcombine` is tried.
- Arguments of functions are simplified first.
- "Simplest" means the lowest complexity: roughly the number of nodes of the expression tree, with $\sqrt{u}$ and $1/u$ counting as one node more than $u$.
- `simplify` threads over lists and equations.
- `simplify` is a heuristic: it does not decide whether an expression is zero in general. To test an identity, check that `simplify(a - b)` is `0`. If it is not, the identity may still hold.

### Examples
#### Basic examples
```
> simplify(sin(x)^2 + cos(x)^2)
1
> simplify((x^2 - 1)/(x - 1))
x + 1
```
#### Scope
Hyperbolic identities:
```
> simplify(cosh(x)^2 - sinh(x)^2)
1
```
Logarithms:
```
> simplify(log(x) + log(y) - log(x y))
0
```
Nested fractions:
```
> simplify((1/x + 1/y)/(1/x - 1/y))
-(x + y)/(x - y)
```
Powers:
```
> simplify(exp(2 log(x)))
x^2
```
#### Applications
Check an identity:
```
> simplify((1 - cos(2x))/2 - sin(x)^2)
0
```
#### Properties and relations
`simplify` keeps the input when nothing is shorter:
```
> simplify(x^2 + 2x + 2)
x^2 + 2*x + 2
```
Specific functions give more control, and sometimes a different form:
```
> simplify(x^2 + 2x + 1)
(x + 1)^2
> expand((x + 1)^2)
x^2 + 2*x + 1
```

### See also
cancel, factor, trigsimp, powsimp, logcombine, together

## cancel

`cancel(e)` cancels the common factors of the numerator and the denominator of a rational function.

### Details
- *e* is first written as a single fraction $p/q$ over a common denominator; then $p$ and $q$ are divided by their polynomial gcd and both are expanded.
- The gcd is computed with primitive polynomial remainder sequences, recursively in each variable.
- Symbols and other subexpressions such as `sin(x)` are treated as independent variables.
- `cancel` threads over lists and equations.

### Examples
#### Basic examples
```
> cancel((x^2 - 1)/(x - 1))
x + 1
> cancel((x^3 - y^3)/(x - y))
x^2 + y^2 + x*y
```
#### Scope
Sums of fractions are combined first:
```
> cancel(1/(x - 1) - 2/(x^2 - 1))
1/(x + 1)
```
Functions are treated as variables:
```
> cancel((sin(x)^2 - 1)/(sin(x) + 1))
sin(x) - 1
```
#### Properties and relations
`together` gives the same result here:
```
> together(1/(x - 1) - 2/(x^2 - 1))
1/(x + 1)
```
`factor` gives a factored form instead of an expanded one:
```
> cancel((x^3 - x)/(x^2 + 2x + 1))
(x^2 - x)/(x + 1)
> factor((x^3 - x)/(x^2 + 2x + 1))
x*(x - 1)/(x + 1)
```
#### Possible issues
Cancelling a factor removes points where the original expression is undefined: $(x^2 - 1)/(x - 1)$ has no value at $x = 1$, while $x + 1$ does.

### See also
together, factor, apart, simplify, gcd

## together

`together(e)` combines a sum of fractions over a common denominator.

### Details
- The common denominator is the least common multiple of the denominators, so no unnecessary factors appear.
- The result is in lowest terms: common factors of the numerator and the denominator are cancelled.

### Examples
#### Basic examples
```
> together(1/x + 1/y)
(x + y)/(x*y)
> together(1/(x + 1) + 1/(x - 1))
2*x/(x^2 - 1)
```
#### Scope
Nested fractions:
```
> together(1/(1 + 1/x))
x/(x + 1)
```
#### Properties and relations
`apart` goes the other way:
```
> apart(together(1/(x + 1) + 1/(x - 1)), x)
1/(x - 1) + 1/(x + 1)
```

### See also
cancel, apart, numer, denom

## apart

`apart(e, x)` gives the partial fraction decomposition of the rational function *e* in the variable *x*.

`apart(e)` uses the only variable of *e*.

### Details
- A polynomial part is split off first by polynomial division, so the remaining fractions are proper.
- The denominator is factored over $\mathbb{Q}$; each factor $f^k$ contributes the terms $a_1/f + \dots + a_k/f^k$, where the numerators have degree less than that of $f$. Irreducible quadratic factors therefore keep linear numerators.
- The numerators are found by solving a linear system.
- Other symbols are treated as constants.

### Examples
#### Basic examples
```
> apart(1/(x^2 - 1), x)
1/(2*(x - 1)) - 1/(2*(x + 1))
```
#### Scope
Repeated factors:
```
> apart(1/(x^2 (x + 1)), x)
-1/x + 1/(x + 1) + 1/x^2
```
Irreducible quadratic factors:
```
> apart(1/(x^3 + 1), x)
1/(3*(x + 1)) + (2/3 - x/3)/(x^2 - x + 1)
```
Improper fractions get a polynomial part:
```
> apart(x^3/(x^2 - 1), x)
x + 1/(2*(x - 1)) + 1/(2*(x + 1))
```
#### Applications
Partial fractions are the first step of integrating a rational function:
```
> integrate(1/(x^2 - 1), x)
log(x - 1)/2 - log(x + 1)/2
```
#### Properties and relations
`together` recombines the fractions:
```
> together(apart(1/(x^2 (x + 1)), x))
1/(x^3 + x^2)
```
#### Possible issues
The denominator must factor over $\mathbb{Q}$ with numeric coefficients: irreducible factors such as $x^2 - 2$ stay whole, and symbolic parameters in the denominator are not supported.
```
> apart(1/(x^2 - 2), x)
1/(x^2 - 2)
> apart(1/((x - a)(x - b)), x)
1/((x - a)*(x - b))
```

### See also
together, cancel, factor, integrate

## sqf

`sqf(p)` gives the square-free factorization of the polynomial *p*: a product $\prod_i a_i^i$ where the $a_i$ have no repeated factors and are pairwise coprime.

### Details
- Uses Yun's algorithm: gcds of *p* with its derivative, without full factoring.
- The factors $a_i$ need not be irreducible: `sqf` separates factors only by multiplicity.
- Works for rational functions too, on the numerator and the denominator.

### Examples
#### Basic examples
```
> sqf((x - 1)^2 (x + 2))
(x - 1)^2*(x + 2)
```
#### Scope
The factors are expanded, and may be reducible:
```
> sqf((x - 1)^3 (x + 1)^3 (x + 2))
(x + 2)*(x^2 - 1)^3
```
#### Properties and relations
`factor` splits further into irreducibles:
```
> sqf(x^4 - 2x^2 + 1)
(x^2 - 1)^2
> factor(x^4 - 2x^2 + 1)
(x - 1)^2*(x + 1)^2
```
A polynomial is square-free when its gcd with its derivative is constant:
```
> gcd(x^3 - x, diff(x^3 - x, x))
1
```

### See also
factor, gcd, discriminant

## trigsimp

`trigsimp(e)` simplifies trigonometric expressions with the Pythagorean identities.

### Details
- `tan`, `cot`, `sec` and `csc` are first written with `sin` and `cos`.
- Two rewritings are tried: every even power of $\cos u$ through $\cos^2 u = 1 - \sin^2 u$, and every even power of $\sin u$ through $\sin^2 u = 1 - \cos^2 u$. Each result is expanded and cancelled, and the simplest form wins.
- Angles are not changed: `trigsimp` does not use double-angle formulas. Use `expand_trig` to expand them, or `simplify`, which also tries complex exponentials.

### Examples
#### Basic examples
```
> trigsimp(sin(x)^4 - cos(x)^4)
2*sin(x)^2 - 1
> trigsimp(1 - cos(x)^2)
sin(x)^2
```
#### Scope
Tangent and secant:
```
> trigsimp(tan(x) cos(x))
sin(x)
> trigsimp(sec(x)^2 - tan(x)^2)
1
```
#### Properties and relations
Double angles need `expand_trig` first:
```
> trigsimp(sin(2x)/sin(x))
sin(2*x)/sin(x)
> trigsimp(expand_trig(sin(2x)/sin(x)))
2*cos(x)
```

### See also
simplify, expand_trig, trig_to_exp

## expand_trig

`expand_trig(e)` expands sines and cosines of sums and integer multiples.

### Details
- Uses $\sin(a + b) = \sin a \cos b + \cos a \sin b$ and $\cos(a + b) = \cos a \cos b - \sin a \sin b$ recursively, so $\sin(3x)$ becomes a polynomial in $\sin x$ and $\cos x$.
- Integer multiples $k u$ are expanded for $2 \le k \le 12$.
- Only `sin` and `cos` are expanded; write other functions with them first (`tan(x) = sin(x)/cos(x)`, or `trig_to_exp` for hyperbolic functions).
- The result is expanded.

### Examples
#### Basic examples
```
> expand_trig(sin(2x))
2*cos(x)*sin(x)
> expand_trig(cos(x + y))
cos(x)*cos(y) - sin(x)*sin(y)
```
#### Scope
Integer multiples:
```
> expand_trig(cos(3x))
cos(x)^3 - 3*cos(x)*sin(x)^2
```
Sums of several terms:
```
> expand_trig(sin(x + y + z))
cos(y)*cos(z)*sin(x) + cos(x)*cos(z)*sin(y) + cos(x)*cos(y)*sin(z) - sin(x)*sin(y)*sin(z)
```
#### Applications
Write $\cos(4x)$ as a polynomial in $\sin x$:
```
> trigsimp(expand_trig(cos(4x)))
8*sin(x)^4 - 8*sin(x)^2 + 1
```

### See also
trigsimp, simplify, trig_to_exp

## expand_log

`expand_log(e)` splits logarithms of products, powers and integers into sums.

### Details
- Uses $\log(ab) = \log a + \log b$ and $\log(a^n) = n \log a$, which hold for positive $a$ and $b$. **All symbols are assumed positive**: for negative or complex values the identities can be off by a multiple of $2\pi i$.
- An integer is split along its prime factorization: $\log 12 = 2 \log 2 + \log 3$.

### Examples
#### Basic examples
```
> expand_log(log(x^2 y))
log(y) + 2*log(x)
```
#### Scope
Integers:
```
> expand_log(log(360))
log(5) + 3*log(2) + 2*log(3)
```
Quotients:
```
> expand_log(log(x/y^3))
log(x) - 3*log(y)
```
#### Properties and relations
`logcombine` is the inverse:
```
> logcombine(expand_log(log(x^2 y)))
log(x^2*y)
```
#### Possible issues
The identities are false in general for negative values:
```
> log((-1)^2)
0
> 2 log(-1)
2*I*pi
```

### See also
logcombine, log, simplify

## logcombine

`logcombine(e)` merges sums of logarithms with rational coefficients into a single logarithm.

### Details
- Uses $a \log x + b \log y = \log(x^a y^b)$ for rational $a$, $b$. As with `expand_log`, symbols are assumed positive.
- Terms that are not logarithms are kept apart.

### Examples
#### Basic examples
```
> logcombine(log(x) + log(y))
log(x*y)
```
#### Scope
Coefficients and differences:
```
> logcombine(2 log(x) - log(y) + 1)
log(x^2/y) + 1
> logcombine(log(x)/2 + log(y)/2)
log(sqrt(x)*sqrt(y))
```

### See also
expand_log, simplify, log

## powsimp

`powsimp(e)` combines powers and exponentials.

### Details
- Products of powers of the same base are always merged automatically ($x^a x^b = x^{a+b}$). `powsimp` also rewrites $e^{n \log x}$ as $x^n$ for integer $n$, which canonical forms do not do.

### Examples
#### Basic examples
Powers of the same base combine automatically:
```
> x^a x^b
x^(a + b)
```
Exponentials of logarithms:
```
> powsimp(exp(3 log(x)))
x^3
```

### See also
simplify, logcombine, expand

## trig_to_exp

`trig_to_exp(e)` rewrites trigonometric and hyperbolic functions with complex exponentials.

### Details
- Uses $\sin x = \dfrac{e^{ix} - e^{-ix}}{2i}$, $\cos x = \dfrac{e^{ix} + e^{-ix}}{2}$, $\sinh x = \dfrac{e^x - e^{-x}}{2}$, $\cosh x = \dfrac{e^x + e^{-x}}{2}$, and their quotients for `tan`, `cot`, `sec`, `csc` and `tanh`.

### Examples
#### Basic examples
```
> trig_to_exp(cos(x))
exp(I*x)/2 + 1/(2*exp(I*x))
> trig_to_exp(sinh(x))
exp(x)/2 - 1/(2*exp(x))
```
#### Applications
Prove an identity by going through exponentials:
```
> exp_to_trig(expand(trig_to_exp(sin(x)^2 + cos(x)^2)))
1
```
#### Properties and relations
`exp_to_trig` is the inverse:
```
> exp_to_trig(trig_to_exp(sin(x)))
sin(x)
```

### See also
exp_to_trig, expand_complex, simplify

## exp_to_trig

`exp_to_trig(e)` rewrites complex exponentials with `sin` and `cos`.

### Details
- Each exponential $e^{a + ib}$ is rewritten as $e^a(\cos b + i \sin b)$ (Euler's formula), where $a$ and $b$ are the parts of the exponent without and with a factor $i$. **Symbols are assumed real.**
- Sums of the form $e^{ix} + e^{-ix}$ then collapse to $2 \cos x$.

### Examples
#### Basic examples
```
> exp_to_trig(exp(I x))
cos(x) + I*sin(x)
```
#### Scope
Sums of exponentials:
```
> exp_to_trig((exp(I x) + exp(-I x))/2)
cos(x)
```
Exponents with a real part:
```
> exp_to_trig(exp(x + I y))
cos(y)*exp(x) + I*exp(x)*sin(y)
```

### See also
trig_to_exp, expand_complex, re, im

## numer

`numer(e)` gives the numerator of *e* written as a single fraction.

### Details
- The expression is first put over a common denominator (as with `together`), then the numerator is taken.
- A product's factors with negative exponents form the denominator, the others the numerator.

### Examples
#### Basic examples
```
> numer((x + 1)/x)
x + 1
> numer(3/4)
3
```
#### Scope
Sums are combined first:
```
> numer(1/x + 1/y)
x + y
```

### See also
denom, together, cancel

## denom

`denom(e)` gives the denominator of *e* written as a single fraction.

### Details
- See `numer`; `numer(e)/denom(e)` equals *e*.

### Examples
#### Basic examples
```
> denom((x + 1)/x)
x
> denom(3/4)
4
```
#### Scope
```
> denom(1/x + 1/y)
x*y
> denom(x^(-2) y)
x^2
```

### See also
numer, together

## subs

`subs(e, x, v)` replaces the symbol *x* by *v* in *e*.

`subs(e, x = v)` does the same, with an equation.

`subs(e, [x = a, y = b, …])` replaces several symbols at once.

### Details
- Substitution for symbols is simultaneous: `subs(x + y, [x = y, y = x])` swaps the variables. Substitutions for other subexpressions are made one after the other, before those for symbols.
- The result is evaluated again, so it is put in canonical form and functions of numbers are computed.
- Replacing a whole subexpression rather than a symbol works when it appears literally in the canonical form, such as `sin(x)`.
- To evaluate at a point with a variable instead, assign it (`x = 2`), or define a function `f(x) = …`.

### Examples
#### Basic examples
```
> subs(x^2 + y, x = 2)
y + 4
> subs(x^2 + y, x, t + 1)
(t + 1)^2 + y
```
#### Scope
Several substitutions:
```
> subs(x^2 + y^2, [x = 3, y = 4])
25
```
Simultaneous substitution:
```
> subs(x - y, [x = y, y = x])
y - x
```
Replace a subexpression:
```
> subs(sin(x)^2 + sin(x), sin(x), s)
s^2 + s
```
Results are evaluated:
```
> subs(sin(x)/x, x, pi/2)
2/pi
```
#### Applications
Check a solution:
```
> subs(x^2 - 3x + 2, x = 2)
0
```
Change variables:
```
> expand(subs(x^3 - 3x, x, t + 1/t))
t^3 + 1/t^3
```

### See also
solve, lhs, rhs
