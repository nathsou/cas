# Elementary functions

The elementary functions are powers and roots, the exponential and logarithm, the trigonometric and hyperbolic functions, and their inverses. Here they are **exact**: a function applied to an exact argument stays symbolic unless a simpler exact value is known, such as $\sin(\pi/6) = 1/2$ or $\log 1 = 0$. A float argument gives a float.

Automatic simplifications are those valid for every value of the variables: $\sin(-x) = -\sin x$, $\cos(x + \pi) = -\cos x$ and $e^{\log x} = x$ are applied, but $\log e^x = x$ and $\sqrt{x^2} = x$ are not, since they fail for some complex (or negative) *x*. Functions of complex numbers use their **principal branch**.

```
> [sin(pi/6), cos(pi/5), tan(pi/12)]
[1/2, sqrt(5)/4 + 1/4, 2 - sqrt(3)]
> sin(1)
sin(1)
> sin(1.0)
0.841470984807897
> log(-1)
I*pi
```

Also in this topic: functions that round to integers (`floor`, `ceil`, `round`, `trunc`), `sign`, and two special functions, `gamma` and `erf`.

## sqrt

`sqrt(x)` gives the principal square root of *x*.

### Details
- `sqrt(x)` is $x^{1/2}$. For a rational number, square factors are taken out: $\sqrt{12/49} = 2\sqrt 3/7$. Negative numbers give imaginary results.
- The principal square root has $\operatorname{Re}\sqrt z \ge 0$; for real $x \ge 0$ it is the nonnegative root.
- $\sqrt{x^2}$ is not simplified to *x* (it is $|x|$ for real *x*), but $(\sqrt x)^2 = x$ always.
- Floats give floats; `N` evaluates exact roots.

### Examples
#### Basic examples
```
> sqrt(8)
2*sqrt(2)
> sqrt(-4)
2*I
```
#### Scope
Rationals:
```
> sqrt(12/49)
2*sqrt(3)/7
```
Floats:
```
> sqrt(2.0)
1.4142135623731
```
Lists:
```
> sqrt([1, 2, 3, 4])
[1, sqrt(2), sqrt(3), 2]
```
#### Properties and relations
$(\sqrt x)^2 = x$, but $\sqrt{x^2}$ stays:
```
> sqrt(x)^2
x
> sqrt(x^2)
sqrt(x^2)
```
The derivative:
```
> diff(sqrt(x), x)
1/(2*sqrt(x))
```
#### Possible issues
Nested radicals are not denested:
```
> sqrt(3 + 2sqrt(2))
sqrt(2*sqrt(2) + 3)
> N(sqrt(3 + 2sqrt(2)) - (1 + sqrt(2)))
0.0
```

### See also
root, abs, N

## root

`root(x, n)` gives the *n*-th root $x^{1/n}$.

### Details
- The principal root: for negative *x* and odd *n*, the result is complex, not the real root. For example, $(-8)^{1/3} = 2(-1)^{1/3} = 1 + i\sqrt 3$.
- Perfect powers are simplified exactly.

### Examples
#### Basic examples
```
> root(27, 3)
3
> root(16, 4)
2
```
#### Scope
```
> root(x, 3)
x^(1/3)
> root(32/243, 5)
2/3
```
#### Possible issues
The cube root of a negative number is the principal, complex root:
```
> root(-8, 3)
2*(-1)^(1/3)
> N(root(-8, 3))
1.0 + 1.73205080756888*I
```
The 0-th root is undefined:
```
> root(2, 0)
Error: root: the 0-th root is undefined
```

### See also
sqrt, solve

## exp

`exp(x)` gives the exponential $e^x$.

### Details
- `exp(x)` is the power `E^x`; `E` is the base of the natural logarithm.
- Exact values: $e^0 = 1$, $e^{\log x} = x$, and $e^{i\theta}$ for angles with known sine and cosine, by Euler's formula.
- $e^{\infty} = \infty$ and $e^{-\infty} = 0$.

