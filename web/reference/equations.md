# Equations

An equation is written with `=` (or `==`) inside an expression: `x^2 = 4`. Where a function expects an equation, a plain expression *e* stands for $e = 0$.

`solve` finds exact solutions by algebra: factoring, formulas for polynomials, inverting functions, and elimination for systems. `nsolve` finds one numerical root near a starting point, and `roots` finds every root of a polynomial numerically.

```
> solve(x^2 - 3x + 2 = 0, x)
[1, 2]
> nsolve(cos(x) = x, x, 1)
0.739085133215161
> roots(x^5 - x - 1)
[1.16730397826142, 0.181232444469875 - 1.08395410131771*I, -0.764884433600585 - 0.352471546031726*I, -0.764884433600585 + 0.352471546031726*I, 0.181232444469875 + 1.08395410131771*I]
```

## solve

`solve(eq, x)` gives the list of solutions of the equation *eq* for *x*.

`solve([eq1, eq2, …], [x, y, …])` solves a system of equations; each solution is a list of equations `[x = …, y = …]`.

`solve(eq)` solves for the only variable of *eq*.

### Details
- The equation is brought to the form $p/q = 0$; solutions where the denominator $q$ vanishes are discarded.
- **Polynomials** are factored over $\mathbb{Q}$ first, and each factor is solved: degree 1 and 2 by formulas (with symbolic coefficients too), $x^n = c$ by the $n$-th roots of $c$, and other irreducible factors with numeric coefficients numerically (as floats, with the Aberth method of `roots`).
- **Polynomials in a function of x**, such as $e^{2x} - 3e^x + 2$, are solved for that function, then inverted.
- **Inversion**: when *x* occurs in a single place, the equation is undone layer by layer, through $+$, $\times$, powers, `exp`, `log`, trigonometric, hyperbolic and inverse functions, and `abs`.
- Solutions are principal: `sin(x) = 1/2` gives $\pi/6$ and $5\pi/6$, not every $\pi/6 + 2k\pi$. Powers give all branches: $x^2 = a$ gives $\pm\sqrt{a}$.
- Solutions are complex in general. Real numerical solutions come first, in increasing order.
- **Systems**: linear systems are solved by Gaussian elimination, with free parameters when the solution is not unique. Other systems are solved by substitution, eliminating at each step the variable of lowest degree, and by resultants when only high degrees remain.
- An equation without solutions gives `[]`; an error says that no method applies.

### Examples
#### Basic examples
```
> solve(x^2 - 3x + 2 = 0, x)
[1, 2]
> solve(x^2 + 1 = 0, x)
[-I, I]
```
#### Scope
Symbolic coefficients:
```
> solve(a x^2 + b x + c = 0, x)
[-(b + sqrt(b^2 - 4*a*c))/(2*a), -(b - sqrt(b^2 - 4*a*c))/(2*a)]
> solve(x^2 + y^2 = 1, y)
[-sqrt(4 - 4*x^2)/2, sqrt(4 - 4*x^2)/2]
```
Higher degrees: rational roots exactly, the others numerically:
```
> solve(x^3 - 6x^2 + 11x - 6, x)
[1, 2, 3]
> solve(x^3 - 2x - 5, x)
[2.09455148154233, -1.04727574077116 - 1.13593988908893*I, -1.04727574077116 + 1.13593988908893*I]
```
Roots of unity:
```
> solve(x^4 = 1, x)
[-1, 1, -I, I]
```
Exponentials, logarithms and powers:
```
> solve(exp(2x) - 3exp(x) + 2, x)
[0, log(2)]
> solve(log(x) = 2, x)
[exp(2)]
> solve(2^x = 8, x)
[log(8)/log(2)]
```
Trigonometric equations:
```
> solve(sin(x) = 1/2, x)
[pi/6, 5*pi/6]
> solve(cos(x)^2 - cos(x), x)
[0, pi/2, 3*pi/2, 2*pi]
```
Absolute values:
```
> solve(abs(x - 1) = 2, x)
[-1, 3]
```
Linear systems:
```
> solve([2x + y = 5, x - y = 1], [x, y])
[[x = 2, y = 1]]
> solve([x + y + z = 6, x - y = 0, x + 2y - z = 0], [x, y, z])
[[x = 6/5, y = 6/5, z = 18/5]]
```
Underdetermined and inconsistent systems:
```
> solve([x + y = 1], [x, y])
[[x = 1 - y]]
> solve([x + y = 1, x + y = 2], [x, y])
[]
```
Nonlinear systems:
```
> solve([x^2 + y^2 = 5, x y = 2], [x, y])
[[x = -1, y = -2], [x = -2, y = -1], [x = 2, y = 1], [x = 1, y = 2]]
> solve([y = x^2, y = x + 2], [x, y])
[[x = -1, y = 1], [x = 2, y = 4]]
```
#### Applications
Intersect a line and a circle:
```
> solve([x^2 + y^2 = 1, y = 2x], [x, y])
[[x = -sqrt(5)/5, y = -2*sqrt(5)/5], [x = sqrt(5)/5, y = 2*sqrt(5)/5]]
```
Find the extrema of a function:
```
> solve(diff(x^3 - 6x^2 + 9x, x), x)
[1, 3]
```
Solve for a variable in a formula:
```
> solve(v = sqrt(2 g h), h)
[v^2/(2*g)]
```
#### Properties and relations
Substitute a solution back with `subs`:
```
> sols = solve(x^2 - x - 1, x)
sols = [1/2 - sqrt(5)/2, sqrt(5)/2 + 1/2]
> map(s -> expand(s^2 - s - 1), sols)
[0, 0]
```
`roots` gives all roots of a polynomial numerically, `nsolve` one root of any equation:
```
> roots(x^2 - x - 1)
[-0.618033988749895, 1.6180339887499]
> nsolve(x^2 - x - 1, x, 1)
1.6180339887499
```
#### Possible issues
Transcendental equations that cannot be inverted have no exact solution; use `nsolve`:
```
> solve(x^x = 4, x)
Error: solve: could not solve for x
> nsolve(x^x = 4, x, 2)
2.0
```
Only principal solutions of trigonometric equations are given:
```
> solve(tan(x) = 1, x)
[pi/4]
```
Inequalities are not solved:
```
> solve(x^2 > 1, x)
Error: solve: could not solve for x
```

