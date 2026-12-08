# Calculus

Derivatives, integrals, limits, series, sums and products, exact and numerical.

**Derivatives** are computed by the usual rules. Their results are exact and always available.

**Antiderivatives** come from a sequence of methods, tried in this order:

1. a table of elementary integrals with linear arguments;
2. linearity;
3. rational functions, by partial fractions, giving logarithms and arctangents;
4. substitution;
5. trigonometric integrands, rewritten through complex exponentials;
6. integration by parts, in LIATE order.

When none applies, the integral stays unevaluated. Every antiderivative in the test suite is checked by differentiating it.

**Limits and series** share one engine: an expression is expanded around the point as a truncated Laurent series, term by term from its parts, at increasing precision until a leading term appears.

```
> f = x^2 sin(x)
f = x^2*sin(x)
> diff(f, x)
x^2*cos(x) + 2*x*sin(x)
> integrate(f, x)
-x^2*cos(x) + 2*x*sin(x) + 2*cos(x)
> series(f, x, 0, 8)
x^3 - x^5/6 + x^7/120 + O(x^8)
> limit(f/x^3, x, 0)
1
```

## diff

`diff(f, x)` gives the derivative of *f* with respect to *x*.

`diff(f, x, n)` gives the *n*-th derivative.

`diff(f, x, y, …)` differentiates with respect to *x*, then *y*, and so on; each variable may be followed by an order.

`diff(f)` differentiates with respect to the only variable of *f*.

### Details
- Uses linearity, the product, quotient and chain rules, $\frac{d}{dx} u^v = u^v\left(v' \log u + \frac{v u'}{u}\right)$, and a table of derivatives for every elementary function.
- `floor`, `ceil`, `round`, `trunc` and `sign` have derivative 0 (away from their jumps). `abs(u)` has derivative $u'\,\mathrm{sign}(u)$.
- Symbols other than *x* are constants. A function you defined is differentiated through its body: with `f(x) = x^2`, `diff(f(x), x)` is `2*x`.
- Results are in canonical form but not simplified; use `simplify` or `factor` on them.
- `diff` threads over lists, which gives gradients and Jacobians.

### Examples
#### Basic examples
```
> diff(sin(x) x^2, x)
x^2*cos(x) + 2*x*sin(x)
```
#### Scope
Higher derivatives:
```
> diff(x^10, x, 3)
720*x^7
> diff(exp(2x), x, 5)
32*exp(2*x)
```
Mixed partial derivatives:
```
> diff(x^3 y^2, x, y)
6*x^2*y
> diff(x^3 y^2, x, 2, y, 2)
12*x
```
Powers with a variable exponent:
```
> diff(x^x, x)
x^x*(log(x) + 1)
```
Inverse and hyperbolic functions:
```
> diff(atan(x), x)
1/(x^2 + 1)
> diff(asin(x/2), x)
1/(2*sqrt(1 - x^2/4))
> diff(tanh(x), x)
1 - tanh(x)^2
```
Functions you define:
```
> f(t) = t^3 - 2t
f(t) = t^3 - 2*t
> diff(f(x), x)
3*x^2 - 2
```
#### Applications
Find the critical points of a function:
```
> solve(diff(x^3 - 3x, x) = 0, x)
[-1, 1]
```
The gradient of a function of several variables:
```
> map(v -> diff(x^2 y + y^3, v), [x, y])
[2*x*y, x^2 + 3*y^2]
```
Tangent line to $y = \sqrt{x}$ at $x = 4$:
```
> g(x) = sqrt(x)
g(x) = sqrt(x)
> expand(g(4) + subs(diff(g(x), x), x = 4) (x - 4))
x/4 + 1
```
#### Properties and relations
`integrate` inverts `diff` up to a constant:
```
> diff(integrate(x^2 exp(x), x), x)
x^2*exp(x)
```
The Taylor coefficients are derivatives divided by factorials:
```
> subs(diff(exp(x) sin(x), x, 3), x = 0)/3!
1/3
> coeff(series(exp(x) sin(x), x, 0, 5) - O(x^5), x, 3)
1/3
```

### See also
integrate, series, limit, solve

## integrate

`integrate(f, x)` gives an antiderivative of *f* with respect to *x*.

`integrate(f, x, a, b)` gives the definite integral of *f* from *a* to *b*.