### Examples
#### Basic examples
```
> exp(1)
e
> exp(2.0)
7.38905609893065
```
#### Scope
Euler's identity:
```
> exp(I pi)
-1
> exp(I pi/2)
I
```
Inverse of `log`:
```
> exp(log(x))
x
> exp(2 log(x))
exp(2*log(x))
```
Limits:
```
> [exp(oo), exp(-oo)]
[oo, 0]
```
#### Properties and relations
$e^x$ is its own derivative:
```
> diff(exp(x), x)
exp(x)
> series(exp(x), x, 0, 5)
1 + x + x^2/2 + x^3/6 + x^4/24 + O(x^5)
```
The exponential series:
```
> sum(x^k/k!, k, 0, oo)
exp(x)
```
#### Possible issues
`log(exp(x))` is not simplified to *x*: it is wrong for complex *x* with $|\operatorname{Im} x| > \pi$:
```
> log(exp(x))
log(exp(x))
> log(exp(3 I pi))
I*pi
```

### See also
log, E, expand_complex, powsimp

## log

`log(x)` gives the natural logarithm of *x*.

`log(x, b)` gives the logarithm of *x* in base *b*.

### Details
- The principal branch, with imaginary part in $(-\pi, \pi]$: $\log(-1) = i\pi$.
- $\log 1 = 0$, $\log 0 = -\infty$, $\log e^n = n$, and $\log(1/n) = -\log n$. Other integers stay as they are: $\log 8$ is not rewritten as $3\log 2$ (`expand_log` does that).
- `log(x, b)` is $\log x / \log b$, exact when *x* is a power of *b*.
- `ln` is a synonym.

### Examples
#### Basic examples
```
> log(E^2)
2
> log(8, 2)
3
> log(2.0)
0.693147180559945
```
#### Scope
Negative and complex arguments:
```
> log(-1)
I*pi
> log(I)
I*pi/2
> log(-2)
log(2) + I*pi
```
Bases:
```
> log(100, 10)
2
> log(x, 2)
log(x)/log(2)
```
#### Properties and relations
Expand and combine logarithms:
```
> expand_log(log(8 x^2))
3*log(2) + 2*log(x)
> logcombine(log(x) + 2 log(y))
log(x*y^2)
```
The derivative and the integral:
```
> diff(log(x), x)
1/x
> integrate(log(x), x)
x*log(x) - x
```
#### Possible issues
$\log(x^2) = 2\log x$ only for positive *x*, so it is not applied automatically:
```
> log(x^2)
log(x^2)
```

### See also
ln, exp, expand_log, logcombine

## ln

`ln(x)` gives the natural logarithm of *x*. It is the same function as `log`.

### Details
- See `log` for the details. Results are printed with `log`.

### Examples
#### Basic examples
```
> ln(E^2)
2
> ln(x)
log(x)
```

### See also
log, exp

## sin

`sin(x)` gives the sine of *x*, in radians.

### Details
- Exact values at the multiples of $\pi/12$, $\pi/10$ and $\pi/8$, with radicals: $\sin(\pi/12) = (\sqrt 6 - \sqrt 2)/4$, $\sin(\pi/10) = (\sqrt 5 - 1)/4$, $\sin(\pi/8) = \sqrt{2 - \sqrt 2}/2$.
- Symmetries applied automatically: $\sin(-x) = -\sin x$, and shifts by multiples of $\pi/2$: $\sin(x + \pi) = -\sin x$, $\sin(\pi/2 - x) = \cos x$.
- $\sin(\arcsin x) = x$. At $\pm\infty$ the result is the interval of values `AccumBounds(-1, 1)`.

### Examples
#### Basic examples
```
> sin(pi/6)
1/2
> sin(1.0)
0.841470984807897
```
#### Scope
Exact values:
```
> seq(sin(k pi/12), k, 0, 6)
[0, -sqrt(2)/4 + sqrt(6)/4, 1/2, sqrt(2)/2, sqrt(3)/2, sqrt(2)/4 + sqrt(6)/4, 1]
> sin(pi/5)
sqrt(10 - 2*sqrt(5))/4
> sin(3pi/8)
sqrt(sqrt(2) + 2)/2
```
Symmetries:
```
> sin(-x)
-sin(x)
> sin(x + pi)
-sin(x)
> sin(pi/2 - x)
cos(x)
```
#### Properties and relations
Derivative, integral and series:
```
> diff(sin(x), x)
cos(x)
> integrate(sin(x)^2, x)
x/2 - sin(2*x)/4
> series(sin(x), x, 0, 8)
x - x^3/6 + x^5/120 - x^7/5040 + O(x^8)
```
The Pythagorean identity and the double angle formula:
```
> simplify(sin(x)^2 + cos(x)^2)
1
> expand_trig(sin(2x))
2*cos(x)*sin(x)
```
#### Neat examples
$\lim_{x\to 0}\sin(x)/x = 1$:
```
> limit(sin(x)/x, x, 0)
1
```