### See also
nsolve, roots, linsolve, subs, lhs, rhs, resultant

## nsolve

`nsolve(eq, x, x0)` finds a numerical solution of the equation *eq* near $x_0$.

`nsolve(eq, x, [a, b])` finds a solution in the interval $[a, b]$, where the two sides of the equation change order.

`nsolve(eq, x, x0, maxiter)` allows at most *maxiter* steps (100 by default).

### Details
- From a starting point, `nsolve` uses a **damped Newton's method**: the Newton step $-f(x)/f'(x)$ is halved until $|f|$ decreases (and stays finite), so a step that overshoots, or overflows as $x^x$ easily does, is shortened instead of sending the iteration away. The derivative is exact (symbolic); where it vanishes, a secant step replaces it.
- With a bracket $[a, b]$ where $f(a)$ and $f(b)$ have opposite signs, Newton steps are kept inside a shrinking bracket and replaced by bisection when they would leave it. Convergence to a root in $[a, b]$ is then guaranteed.
- Iteration stops when a step is below $10^{-14}$ relative to $|x|$. Newton's method converges quadratically near a simple root; near a multiple root it is linear, and the result is less accurate.
- The default starting point is 1. The equation is compiled to floating-point code: it must be real-valued for real *x*, and symbols other than *x* need values.
- When the iteration stops at a minimum of $|f|$ that is not a root, the error says so, with the point where it stopped.

### Examples
#### Basic examples
```
> nsolve(cos(x) = x, x, 1)
0.739085133215161
> nsolve(x^3 - 2, x)
1.25992104989487
```
#### Scope
Newton steps that would overflow are damped:
```
> nsolve(x^x = 1998, x, 2)
4.82743395909358
```
A bracket guarantees convergence:
```
> nsolve(x^3 - x - 1, x, [1, 2])
1.32471795724474
```
More iterations:
```
> nsolve(x^x = 1998, x, 2, 3)
Error: nsolve: Newton's method did not converge in 3 iterations (last x = 4.82913361724276); give more iterations as a fourth argument, or a bracket [a, b]
> nsolve(x^x = 1998, x, 2, 50)
4.82743395909358
```
Functions you define:
```
> f(x) = x exp(x)
f(x) = x*exp(x)
> nsolve(f(x) = 1, x, 0)
0.567143290409784
```
#### Applications
Solve Kepler's equation $E - e\sin E = M$ for an eccentricity of 0.3:
```
> nsolve(t - 0.3 sin(t) = 1, t, 1)
1.28809131321184
```
The positive fixed point of $\cos$:
```
> nsolve(cos(x) - x, x, [0, 1])
0.739085133215161
```
#### Properties and relations
Different starting points can find different roots:
```
> nsolve(sin(x), x, 3)
3.14159265358979
> nsolve(sin(x), x, 6)
6.28318530717959
```
#### Possible issues
Equations without real roots stop at a minimum of $|f|$:
```
> nsolve(x^2 + 1, x, 1)
Error: nsolve: Newton's method is stuck near x = 0.0 (|f| = 1.0) with no root nearby; try another starting point or a bracket [a, b]
```
A bracket needs a sign change:
```
> nsolve(x^2 - 2, x, [5, 10])
Error: nsolve: the equation has the same sign at 5.0 and 10.0; a bracket [a, b] needs a sign change
```

### See also
solve, roots, nintegrate

## lhs

`lhs(eq)` gives the left-hand side of the equation *eq*.

### Details
- Works for comparisons too, such as `x < 3`. For an expression that is not an equation, the expression itself is returned.

### Examples
#### Basic examples
```
> lhs(x + 1 = 3)
x + 1
```
#### Applications
Turn an equation into an expression equal to zero:
```
> eq = x^2 = 2x + 3
eq = (x^2 = 2*x + 3)
> factor(lhs(eq) - rhs(eq))
(x - 3)*(x + 1)
```
Extract values from solutions of a system:
```
> s = solve([x + y = 3, x - y = 1], [x, y])
s = [[x = 2, y = 1]]
> map(e -> rhs(e), s[1])
[2, 1]
```

### See also
rhs, solve, subs

## rhs

`rhs(eq)` gives the right-hand side of the equation *eq*.

### Details
- Works for comparisons too. For an expression that is not an equation, the result is 0, matching the convention that an expression *e* stands for $e = 0$.

### Examples
#### Basic examples
```
> rhs(x + 1 = 3)
3
```
#### Applications
The value of a solution:
```
> rhs(solve([2x = 6], [x])[1][1])
3
```

### See also
lhs, solve
