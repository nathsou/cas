# Finding roots numerically

Most equations have no solution in closed form: already $x^5 - x - 1 = 0$ cannot be solved in radicals. Numerical methods build a sequence of approximations that converges to a root. This notebook compares four of them, on the equation Newton himself used as an example:
$$f(x) = x^3 - 2x - 5 = 0.$$

```cas
f(x) = x^3 - 2x - 5
plot(f(x), x, -3, 3)
```

There is one real root, between 2 and 3: $f(2) < 0 < f(3)$.

```cas
[f(2), f(3)]
```

## Bisection

If $f(a)$ and $f(b)$ have opposite signs, $f$ has a root in $[a, b]$ (the intermediate value theorem). Halve the interval and keep the half where the sign changes:

```cas
mid(s) = (s[1] + s[2])/2
bisect(s) = if(f(s[1]) f(mid(s)) <= 0, [s[1], mid(s)], [mid(s), s[2]])
nestlist(bisect, [2.0, 3.0], 6)
```

Each step gains one binary digit: the error is divided by 2. Reaching $10^{-12}$ from an interval of length 1 takes about $\log_2 10^{12} \approx 40$ steps.

```cas
while(s -> s[2] - s[1] > 1e-12, bisect, [2.0, 3.0])
```

Slow, but it cannot fail once the signs differ.

## Newton's method

Replace $f$ by its tangent at $x_n$ and take the root of the tangent:
$$x_{n+1} = x_n - \frac{f(x_n)}{f'(x_n)}.$$

```cas
df(x) = diff(f(x), x)
newton(t) = t - f(t)/df(t)
nestlist(newton, 2.0, 5)
```

From the third step on, the number of correct digits **doubles** at each step: the convergence is **quadratic**, $e_{n+1} \approx C e_n^2$ with $C = \frac{f''(r)}{2f'(r)}$.

Exact arithmetic shows it best. Newton's method for $x^2 = 2$ is the Babylonian method $x \mapsto \frac12\left(x + \frac2x\right)$, and its iterates are fractions:

```cas
babylon = nestlist(t -> (t + 2/t)/2, 1, 6)
```

The error $x_n^2 - 2$ squares at each step: $10^{-6}$, $10^{-12}$, $10^{-24}$, $10^{-49}$.

```cas
N(map(t -> t^2 - 2, babylon))
```

### When Newton's method fails

Started at 0 on $x^3 - 2x + 2$, the iterates cycle between 0 and 1 forever:

```cas
nestlist(t -> t - (t^3 - 2t + 2)/(3t^2 - 2), 0, 6)
```

Near a point where $f' = 0$ the tangent is almost flat and the next iterate is thrown far away. `nsolve` guards against this by halving any step that does not decrease $|f|$ (a damped Newton method).

### Newton's fractal

In the complex plane, Newton's method for $z^3 = 1$ converges to one of the three cube roots of unity, depending on the starting point. Colouring each starting point by where it lands after four steps shows the three **basins of attraction**, with a fractal boundary: near the boundary, the slightest change in $z_0$ changes the root.

```cas
cplot(nest(t -> t - (t^3 - 1)/(3t^2), z, 4), z)
```

## The secant method

Newton needs the derivative. The secant method replaces the tangent by the line through the last two iterates:
$$x_{n+1} = x_n - f(x_n)\,\frac{x_n - x_{n-1}}{f(x_n) - f(x_{n-1})}.$$

```cas
secant(p) = [p[2], p[2] - f(p[2]) (p[2] - p[1])/(f(p[2]) - f(p[1]))]
map(last, nestlist(secant, [2.0, 3.0], 7))
```

Its order of convergence is the golden ratio, $\varphi \approx 1.618$: between bisection and Newton, but each step needs only one new value of $f$.

## Fixed-point iteration

To solve $x = g(x)$, iterate $g$. For $\cos x = x$, press the cosine key on a calculator again and again:

```cas
nestlist(cos, 1.0, 8)
dottie = nest(cos, 1.0, 100)
```

The iteration converges because $|g'| < 1$ near the fixed point, here $|\sin(0.739)| \approx 0.67$: the error is multiplied by about 0.67 at each step. That is **linear** convergence, like bisection.

```cas
N(abs(sin(dottie)))
```

## Comparing the methods

The error after each step, for each method, starting from $[2, 3]$ (or 2 for Newton):

```cas
r = nsolve(f(x), x, 2)
errs(xs) = map(t -> abs(t - r), xs)
eb = errs(map(mid, nestlist(bisect, [2.0, 3.0], 8)))
en = errs(nestlist(newton, 2.0, 5))
es = errs(map(last, nestlist(secant, [2.0, 3.0], 7)))
```

On a logarithmic scale, bisection is a straight line, while Newton and the secant method plunge:

```cas
listplot(map(e -> log(max(e, 1e-16))/log(10), eb))
listplot(map(e -> log(max(e, 1e-16))/log(10), en))
```

## Built-in solvers

`nsolve` uses the damped Newton method, or bisection safeguarded Newton when given a bracket:

```cas
nsolve(x^3 - 2x - 5, x, 2)
nsolve(x^3 - 2x - 5, x, [2, 3])
nsolve(cos(x) = x, x, 1)
```

`roots` finds all the roots of a polynomial at once, complex ones included, with the Aberth–Ehrlich method:

```cas
roots(x^5 - x - 1)
roots(x^3 - 2x - 5)
```