### See also
cos, tan, asin, expand_trig, trigsimp

## cos

`cos(x)` gives the cosine of *x*, in radians.

### Details
- Exact values at the multiples of $\pi/12$, $\pi/10$ and $\pi/8$, as for `sin`, since $\cos x = \sin(x + \pi/2)$. For example $\cos(\pi/5) = (1 + \sqrt 5)/4$, half the golden ratio.
- Even: $\cos(-x) = \cos x$; shifts by multiples of $\pi/2$ are applied.

### Examples
#### Basic examples
```
> cos(pi/4)
sqrt(2)/2
> cos(1.0)
0.54030230586814
```
#### Scope
```
> seq(cos(k pi/5), k, 0, 5)
[1, sqrt(5)/4 + 1/4, sqrt(5)/4 - 1/4, 1/4 - sqrt(5)/4, -sqrt(5)/4 - 1/4, -1]
> cos(pi/8)
sqrt(sqrt(2) + 2)/2
> cos(-x)
cos(x)
> cos(x + pi/2)
-sin(x)
```
#### Properties and relations
```
> diff(cos(x), x)
-sin(x)
> series(cos(x), x, 0, 8)
1 - x^2/2 + x^4/24 - x^6/720 + O(x^8)
> expand_trig(cos(3x))
cos(x)^3 - 3*cos(x)*sin(x)^2
```
#### Applications
The vertices of a regular pentagon:
```
> seq([cos(2 pi k/5), sin(2 pi k/5)], k, 0, 4)
[[1, 0], [sqrt(5)/4 - 1/4, sqrt(2*sqrt(5) + 10)/4], [-sqrt(5)/4 - 1/4, sqrt(10 - 2*sqrt(5))/4], [-sqrt(5)/4 - 1/4, -sqrt(10 - 2*sqrt(5))/4], [sqrt(5)/4 - 1/4, -sqrt(2*sqrt(5) + 10)/4]]
```

### See also
sin, sec, acos, expand_trig

## tan

`tan(x)` gives the tangent $\sin x/\cos x$.

### Details
- Exact values at the multiples of $\pi/12$ and $\pi/8$, such as $\tan(\pi/12) = 2 - \sqrt 3$ and $\tan(\pi/8) = \sqrt 2 - 1$. At odd multiples of $\pi/2$ the tangent is infinite: complex infinity, `zoo`.
- Odd, with period $\pi$.

### Examples
#### Basic examples
```
> tan(pi/3)
sqrt(3)
> tan(pi/12)
2 - sqrt(3)
```
#### Scope
```
> seq(tan(k pi/8), k, 0, 4)
[0, sqrt(2) - 1, 1, sqrt(2) + 1, zoo]
> tan(-x)
-tan(x)
> tan(1.0)
1.5574077246549
```
#### Properties and relations
```
> diff(tan(x), x)
tan(x)^2 + 1
> integrate(tan(x), x)
-log(cos(x))
> series(tan(x), x, 0, 8)
x + x^3/3 + 2*x^5/15 + 17*x^7/315 + O(x^8)
```

### See also
cot, atan, atan2, sin, cos

## cot

`cot(x)` gives the cotangent $\cos x/\sin x = 1/\tan x$.

### Details
- Exact values at the multiples of $\pi/12$ and $\pi/8$; infinite at the multiples of $\pi$.

### Examples
#### Basic examples
```
> cot(pi/4)
1
> cot(pi/12)
sqrt(3) + 2
```
#### Scope
```
> cot(0)
zoo
> cot(-x)
-cot(x)
```
#### Properties and relations
```
> diff(cot(x), x)
-cot(x)^2 - 1
> integrate(cot(x), x)
log(sin(x))
> laurent(cot(x), x, 0, 6)
1/x - x/3 - x^3/45 - 2*x^5/945 + O(x^6)
```

### See also
tan, csc

## sec

`sec(x)` gives the secant $1/\cos x$.

### Details
- Exact values at the multiples of $\pi/12$ and $\pi/8$; infinite at the odd multiples of $\pi/2$.