### Details
- The methods, in order: a table of elementary antiderivatives with linear arguments; linearity; rational functions with rational coefficients, by partial fractions over $\mathbb{Q}$ (logarithms for linear factors, logarithms and arctangents for quadratic ones, with a reduction formula for their powers); integrands of the form $1/\sqrt{Ax^2 + Bx + C}$ and $\sqrt{Ax^2 + C}$; substitution $u = g(x)$ when the integrand contains $g'(x)$; trigonometric integrands, rewritten through complex exponentials and back; integration by parts, choosing the part to differentiate in LIATE order (logarithms, inverse trigonometric, algebraic, trigonometric, exponential).
- No constant of integration is added.
- A sum is integrated term by term; terms that fail stay as an unevaluated `Integral`.
- **Definite integrals** evaluate the antiderivative at the bounds, taking a one-sided limit at a bound where it is undefined, which handles infinite bounds and integrable endpoint singularities. With real bounds, the interval is first split at the real zeros of the integrand's denominator that lie inside it, because the antiderivative is not continuous across a pole: the integral is then the sum of the parts, `oo` if they all diverge the same way, and an error if they diverge in opposite directions. If the antiderivative is not found, or a limit does not exist, the integral stays unevaluated; use `nintegrate` for a number.
- The table includes the Gaussian: $\int e^{-x^2}dx = \frac{\sqrt{\pi}}{2}\operatorname{erf}(x)$.
- Logarithms of linear factors are written $\log(x - a)$, without absolute values: for real $x < a$ they differ from $\log|x - a|$ by the constant $i\pi$, which cancels in definite integrals over intervals where the integrand is continuous.

### Examples
#### Basic examples
```
> integrate(x e^x, x)
x*exp(x) - exp(x)
> integrate(1/(x^2 + 4), x)
atan(x/2)/2
```
Definite integrals:
```
> integrate(x^2, x, 0, 3)
9
> integrate(sin(x), x, 0, pi)
2
```
#### Scope
Rational functions:
```
> integrate((x + 1)/(x^2 + x - 2), x)
2*log(x - 1)/3 + log(x + 2)/3
> integrate(1/(x^3 + 1), x)
sqrt(3)*atan(sqrt(3)*(2*x - 1)/3)/3 + log(x + 1)/3 - log(x^2 - x + 1)/6
```
Trigonometric functions:
```
> integrate(sin(x)^2, x)
x/2 - sin(2*x)/4
> integrate(sin(3x) cos(x), x)
-cos(2*x)/4 - cos(4*x)/8
> integrate(tan(x), x)
-log(cos(x))
```
Exponentials and logarithms:
```
> integrate(log(x), x)
x*log(x) - x
> integrate(x^2 log(x), x)
x^3*log(x)/3 - x^3/9
> integrate(exp(-x) cos(x), x)
-(cos(x) - sin(x))/(2*exp(x))
```
Substitution:
```
> integrate(2x cos(x^2), x)
sin(x^2)
> integrate(exp(x)/(1 + exp(x)), x)
log(exp(x) + 1)
```
Square roots of quadratics:
```
> integrate(1/sqrt(1 - x^2), x)
asin(x)
> integrate(1/sqrt(x^2 + 1), x)
asinh(x)
```
Inverse functions, by parts:
```
> integrate(atan(x), x)
x*atan(x) - log(x^2 + 1)/2
```
Infinite bounds and endpoint singularities:
```
> integrate(1/x^2, x, 1, oo)
1
> integrate(exp(-x), x, 0, oo)
1
> integrate(1/sqrt(x), x, 0, 1)
2
> integrate(log(x), x, 0, 1)
-1
```
Symbolic bounds:
```
> integrate(t^2, t, 0, x)
x^3/3
```
#### Applications
Area between $y = x$ and $y = x^2$:
```
> integrate(x - x^2, x, 0, 1)
1/6
```
Arc length of $y = x^{3/2}$ from 0 to 1:
```
> integrate(sqrt(1 + diff(x^(3/2), x)^2), x, 0, 1)
13*sqrt(13)/27 - 8/27
```
#### Properties and relations
`diff` undoes `integrate`:
```
> simplify(diff(integrate(x^3 sin(x), x), x))
x^3*sin(x)
```
`nintegrate` gives the value numerically, for any integrand:
```
> N(integrate(x^2 exp(x), x, 0, 1))
0.718281828459045
> nintegrate(x^2 exp(x), x, 0, 1)
0.718281828459045
```
Poles inside the interval:
```
> integrate(1/x^2, x, -1, 1)
oo
> integrate(1/x, x, -1, 1)
Error: integrate: the integral does not converge: the integrand has a pole at x = 0 inside the interval
```
#### Possible issues
Integrals without an elementary antiderivative, or one in terms of a special function such as `Si` or `erf`, stay unevaluated; `nintegrate` gives their value:
```
> integrate(sqrt(1 + x^3), x, 0, 1)
Integral(sqrt(x^3 + 1), x, 0, 1)
> nintegrate(sqrt(1 + x^3), x, 0, 1)
1.11144797053258
```
Only poles where a polynomial denominator vanishes are found inside the interval. Poles of functions such as `tan` are not, and the result is then wrong:
```
> integrate(tan(x), x, 0, pi)
-I*pi
```
Fractional powers of negative numbers take their principal complex value, so integrands such as $(x - 1)^{-2/3}$ are complex for $x < 1$:
```
> integrate(1/(x - 1)^(2/3), x, 0, 2)
3 - 3*(-1)^(1/3)
```

