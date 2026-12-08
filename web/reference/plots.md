# Plots

Plots are drawn in the notebook, below the input. `plot` draws functions of one variable, `listplot` draws points, and `cplot` draws functions of a complex variable by **domain colouring**.

A plot is interactive: drag to pan, scroll to zoom, double-click to go back to the start, and hover to read coordinates. The function is compiled to floating-point code and sampled at evenly spaced points, again whenever the view changes, so zooming in shows the detail. Where the curve jumps across the whole view, at a pole, the line is broken instead of drawn vertically.

```
> plot([sin(x), cos(x)], x, -2pi, 2pi)
(plot of sin(x), cos(x))
> listplot(seq(totient(n), n, 1, 100))
(plot of points)
> cplot((z^2 - 1)/(z^2 + 1), z)
(domain colouring of (z^2 - 1)/(z^2 + 1))
```

## plot

`plot(f, x, a, b)` plots *f* as a function of *x* from *a* to *b*.

`plot([f1, f2, …], x, a, b)` plots several functions together, in different colours.

`plot(f, x)` plots from $-10$ to $10$.

### Details
- *f* must depend only on *x*: other symbols need values first. Where *f* is undefined or not real, the curve is interrupted.
- The vertical range is chosen to show the interesting part of the curve, ignoring the values near poles.
- Functions you define can be plotted: `plot(f(x), x)`.

### Examples
#### Basic examples
```
> plot(sin(x), x, -pi, pi)
(plot of sin(x))
```
#### Scope
Several functions:
```
> plot([sin(x), cos(x)], x)
(plot of sin(x), cos(x))
```
Poles and discontinuities:
```
> plot(1/x, x, -1, 1)
(plot of 1/x)
> plot(tan(x), x, -pi, pi)
(plot of tan(x))
> plot(floor(x), x, -3, 3)
(plot of floor(x))
```
Functions you define:
```
> f(x) = x^3 - 3x
f(x) = x^3 - 3*x
> plot([f(x), diff(f(x), x)], x, -3, 3)
(plot of x^3 - 3*x, 3*x^2 - 3)
```
#### Applications
Compare a function with its Taylor polynomials:
```
> plot([cos(x), 1 - x^2/2, 1 - x^2/2 + x^4/24], x, -4, 4)
(plot of cos(x), 1 - x^2/2, x^4/24 - x^2/2 + 1)
```
#### Possible issues
Other symbols need values:
```
> plot(a x, x)
Error: plot: a*x depends on a besides x; give them values first
```

### See also
listplot, cplot

## listplot

`listplot(ys)` plots the values $y_1, y_2, \ldots$ as points at $x = 1, 2, \ldots$

`listplot([[x1, y1], [x2, y2], …])` plots points with the given coordinates.

`listplot([z1, z2, …])` plots complex numbers as points of the plane, $z$ at $(\operatorname{Re} z, \operatorname{Im} z)$.

### Details
- Values must be real numbers, except in a list of complex numbers; exact values are evaluated numerically.
- A list with at least one non-real number is drawn as points of the complex plane (real numbers in it lie on the horizontal axis), with the same scale on both axes so that circles stay round.
- `scatter` is an alias.

### Examples
#### Basic examples
```
> listplot(primes(100))
(plot of points)
```
#### Scope
Pairs of coordinates:
```
> listplot([[0, 1], [1, 3], [2, 2], [3, 5]])
(plot of points)
```
Exact values:
```
> listplot(seq(sqrt(k), k, 1, 20))
(plot of points)
```
Complex numbers, here the 12th roots of unity:
```
> listplot([exp(2pi I k/12) for k in 1..12])
(plot of points)
```
#### Applications
Euler's totient function:
```
> listplot(seq(totient(n), n, 1, 200))
(plot of points)
```
The iterates of the logistic map $x \mapsto 3.9x(1 - x)$, a chaotic sequence:
```
> listplot(nestlist(t -> 3.9 t (1 - t), 0.2, 100))
(plot of points)
```
The powers of a complex number of modulus less than 1 spiral into 0:
```
> listplot([(0.95 exp(0.3I))^k for k in 0..80])
(plot of points)
```

### See also
plot, seq, nestlist

## cplot

`cplot(f, z)` draws the function *f* of the complex variable *z* on the square $[-2, 2] \times [-2, 2]$, by domain colouring.

`cplot(f, z, a, b)` uses the square $[a, b] \times [a, b]$, and `cplot(f, z, a, b, c, d)` the rectangle $\operatorname{Re} z \in [a, b]$, $\operatorname{Im} z \in [c, d]$.

### Details
- Each point *z* of the plane is coloured by the value $f(z)$. The **hue** gives the argument of $f(z)$: red for positive reals, then yellow, green, cyan, blue and magenta as the argument turns. The **brightness** grows with the modulus, from dark near 0 to white near $\infty$, with a faint step each time $|f(z)|$ crosses a power of 2.
- **Zeros** are dark points where all the colours meet, in counterclockwise order (red, yellow, green, …); **poles** are bright points with the colours in the opposite order. A zero or pole of order $m$ shows the colour cycle $m$ times.
- *f* is compiled to complex floating-point code; it must depend only on *z*.
- `domain_plot` and `complexplot` are aliases.

### Examples
#### Basic examples
```
> cplot(sin(z), z)
(domain colouring of sin(z))
```
#### Scope
A rectangle:
```
> cplot(exp(z), z, -2, 2, -7, 7)
(domain colouring of exp(z))
```
Zeros and poles:
```
> cplot((z^2 - 1)/(z^2 + 1), z)
(domain colouring of (z^2 - 1)/(z^2 + 1))
```
A pole of order 3:
```
> cplot(1/z^3, z, -1, 1)
(domain colouring of 1/z^3)
```
#### Applications
The zeros of a polynomial, compared with `roots`:
```
> cplot(z^5 - z - 1, z)
(domain colouring of z^5 - z - 1)
> roots(z^5 - z - 1)
[1.16730397826142, 0.181232444469875 - 1.08395410131771*I, -0.764884433600585 - 0.352471546031726*I, -0.764884433600585 + 0.352471546031726*I, 0.181232444469875 + 1.08395410131771*I]
```
#### Neat examples
The gamma function, with its poles at $0, -1, -2, \ldots$:
```
> cplot(gamma(z), z, -4, 3, -2, 2)
(domain colouring of gamma(z))
```
An essential singularity:
```
> cplot(exp(1/z), z, -1, 1)
(domain colouring of exp(1/z))
```

### See also
plot, poles, roots, arg, abs