### Examples
#### Basic examples
```
> sec(pi/3)
2
> sec(pi/12)
sqrt(6) - sqrt(2)
```
#### Properties and relations
```
> diff(sec(x), x)
sec(x)*tan(x)
> integrate(sec(x), x)
log(sec(x) + tan(x))
> simplify(sec(x)^2 - tan(x)^2)
1
```

### See also
cos, csc, tan

## csc

`csc(x)` gives the cosecant $1/\sin x$.

### Details
- Exact values at the multiples of $\pi/12$ and $\pi/8$; infinite at the multiples of $\pi$.

### Examples
#### Basic examples
```
> csc(pi/2)
1
> csc(pi/8)
sqrt(2*sqrt(2) + 4)
```
#### Properties and relations
```
> diff(csc(x), x)
-cot(x)*csc(x)
> integrate(csc(x), x)
-log(cot(x) + csc(x))
```

### See also
sin, sec, cot

## asin

`asin(x)` gives the inverse sine $\arcsin x$, in $[-\pi/2, \pi/2]$ for $x \in [-1, 1]$.

### Details
- Exact for the sines of the angles that `sin` knows exactly: $\arcsin(1/2) = \pi/6$, $\arcsin((\sqrt 5 - 1)/4) = \pi/10$.
- Odd. For $|x| > 1$ the result is complex (principal branch).
- $\sin(\arcsin x) = x$, but $\arcsin(\sin x) = x$ only for $x \in [-\pi/2, \pi/2]$, so it is not applied.

### Examples
#### Basic examples
```
> asin(1/2)
pi/6
> asin(sqrt(3)/2)
pi/3
```
#### Scope
```
> asin(sin(pi/5))
pi/5
> asin(-1)
-pi/2
> N(asin(2))
1.5707963267949 - 1.31695789692482*I
```
#### Properties and relations
```
> diff(asin(x), x)
1/sqrt(1 - x^2)
> series(asin(x), x, 0, 8)
x + x^3/6 + 3*x^5/40 + 5*x^7/112 + O(x^8)
> sin(asin(x))
x
```
#### Possible issues
$\arcsin(\sin x) \ne x$ outside $[-\pi/2, \pi/2]$:
```
> asin(sin(3))
asin(sin(3))
> N(asin(sin(3)))
0.141592653589793
```

### See also
sin, acos, atan

## acos

`acos(x)` gives the inverse cosine $\arccos x$, in $[0, \pi]$ for $x \in [-1, 1]$.

### Details
- $\arccos x = \pi/2 - \arcsin x$; exact where `asin` is. For negative arguments, $\arccos(-x) = \pi - \arccos x$.
- $\cos(\arccos x) = x$.

### Examples
#### Basic examples
```
> acos(0)
pi/2
> acos(-1/2)
2*pi/3
```
#### Scope
```
> acos(-1)
pi
> acos(sqrt(2)/2)
pi/4
> acos(cos(pi/8))
pi/8
```
#### Properties and relations
```
> diff(acos(x), x)
-1/sqrt(1 - x^2)
> diff(acos(x) + asin(x), x)
0
> acos(0.3) + asin(0.3)
1.5707963267949
```

### See also
cos, asin, atan

## atan

`atan(x)` gives the inverse tangent $\arctan x$, in $(-\pi/2, \pi/2)$.

### Details
- Exact for the tangents of the multiples of $\pi/12$ and $\pi/8$: $\arctan(2 - \sqrt 3) = \pi/12$. $\arctan(\pm\infty) = \pm\pi/2$.
- Odd. $\tan(\arctan x) = x$.
- For the angle of a point $(x, y)$ in the whole plane, use `atan2`.

### Examples
#### Basic examples
```
> atan(1)
pi/4
> atan(-sqrt(3))
-pi/3
```
#### Scope
```
> atan(2 - sqrt(3))
pi/12
> atan(oo)
pi/2
> atan(1.0)
0.785398163397448
```
#### Properties and relations
```
> diff(atan(x), x)
1/(x^2 + 1)
> integrate(1/(1 + x^2), x)
atan(x)
> series(atan(x), x, 0, 8)
x - x^3/3 + x^5/5 - x^7/7 + O(x^8)
```
#### Neat examples
Machin's formula, $\pi/4 = 4\arctan(1/5) - \arctan(1/239)$:
```
> N(4 (4 atan(1/5) - atan(1/239)))
3.14159265358979
```