### See also
diff, nintegrate, sum, apart, series

## nintegrate

`nintegrate(f, x, a, b)` gives a numerical approximation of $\int_a^b f\,dx$.

### Details
- Two methods run, because they fail in different ways:
  - **tanh-sinh** (double exponential) quadrature: the substitution $x = \tanh\left(\frac{\pi}{2}\sinh t\right)$ maps the interval to the whole line, where the integrand decays doubly exponentially and the trapezoidal rule converges very fast. The step is halved until two successive levels agree. Its nodes cluster at the endpoints without reaching them, so integrable singularities at the ends, like $1/\sqrt{x}$ at 0, are handled to full precision; but in a wide interval it can step over a narrow peak in the middle.
  - **adaptive Gauss–Kronrod** quadrature: the 15-point Kronrod rule on each piece, with the difference from the embedded 7-point Gauss rule as an error estimate. The piece with the largest estimate is bisected until the estimates add up to less than $10^{-13}$ of the value (at most 2000 pieces). It finds interior peaks, kinks and jumps.
- When the two agree, the tanh-sinh value is given; otherwise the Gauss–Kronrod value, if its error estimate converged.
- Infinite bounds `oo` and `-oo` are mapped to a finite interval by a rational change of variables.
- The integrand is compiled to floating-point code; it must evaluate to a real number for real *x* (symbols other than *x* need values).
- The result is a float with about 15 significant digits for smooth integrands; oscillating integrands over long or infinite intervals converge slowly.

### Examples
#### Basic examples
```
> nintegrate(sin(x)/x, x, 0, 10)
1.65834759421887
```
#### Scope
No elementary antiderivative:
```
> nintegrate(exp(-x^2), x, 0, 1)
0.746824132812427
```
Endpoint singularities:
```
> nintegrate(1/sqrt(x), x, 0, 1)
2.0
> nintegrate(log(x), x, 0, 1)
-1.0
```
Infinite intervals:
```
> nintegrate(exp(-x^2), x, -oo, oo)
1.77245385090552
> N(sqrt(pi))
1.77245385090552
```
#### Properties and relations
A narrow peak in a wide interval, which the nodes of a fixed rule can miss. The exact value is $2\arctan 1000$:
```
> nintegrate(1/(1 + x^2), x, -1000, 1000)
3.13959265425646
> N(2 atan(1000))
3.13959265425646
```
Kinks and jumps, where the adaptive rule bisects down to the break:
```
> nintegrate(abs(x - 1/3), x, 0, 1)
0.277777777777787
> N(5/18)
0.277777777777778
> nintegrate(floor(x), x, 0, 5)
10.0
```
Compare with the exact value:
```
> integrate(1/(1 + x^2), x, 0, 1)
pi/4
> nintegrate(1/(1 + x^2), x, 0, 1)
0.785398163397448
> N(pi/4)
0.785398163397448
```
#### Possible issues
Every symbol other than *x* needs a value:
```
> nintegrate(a x, x, 0, 1)
Error: nintegrate: the integrand depends on a besides x; give them values first
```

### See also
integrate, N, nsolve

## limit

`limit(f, x, a)` gives the limit of *f* as *x* tends to *a*.

`limit(f, x, a, "+")` and `limit(f, x, a, "-")` give the limits from the right and from the left.

