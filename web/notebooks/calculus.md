# Calculus

An introduction to calculus in the notebook: limits, derivatives, Taylor series and integrals. Every result here is exact unless a float appears in the input. Press **Shift+Enter** to run a cell, or change one and watch the cells that depend on it update.

## Limits

The limit of $f(x)$ as $x \to a$ is the value $f(x)$ approaches, whether or not $f$ is defined at $a$. The classic example is $\frac{\sin x}{x}$, undefined at 0:

```cas
limit(sin(x)/x, x, 0)
```

Limits at infinity, and the definition of $e$:

```cas
limit((3x^2 + 1)/(x^2 - 5), x, oo)
limit((1 + 1/n)^n, n, oo)
```

A limit can depend on the side: $\frac1x$ jumps from $-\infty$ to $+\infty$ at 0.

```cas
limit(1/x, x, 0, "+")
limit(1/x, x, 0, "-")
```

## Derivatives

The derivative is a limit too: the slope of the chord between $x$ and $x + h$, as $h \to 0$.

```cas
limit(((x + h)^3 - x^3)/h, h, 0)
```

`diff` applies the rules: product, quotient and chain rule.

```cas
f(x) = x^2 sin(x)
diff(f(x), x)
```

```cas
diff(sin(x^2), x)
diff(x^x, x)
diff(atan(x), x, 3)
```

### Tangent lines

The tangent to $f$ at $a$ is $f(a) + f'(a)(x - a)$. Change `a` and the plot follows.

```cas
a = pi
tangent = f(a) + subs(diff(f(x), x), x = a) (x - a)
```

```cas
plot([f(x), tangent], x, -1, 4)
```

### Extrema

Critical points are where $g'(x) = 0$; the sign of $g''$ there tells a minimum from a maximum.

```cas
g(x) = x^3 - 6x^2 + 9x + 1
crit = solve(diff(g(x), x) = 0, x)
```

```cas
map(c -> [c, g(c), subs(diff(g(x), x, 2), x = c)], crit)
```

At $x = 1$, $g'' < 0$: a local maximum, $g(1) = 5$. At $x = 3$, $g'' > 0$: a local minimum, $g(3) = 1$.

```cas
plot(g(x), x, -0.5, 4.5)
```

## Taylor series

Near $a$, a smooth function is close to its Taylor polynomial $\sum_k \frac{f^{(k)}(a)}{k!}(x - a)^k$.

```cas
series(exp(x), x, 0, 8)
series(sqrt(1 + x), x, 0, 4)
series(tan(x), x, 0, 10)
```

The more terms, the wider the range where the polynomial follows the function:

```cas
plot([cos(x), 1 - x^2/2, 1 - x^2/2 + x^4/24, 1 - x^2/2 + x^4/24 - x^6/720], x, -2pi, 2pi)
```

Taylor series about another point, here $\log x$ about $x = 1$:

```cas
series(log(x), x, 1, 5)
```

## Integrals

### Antiderivatives

`integrate` finds antiderivatives, and `diff` checks them.

```cas
A = integrate(x^2 exp(x), x)
diff(A, x)
```

```cas
integrate(1/(x^3 + 1), x)
integrate(sin(x)^3, x)
```

### Riemann sums

The area under $x^2$ on $[0, 1]$, as the limit of the sum of $n$ rectangles of width $\frac1n$. The sum has a closed form in $n$:

```cas
R = sum((k/n)^2/n, k, 1, n)
limit(R, n, oo)
```

The same area, by the fundamental theorem of calculus:

```cas
integrate(x^2, x, 0, 1)
```

### The fundamental theorem

If $F(x) = \int_0^x f(t)\,dt$, then $F'(x) = f(x)$.

```cas
F(x) = integrate(cos(t)^2, t, 0, x)
diff(F(x), x)
```

That is $\cos^2 x$, written with the double angle: the difference simplifies to 0.

```cas
simplify(diff(F(x), x) - cos(x)^2)
```

### Improper integrals

Integrals over infinite ranges, such as the Gaussian integral:

```cas
integrate(exp(-x^2), x, -oo, oo)
integrate(1/x^2, x, 1, oo)
integrate(1/(1 + x^2), x, -oo, oo)
```

### Numerical integration

Some integrands, like $\sin(x^2)$, have no elementary antiderivative. `nintegrate` computes the value numerically.

```cas
integrate(sin(x^2), x)
nintegrate(sin(x^2), x, 0, 3)
```

## Applications

**Volume of a ball**: the slice at $x$ is a disc of radius $\sqrt{r^2 - x^2}$, so the volume is $\int_{-r}^{r} \pi (r^2 - x^2)\,dx$.

```cas
integrate(pi (r^2 - x^2), x, -r, r)
```

**Arc length**: the length of the curve $y = f(x)$ is $\int_a^b \sqrt{1 + f'(x)^2}\,dx$. For the parabola $y = x^2$ from 0 to 1:

```cas
L = integrate(sqrt(1 + diff(x^2, x)^2), x, 0, 1)
N(L)
```

**Series**: the sum of $\frac{1}{k^2}$ (the Basel problem, solved by Euler), and the harmonic series, which diverges.

```cas
sum(1/k^2, k, 1, oo)
sum(1/k, k, 1, oo)
sum(k^3, k, 1, n)
```