### See also
atan2, tan, asin

## atan2

`atan2(y, x)` gives the angle of the point $(x, y)$: the argument of $x + iy$, in $(-\pi, \pi]$.

### Details
- Unlike $\arctan(y/x)$, `atan2` takes the quadrant into account. Note the order of the arguments: *y* first, as in most programming languages.
- Exact where the ratio $y/x$ has a known arctangent. `atan2(0, 0)` stays unevaluated.

### Examples
#### Basic examples
```
> atan2(1, -1)
3*pi/4
```
#### Scope
All four quadrants:
```
> [atan2(1, 1), atan2(1, -1), atan2(-1, -1), atan2(-1, 1)]
[pi/4, 3*pi/4, -3*pi/4, -pi/4]
> atan2(0, -1)
pi
> atan2(3, 4)
atan(3/4)
```
#### Properties and relations
`atan2` is the argument of $x + iy$:
```
> arg(-1 - I)
-3*pi/4
> atan2(-1, -1)
-3*pi/4
```
Its partial derivatives:
```
> diff(atan2(y, x), x)
-y/(x^2 + y^2)
> diff(atan2(y, x), y)
x/(x^2 + y^2)
```

### See also
atan, arg, polar

## sinh

`sinh(x)` gives the hyperbolic sine $(e^x - e^{-x})/2$.

### Details
- Odd. $\sinh 0 = 0$, $\sinh(\pm\infty) = \pm\infty$, $\sinh(\operatorname{asinh} x) = x$.
- `trig_to_exp` rewrites it with exponentials.

### Examples
#### Basic examples
```
> sinh(0)
0
> sinh(1.0)
1.1752011936438
```
#### Scope
```
> sinh(-x)
-sinh(x)
> sinh(asinh(x))
x
> trig_to_exp(sinh(x))
exp(x)/2 - 1/(2*exp(x))
```
#### Properties and relations
```
> diff(sinh(x), x)
cosh(x)
> series(sinh(x), x, 0, 8)
x + x^3/6 + x^5/120 + x^7/5040 + O(x^8)
> simplify(cosh(x)^2 - sinh(x)^2)
1
```

### See also
cosh, tanh, asinh, trig_to_exp

## cosh

`cosh(x)` gives the hyperbolic cosine $(e^x + e^{-x})/2$.

### Details
- Even. $\cosh 0 = 1$, $\cosh(\pm\infty) = \infty$, $\cosh(\operatorname{acosh} x) = x$.

### Examples
#### Basic examples
```
> cosh(0)
1
> cosh(1.0)
1.54308063481524
```
#### Scope
```
> cosh(-x)
cosh(x)
> trig_to_exp(cosh(x))
exp(x)/2 + 1/(2*exp(x))
```
#### Properties and relations
```
> diff(cosh(x), x)
sinh(x)
> series(cosh(x), x, 0, 8)
1 + x^2/2 + x^4/24 + x^6/720 + O(x^8)
```
#### Applications
A hanging chain takes the shape of a catenary $y = a\cosh(x/a)$. Its length between $-1$ and $1$, for $a = 1$, is $\int_{-1}^{1}\sqrt{1 + \sinh^2 x}\,dx = \int_{-1}^{1}\cosh x\,dx = 2\sinh 1$:
```
> nintegrate(sqrt(1 + diff(cosh(x), x)^2), x, -1, 1)
2.3504023872876
> integrate(cosh(x), x, -1, 1)
2*sinh(1)
> N(2 sinh(1))
2.3504023872876
```

### See also
sinh, tanh, acosh

## tanh

`tanh(x)` gives the hyperbolic tangent $\sinh x/\cosh x$.

### Details
- Odd. $\tanh 0 = 0$, $\tanh(\pm\infty) = \pm 1$, $\tanh(\operatorname{atanh} x) = x$.

### Examples
#### Basic examples
```
> tanh(0)
0
> tanh(1.0)
0.761594155955765
```
#### Scope
```
> tanh(oo)
1
> tanh(-x)
-tanh(x)
```
#### Properties and relations
```
> diff(tanh(x), x)
1 - tanh(x)^2
> series(tanh(x), x, 0, 8)
x - x^3/3 + 2*x^5/15 - 17*x^7/315 + O(x^8)
```

### See also
sinh, cosh, atanh

## asinh