### Details
- *a* may be `oo` or `-oo`. A two-sided limit exists when both one-sided limits exist and agree. When both are infinite with different signs, the result is `zoo` (complex infinity, "infinite with no definite sign").
- The method: first direct substitution; then the leading term $c\,t^v$ of the Laurent series of *f* in $t = x - a$ (or $t = 1/x$ at infinity) gives the limit: 0 if $v > 0$, $c$ if $v = 0$, and $\pm\infty$ by the sign of $c$ if $v < 0$. Otherwise, structural rules on sums, products, powers and functions apply, with growth comparisons at infinity (logarithms grow slower than powers, which grow slower than exponentials) and L'Hôpital's rule.
- A limit that cannot be determined stays as an unevaluated `Limit`.
- Bounded oscillation, as in $\sin x$ at infinity, has no limit.

### Examples
#### Basic examples
```
> limit(sin(x)/x, x, 0)
1
> limit((x^2 - 1)/(x - 1), x, 1)
2
```
#### Scope
Limits at infinity:
```
> limit((x^2 + 1)/(2x^2 - 3), x, oo)
1/2
> limit(x exp(-x), x, oo)
0
> limit(log(x)/x^(1/10), x, oo)
0
```
One-sided limits:
```
> limit(1/x, x, 0, "+")
oo
> limit(1/x, x, 0, "-")
-oo
> limit(1/x, x, 0)
zoo
```
Indeterminate powers:
```
> limit((1 + 1/x)^x, x, oo)
e
> limit(x^x, x, 0, "+")
1
```
Products of zero and infinity:
```
> limit(x log(x), x, 0, "+")
0
```
#### Applications
The derivative from its definition:
```
> limit((sin(x + h) - sin(x))/h, h, 0)
cos(x)
```
Horizontal asymptote:
```
> limit((3x^3 - x)/(x^3 + 5), x, -oo)
3
```
#### Possible issues
Oscillating functions have no limit:
```
> limit(sin(x), x, oo)
Limit(sin(x), x, oo)
```

### See also
series, diff, sum

## series

`series(f, x, a, n)` gives the Taylor or Laurent series of *f* around $x = a$, up to the term $O((x - a)^n)$.

`series(f, x)` expands around 0 up to $O(x^6)$.

### Details
- *f* is expanded as a truncated power series in $t = x - a$ built from its parts: sums, products, quotients (power-series division, allowing poles), powers with any exponent, and composition with the series of the elementary functions. Inverse functions are expanded by integrating the series of their derivatives.
- At $a = $ `oo` the expansion is in powers of $1/x$ (an asymptotic expansion).
- Laurent series have negative powers when *f* has a pole at *a*.
- When the recursive method fails, Taylor's formula with derivatives is used for points where *f* is regular.
- The order *n* is between 1 and 60. The result contains a term `O((x - a)^n)` that records the truncation; subtract it to get a polynomial.

### Examples
#### Basic examples
```
> series(exp(x), x, 0, 6)
1 + x + x^2/2 + x^3/6 + x^4/24 + x^5/120 + O(x^6)
> series(sin(x), x, 0, 8)
x - x^3/6 + x^5/120 - x^7/5040 + O(x^8)
```
#### Scope
Around another point:
```
> series(log(x), x, 1, 4)
(x - 1) - (x - 1)^2/2 + (x - 1)^3/3 + O((x - 1)^4)
```
Laurent series:
```
> series(1/sin(x), x, 0, 4)
1/x + x/6 + 7*x^3/360 + O(x^4)
> series(cot(x), x, 0, 6)
1/x - x/3 - x^3/45 - 2*x^5/945 + O(x^6)
```
Fractional and symbolic powers:
```
> series(sqrt(1 + x), x, 0, 4)
1 + x/2 - x^2/8 + x^3/16 + O(x^4)
> series((1 + x)^a, x, 0, 3)
1 + a*x + x^2*(a^2/2 - a/2) + O(x^3)
```
Inverse functions:
```
> series(atan(x), x, 0, 8)
x - x^3/3 + x^5/5 - x^7/7 + O(x^8)
```
Asymptotic expansions at infinity:
```
> series(x/(x + 1), x, oo, 4)
-1/x^3 + 1/x^2 - 1/x + 1 + O(1/x^4)
```
Compositions:
```
> series(exp(sin(x)), x, 0, 5)
1 + x + x^2/2 - x^4/8 + O(x^5)
```
#### Applications
Approximate a function by a polynomial and estimate the error:
```
> p = series(cos(x), x, 0, 6) - O(x^6)
p = x^4/24 - x^2/2 + 1
> N(subs(p, x = 0.5) - cos(0.5))
0.00002160477629387
```
Find a limit:
```
> series((sin(x) - x)/x^3, x, 0, 3)
-1/6 + x^2/120 + O(x^3)
```
#### Properties and relations
The coefficients are $f^{(k)}(a)/k!$:
```
> series(tan(x), x, 0, 8)
x + x^3/3 + 2*x^5/15 + 17*x^7/315 + O(x^8)
> subs(diff(tan(x), x, 7), x = 0)/7!
17/315
```