`asinh(x)` gives the inverse hyperbolic sine $\log(x + \sqrt{x^2 + 1})$.

### Details
- Odd, defined for every real *x*. $\operatorname{asinh} 0 = 0$.

### Examples
#### Basic examples
```
> asinh(0)
0
> N(asinh(1))
0.881373587019543
```
#### Properties and relations
```
> diff(asinh(x), x)
1/sqrt(x^2 + 1)
> integrate(1/sqrt(x^2 + 1), x)
asinh(x)
```

### See also
sinh, acosh, atanh

## acosh

`acosh(x)` gives the inverse hyperbolic cosine $\log(x + \sqrt{x^2 - 1})$, real for $x \ge 1$.

### Details
- $\operatorname{acosh} 1 = 0$. For $x < 1$ the result is complex.

### Examples
#### Basic examples
```
> acosh(1)
0
> N(acosh(2))
1.31695789692482
```
#### Properties and relations
```
> diff(acosh(x), x)
1/sqrt(x^2 - 1)
> cosh(acosh(x))
x
```

### See also
cosh, asinh

## atanh

`atanh(x)` gives the inverse hyperbolic tangent $\frac12\log\frac{1 + x}{1 - x}$, real for $|x| < 1$.

### Details
- Odd. $\operatorname{atanh} 0 = 0$ and $\operatorname{atanh}(\pm 1) = \pm\infty$.

### Examples
#### Basic examples
```
> atanh(0)
0
> N(atanh(1/2))
0.549306144334055
```
#### Scope
```
> atanh(1)
oo
```
#### Properties and relations
```
> diff(atanh(x), x)
1/(1 - x^2)
> series(atanh(x), x, 0, 8)
x + x^3/3 + x^5/5 + x^7/7 + O(x^8)
```

### See also
tanh, asinh

## floor

`floor(x)` gives the largest integer $\le x$, as an exact integer.

### Details
- Exact for integers, rationals and floats (a float is converted to the exact rational it stores first).
- For a closed real expression such as $\pi$ or $\sqrt{1000}$, the value is decided numerically, but only when it is not within a relative $10^{-9}$ of an integer; otherwise the call stays unevaluated rather than risk a wrong answer.
- Threads over lists. In plots and compiled code, floats are used.

### Examples
#### Basic examples
```
> floor(2.7)
2
> floor(-2.7)
-3
```
#### Scope
```
> floor(7/2)
3
> floor(pi)
3
> floor(sqrt(1000))
31
> floor(10^30/7)
142857142857142857142857142857
> floor([1.5, 2.5, -0.5])
[1, 2, -1]
```
#### Applications
The number of digits of $2^{100}$:
```
> floor(log(2^100, 10)) + 1
31
> length(digits(2^100))
31
```
#### Properties and relations
`floor` and `ceil` differ by 1 at non-integers:
```
> ceil(7/2) - floor(7/2)
1
```
#### Possible issues
Closed expressions that are integers, or very close to one, are not decided:
```
> floor(log(1000)/log(10))
floor(log(1000)/log(10))
> floor(log(1000, 10))
3
```

### See also
ceil, round, trunc, mod

## ceil

`ceil(x)` gives the smallest integer $\ge x$, as an exact integer.

### Details
- As `floor`, exact for numbers and decided numerically for closed real expressions away from integers.

### Examples
#### Basic examples
```
> ceil(7/2)
4
> ceil(-7/2)
-3
```
#### Scope
```
> ceil(2.1)
3
> ceil(E^3)
21
```
#### Properties and relations
$\lceil x\rceil = -\lfloor -x\rfloor$:
```
> [ceil(17/5), -floor(-17/5)]
[4, 4]
```

### See also
floor, round, trunc

## round

`round(x)` gives the integer nearest to *x*, as an exact integer. Halves are rounded away from zero.

### Details
- $\operatorname{round}(2.5) = 3$ and $\operatorname{round}(-2.5) = -3$. (Some systems round halves to even instead.)
- Closed real expressions are decided numerically, away from half-integers.

### Examples
#### Basic examples
```
> round(2.5)
3
> round(-2.5)
-3
```
#### Scope
```
> round(7/2)
4
> round(1000 pi)
3142
> round([0.4, 0.5, 0.6])
[0, 1, 1]
```
#### Applications
Round to 3 decimals:
```
> round(1000 sqrt(2))/1000
707/500
```

### See also
floor, ceil, trunc, N

## trunc

`trunc(x)` gives the integer part of *x*, rounding toward zero, as an exact integer.

### Details
- $\operatorname{trunc}(x) = \lfloor x\rfloor$ for $x \ge 0$ and $\lceil x\rceil$ for $x < 0$.

### Examples
#### Basic examples
```
> trunc(-2.7)
-2
> trunc(7/2)
3
```
#### Properties and relations
```
> [trunc(-7/2), floor(-7/2), ceil(-7/2)]
[-3, -4, -3]
```
The fractional part:
```
> x0 = 13/4
x0 = 13/4
> x0 - trunc(x0)
1/4
```

### See also
floor, ceil, round

## sign

`sign(x)` gives the sign of the real number *x*: $-1$, $0$ or $1$.

### Details
- Exact for numbers; closed real expressions such as $1 - \sqrt 2$ are decided numerically.
- `sign(x)` is the derivative of `abs(x)`; its own derivative is taken to be 0.

### Examples
#### Basic examples
```
> sign(-5)
-1
> sign(0)
0
```
#### Scope
```
> sign(1 - sqrt(2))
-1
> sign(E - 3)
-1
> sign([-2, 0, 3.5])
[-1, 0, 1.0]
```
#### Properties and relations
$x = \operatorname{sign}(x)|x|$:
```
> sign(-7) abs(-7)
-7
> diff(abs(x), x)
sign(x)
```

### See also
abs, diff

## gamma

`gamma(x)` gives Euler's gamma function $\Gamma(x) = \int_0^\infty t^{x-1}e^{-t}\,dt$.

### Details
- $\Gamma(n) = (n-1)!$ for positive integers; the poles at $0, -1, -2, \ldots$ give complex infinity.
- Exact at half-integers: $\Gamma(1/2) = \sqrt\pi$, $\Gamma(n + 1/2) = \frac{(2n)!}{4^n n!}\sqrt\pi$ and $\Gamma(1/2 - n) = \frac{(-4)^n n!}{(2n)!}\sqrt\pi$.
- Floats and complex floats are evaluated with the Lanczos approximation (about 15 digits), using the reflection formula $\Gamma(x)\Gamma(1 - x) = \pi/\sin(\pi x)$ for $\operatorname{Re} x < 1/2$.
- `factorial(x)` is $\Gamma(x + 1)$.

### Examples
#### Basic examples
```
> gamma(5)
24
> gamma(1/2)
sqrt(pi)
```
#### Scope
```
> gamma(-1/2)
-2*sqrt(pi)
> gamma(0)
zoo
> gamma(2.5)
1.32934038817914
> N(gamma(I))
-0.15494982830181 - 0.498015668118356*I
```
#### Properties and relations
The derivative involves the digamma function:
```
> diff(gamma(x), x)
gamma(x)*digamma(x)
```
The integral definition:
```
> integrate(t^4 exp(-t), t, 0, oo)
24
> gamma(5)
24
```
#### Possible issues
Other rational arguments stay unevaluated:
```
> gamma(1/3)
gamma(1/3)
> N(gamma(1/3))
2.67893853470775
```

### See also
factorial, binomial, erf, beta, digamma

## erf

`erf(x)` gives the error function $\frac{2}{\sqrt\pi}\int_0^x e^{-t^2}\,dt$.

### Details
- Odd. $\operatorname{erf} 0 = 0$ and $\operatorname{erf}(\pm\infty) = \pm 1$.
- Floats are evaluated numerically to about 15 digits.
- `integrate` gives `erf` for Gaussian integrands.

### Examples
#### Basic examples
```
> N(erf(1))
0.842700792949715
> erf(0.5)
0.520499877813047
```
#### Scope
```
> erf(0)
0
> erf(oo)
1
> erf(-x)
-erf(x)
```
#### Properties and relations
```
> diff(erf(x), x)
2/(sqrt(pi)*exp(x^2))
> integrate(exp(-x^2), x)
sqrt(pi)*erf(x)/2
> integrate(exp(-x^2), x, 0, oo)
sqrt(pi)/2
```
#### Applications
The probability that a normal variable falls within one standard deviation of its mean, $\operatorname{erf}(1/\sqrt 2)$:
```
> N(erf(1/sqrt(2)))
0.682689492137086
```

### See also
gamma, integrate, exp