### See also
laurent, limit, diff, sum

## sum

`sum(e, k, a, b)` gives $\sum_{k=a}^{b} e$.

### Details
- `sum(xs)` adds the elements of a list, as `total` does, so that `xs |> sum` and `xs.sum` work.
- With numeric bounds and at most 2000 terms, the terms are added one by one, and the body is evaluated for each value of *k*, so it may contain calls such as `isprime(k)`.
- Otherwise, closed forms are used: **polynomial** summands by Faulhaber's formulas (sums of powers, through Bernoulli numbers), **geometric** summands $c\,r^k$, and, for $b = \infty$: convergent geometric series, $\sum_{k \ge 1} 1/k^p$ for even $p \le 8$ (values of $\zeta$), the same with alternating signs $(-1)^k$ or over odd $k$ only, the alternating harmonic series ($\log 2$), Leibniz's series $\sum_{k \ge 0} (-1)^k/(2k + 1) = \pi/4$ and its cube analogue, and the exponential series $\sum x^k/k!$. Constant factors are taken out first. A series whose terms do not tend to 0 gives $\pm\infty$.
- Sums without a closed form stay unevaluated.

### Examples
#### Basic examples
```
> sum(k^2, k, 1, n)
n*(n + 1)*(2*n + 1)/6
> sum(k, k, 1, 100)
5050
```
#### Scope
The elements of a list:
```
> sum([1, 2, 3, 4])
10
> range(10).map(k -> k^3).sum
3025
```
Geometric sums:
```
> sum(2^k, k, 0, n)
2^(n + 1) - 1
> sum(x^k, k, 0, n)
(x^(n + 1) - 1)/(x - 1)
```
Infinite series:
```
> sum(1/2^k, k, 0, oo)
2
> sum(1/k^2, k, 1, oo)
pi^2/6
> sum(x^k/k!, k, 0, oo)
exp(x)
```
Alternating series and odd terms:
```
> sum((-1)^(k + 1)/k^2, k, 1, oo)
pi^2/12
> sum((-1)^(k + 1)/k, k, 1, oo)
log(2)
> sum(1/(2k - 1)^2, k, 1, oo)
pi^2/8
> sum(4 (-1)^k/(2k + 1), k, 0, oo)
pi
```
Terms that need evaluation:
```
> sum(if(isprime(k), k, 0), k, 1, 100)
1060
```
Divergent series:
```
> sum(k, k, 1, oo)
oo
```
#### Applications
Faulhaber's formula for sums of fourth powers:
```
> factor(sum(k^4, k, 1, n))
n*(n + 1)*(2*n + 1)*(3*n^2 + 3*n - 1)/30
```
A Riemann sum and its limit:
```
> limit(sum(k^2, k, 1, n)/n^3, n, oo)
1/3
```
#### Possible issues
The harmonic series has no closed form, and diverges:
```
> sum(1/k, k, 1, n)
Sum(1/k, k, 1, n)
> sum(1/k, k, 1, oo)
oo
```

### See also
product, total, seq, series

## product

`product(e, k, a, b)` gives $\prod_{k=a}^{b} e$.

### Details
- `product(xs)` multiplies the elements of a list, so that `xs |> product` and `xs.product` work.
- With numeric bounds and at most 2000 factors, the factors are multiplied out, and the body is evaluated for each value of *k*. Otherwise the product stays unevaluated.
- Exact products of many fractions can have very large numerators and denominators; a float factor such as `4.0` keeps the computation in floating point.

### Examples
#### Basic examples
```
> product(k, k, 1, 10)
3628800
> product(1 - 1/k^2, k, 2, 50)
51/100
```
#### Scope
The elements of a list:
```
> product([2, 3, 7])
42
> range(5).product
120
```
Symbolic factors:
```
> expand(product(x - k, k, 1, 3))
x^3 - 6*x^2 + 11*x - 6
```
#### Applications
The Wallis product converges slowly to $\pi/2$:
```
> product(4.0 k^2/(4k^2 - 1), k, 1, 1000)
1.5704038730152
> N(pi/2)
1.5707963267949
```

### See also
sum, factorial, binomial
