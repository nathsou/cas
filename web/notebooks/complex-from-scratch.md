# Complex analysis from scratch

This notebook builds complex analysis out of almost nothing: real numbers, points of the plane, and the wish to solve $x^2 + 1 = 0$. Each step asks a question, computes, and notices something. The built-in tools for complex numbers (`I`, `cauchy_riemann`, `residue`, …) appear only afterwards, to check what we found.

The companion notebook *Complex analysis* is the quick tour of those tools; this one is the slow road that explains why they work.

## 1. A number whose square is −1

On the real line, multiplying by $-1$ is a half turn. A number $j$ with $j^2 = -1$ would be a "quarter turn" that, done twice, gives the half turn, and a quarter turn leaves the line. So let numbers be **points of the plane**, pairs $[a, b]$, added like vectors. The real number $a$ is $[a, 0]$, and $j = [0, 1]$.

For multiplication, insist on the usual rules (distributivity, commutativity) and on $j^2 = -1$. Then $(a + bj)(c + dj) = ac + adj + bcj + bd\,j^2$ leaves no choice:

```cas
add(p, q) = [p[1] + q[1], p[2] + q[2]]
mul(p, q) = [p[1] q[1] - p[2] q[2], p[1] q[2] + p[2] q[1]]
J = [0, 1]
mul(J, J)
```

The rule was forced, but is it consistent? Check the laws of arithmetic on pairs of symbols:

```cas
p1 = [a, b]; p2 = [c, d]; p3 = [g, h]
expand(mul(p1, p2) - mul(p2, p1))
expand(mul(mul(p1, p2), p3) - mul(p1, mul(p2, p3)))
expand(mul(p1, add(p2, p3)) - add(mul(p1, p2), mul(p1, p3)))
```

Can we divide? Look for the pair $[x, y]$ with $[a, b]\cdot[x, y] = [1, 0]$:

```cas
solve([a x - b y = 1, a y + b x = 0], [x, y])
```

Every point except $[0, 0]$ has an inverse, $\frac{[a, -b]}{a^2 + b^2}$: the plane is a *field*, like the rationals and the reals. The quantity $a^2 + b^2$, the squared length, keeps appearing. It is multiplicative:

```cas
norm2(p) = p[1]^2 + p[2]^2
expand(norm2(mul(p1, p2)) - norm2(p1) norm2(p2))
```

This is an old identity of number theory in disguise: a product of two sums of two squares is again a sum of two squares. $5 = 1^2 + 2^2$ and $13 = 2^2 + 3^2$, so $65$ is one too:

```cas
mul([1, 2], [2, 3])
(-4)^2 + 7^2
```

## 2. Multiplication is a rotation

What does multiplying by $p = [a, b]$ do to the plane? The map $w \mapsto p\,w$ is linear, so it has a matrix. Its columns are the images of $1 = [1, 0]$ and $j = [0, 1]$:

```cas
M(a, b) = [[a, -b], [b, a]]
[mul([a, b], [1, 0]), mul([a, b], [0, 1])]
M(a, b) * [[x], [y]]
```

Write $a = r\cos\theta$ and $b = r\sin\theta$, with $r = \sqrt{a^2 + b^2}$. Then $M$ is $r$ times the rotation by $\theta$: **multiplying by $p$ scales by its length and rotates by its angle.** That explains everything so far. Lengths multiply, which is the identity of the last section, and angles add. And $j$ is the rotation by a quarter turn, whose square is the half turn:

```cas
Q = M(0, 1)
Q^2
```

Products of these matrices are again of the same form, and they multiply exactly like our pairs. The complex numbers *are* the rotation-scalings of the plane, $aI + bQ$:

```cas
M(a, b) M(c, d)
mul([a, b], [c, d])
```

From now on, use the built-in `I`, which is our $j$. Pairs and `I` agree:

```cas
mul([3, 4], [1, -2])
(3 + 4I)(1 - 2I)
```

The length is `abs`, the angle is `arg`, and the reflection $[a, b] \mapsto [a, -b]$ is `conjugate`. The inverse we found is $\bar z / |z|^2$:

```cas
z0 = 3 + 4I
[abs(z0), arg(z0), conjugate(z0)]
[1/z0, conjugate(z0)/abs(z0)^2]
```

## 3. Turning continuously: Euler's formula

Rotation by an angle $\theta$ should be a complex number. Which one? Build it from small turns: multiplying by $1 + j\varepsilon$ moves a point a little at right angles to its radius, so it is almost a turn by $\varepsilon$. Do $n$ of them, with $\varepsilon = \theta/n$:

```cas
turn(theta, n) = nest(w -> mul(w, [1, theta/n]), [1, 0], n)
[turn(2.0, 10), turn(2.0, 100), turn(2.0, 10000)]
[cos(2.0), sin(2.0)]
```

The limit is the point at angle $\theta$ on the unit circle, $[\cos\theta, \sin\theta]$. But $\left(1 + \frac{x}{n}\right)^n \to e^x$ is the definition of the exponential, here with $x = j\theta$. So the rotation by $\theta$ is $e^{j\theta}$:

```cas
(1 + 2.0I/10^6)^(10^6)
```

The power series agrees. In $e^{i\theta} = \sum \frac{(i\theta)^k}{k!}$, the powers of $i$ cycle through $1, i, -1, -i$; the even terms make the series of $\cos$ and the odd terms the series of $\sin$:

```cas
series(exp(I t), t, 0, 8)
series(cos(t), t, 0, 8) + I series(sin(t), t, 0, 8)
```

This is **Euler's formula**, $e^{i\theta} = \cos\theta + i\sin\theta$. Since turning by $\alpha$ then $\beta$ is turning by $\alpha + \beta$, $e^{i\alpha}e^{i\beta} = e^{i(\alpha + \beta)}$. Multiplying out the left side gives the addition formulas of trigonometry for free:

```cas
expand((cos(u) + I sin(u))(cos(v) + I sin(v)))
```

A half turn is $-1$:

```cas
exp(I pi) + 1
```

Every number is $z = r e^{i\theta}$, a length and an angle, and powers are easy: $z^n = r^n e^{in\theta}$. The powers of a number of length a little less than 1 spiral into 0:

```cas
listplot([(0.97 exp(0.25I))^k for k in 0..100])
```

The exponential never forgets a full turn: $e^{z + 2\pi i} = e^z$. So the logarithm, the inverse of the exponential, is only defined up to multiples of $2\pi i$. With the principal angle, $\log i = i\frac{\pi}{2}$, and then $i^i = e^{i \log i} = e^{-\pi/2}$ is a real number:

```cas
log(I)
I^I
```

## 4. Why the plane is enough

We added $j$ to solve $x^2 + 1 = 0$. Do other equations need yet more numbers? Take
$$P(z) = z^3 - 2z + 2.$$

Follow $P(z)$ while $z$ goes once around the circle $|z| = r$, and count how many times $P(z)$ turns around 0. For large $r$, $P(z) \approx z^3$ turns 3 times. For small $r$, $P(z) \approx P(0) = 2$ does not turn at all. Here are the curves traced by $P(z)$ for $r = 0.5$, a small loop near 2 that does not go around 0, and for $r = 2$, which goes around 0 three times:

```cas
P(z) = z^3 - 2z + 2
circle(r, n) = [r exp(2.0 pi I k/n) for k in 0..n]
listplot(join(map(P, circle(0.5, 100)), map(P, circle(2, 400))))
```

Count the turns by adding up the small changes of angle along the curve:

```cas
winding(ws) = round(total([arg(ws[k + 1]/ws[k]) for k in 1..length(ws) - 1])/(2pi))
[[r, winding(map(P, circle(r, 300)))] for r in [0.5, 1, 1.2, 1.4, 1.6, 2, 3]]
```

The number of turns is a whole number, and it changes with $r$ only when the curve is pulled across 0, that is when $P$ has a root on the circle $|z| = r$. It goes from 0 to 3, so somewhere it must jump: $P$ has roots, two with $1 < |z| < 1.2$ and one with $1.6 < |z| < 2$.

```cas
roots(P(z), z)
map(abs, roots(P(z), z))
```

The argument works for every polynomial: for large $r$, a polynomial of degree $n$ turns $n$ times. This is the **fundamental theorem of algebra**: every polynomial has a root in the plane, and in fact $n$ of them, counted with multiplicity. The complex numbers are the end of the road: no equation $P(z) = 0$ needs new numbers.

## 5. The derivative

The derivative is defined as before,
$$f'(z) = \lim_{h \to 0} \frac{f(z + h) - f(z)}{h},$$
but now $h$ is a point of the plane, and it can approach 0 from every direction. For $z^2$ the quotient is $2z + h$, which goes to $2z$ whatever the direction:

```cas
quotient(f, z, h) = (f(z + h) - f(z))/h
expand(quotient(w -> w^2, z, h))
```

For the conjugate, the reflection $\bar z$, it depends on the direction. Try $h$ along $1$, $i$, $1 + i$ and $-1$:

```cas
dirs = [1, I, 1 + I, -1]
[quotient(w -> w^2, 0.5 + 0.5I, 0.001 d) for d in dirs]
[quotient(conjugate, 0.5 + 0.5I, 0.001 d) for d in dirs]
```

The quotient for $\bar z$ is $\bar h / h = e^{-2i\varphi}$ for the direction $\varphi$ of $h$: there is no derivative anywhere. Being complex differentiable is a strong condition. Which one exactly?

Write $f(x + iy) = u(x, y) + i\,v(x, y)$. Along a real $h$, the quotient tends to $u_x + i v_x$. Along an imaginary $h = it$, it tends to $\frac{u_y + i v_y}{i} = v_y - i u_y$. These must agree:
$$u_x = v_y, \qquad u_y = -v_x.$$
These are the **Cauchy–Riemann equations**. Our pair arithmetic gives $u$ and $v$ for $z^3$:

```cas
uv = expand(mul([x, y], mul([x, y], [x, y])))
cr(u, v) = [diff(u, x) - diff(v, y), diff(u, y) + diff(v, x)];
cr(uv[1], uv[2])
cr(x, -y)
cr(x^2 + y^2, 0)
```

$z^3$ satisfies them everywhere, $\bar z$ nowhere, and $|z|^2$ only at the origin. With $u + iv = e^x(\cos y + i\sin y)$, the exponential satisfies them too, and its derivative $u_x + i v_x$ is itself:

```cas
cr(exp(x) cos(y), exp(x) sin(y))
```

### What the equations mean

The Jacobian matrix of $(x, y) \mapsto (u, v)$ is $\begin{pmatrix} u_x & u_y \\ v_x & v_y \end{pmatrix}$. The Cauchy–Riemann equations say exactly that it has the form $\begin{pmatrix} a & -b \\ b & a \end{pmatrix}$ of section 2:

```cas
jacobian(u, v) = [[diff(u, x), diff(u, y)], [diff(v, x), diff(v, y)]];
jacobian(uv[1], uv[2])
```

So near each point, an analytic function acts like **multiplication by the number $f'(z)$**: a rotation and a scaling. It turns small figures without distorting them, and keeps the angles between curves: analytic maps are *conformal*. Here is a square grid of vertical lines $x = c$ and horizontal lines $y = c$, and its image under $z^2$: two families of parabolas, which still cross at right angles.

```cas
lines = [0.25, 0.5, 0.75, 1, 1.25]
grid = join([[c + I t/20 for t in 0..30] for c in lines], [[t/20 + I c for t in 0..30] for c in lines]) |> flatten;
listplot(grid)
listplot(map(w -> w^2, grid))
```

One more consequence: differentiate the equations once more, and $u_{xx} + u_{yy} = v_{yx} - v_{xy} = 0$. The real and imaginary parts of an analytic function are **harmonic**:

```cas
laplacian(u) = diff(u, x, 2) + diff(u, y, 2);
[laplacian(uv[1]), laplacian(uv[2]), laplacian(exp(x) cos(y))]
```

The built-in functions check the same equations:

```cas
cauchy_riemann(uv[1], uv[2], x, y)
[is_analytic(z^3, z), is_analytic(conjugate(z), z)]
```

## 6. Integrating along a curve

In the plane, an integral needs a path from one point to another. Cut the path into small steps $z_k \to z_{k+1}$ and add up $f \cdot \Delta z$, as in a Riemann sum, except that the steps $\Delta z$ are now complex numbers:
$$\int_\gamma f(z)\,dz \approx \sum_k f(z_k)\,(z_{k+1} - z_k).$$

To get many digits from a few hundred steps, `cint` takes for $f$ on each step Simpson's average of its values at the two ends and the middle, $\frac{f(z_k) + 4f(m_k) + f(z_{k+1})}{6}$. A path is a list of points, and `C` is the unit circle:

```cas
simpson(f, a, b) = (f(a) + 4f((a + b)/2) + f(b)) (b - a)/6
cint(f, path) = total([simpson(f, path[k], path[k + 1]) for k in 1..length(path) - 1])
C = circle(1, 200);
```

Integrate the powers $z^n$ once around the unit circle:

```cas
[[n, cint(w -> w^n, C)] for n in -3..3]
```

Every power gives 0 (numbers like $10^{-16}$ are rounding errors), except $z^{-1}$, which gives $6.2831853\ldots i$: that is $2\pi i$.

```cas
N(2pi)
```

 With $z = e^{it}$ and $dz = ie^{it}\,dt$, the integral is exact. $z^n\,dz = ie^{i(n+1)t}\,dt$ turns $n + 1$ times around the circle and cancels out, unless $n + 1 = 0$:

```cas
[integrate(I exp(I (n + 1) t), t, 0, 2pi) for n in -3..3]
```

Does the integral depend on the path? Go from 0 to $1 + i$ straight, or along the two sides of the square:

```cas
segment(a, b, n) = [a + (b - a) k/n for k in 0..n]
straight = segment(0.0, 1.0 + 1.0I, 100);
sides = join(segment(0.0, 1.0, 50), segment(1.0, 1.0 + 1.0I, 50));
[cint(w -> w^2, straight), cint(w -> w^2, sides), (1 + I)^3/3]
[cint(conjugate, straight), cint(conjugate, sides)]
```

For $z^2$ both paths give $\frac{(1 + i)^3}{3}$, the change of the antiderivative $\frac{z^3}{3}$. For $\bar z$ they differ.

### Cauchy's theorem

Why? Around a closed loop, split $f\,dz = (u + iv)(dx + i\,dy)$ into real and imaginary parts:
$$\oint f\,dz = \oint (u\,dx - v\,dy) + i \oint (v\,dx + u\,dy).$$
Green's theorem, $\oint P\,dx + Q\,dy = \iint (Q_x - P_y)\,dx\,dy$, turns both into integrals over the inside of the loop, of these two functions:

```cas
green(u, v) = [-diff(v, x) - diff(u, y), diff(u, x) - diff(v, y)];
green(uv[1], uv[2])
green(x, -y)
```

They are the Cauchy–Riemann equations again! For an analytic function both vanish, so **the integral around any loop inside which $f$ is analytic is 0**: this is Cauchy's theorem. For $\bar z$ the integral is $2i$ times the area inside. For the unit circle that would be $2\pi i$; our path is a polygon with 200 sides, whose area $100\sin\frac{\pi}{100}$ is a little less than $\pi$:

```cas
cint(conjugate, C)
N(200 sin(pi/100))
```

And $\frac1z$? It is analytic except at 0, so the theorem says nothing about loops around 0. But between two loops around 0 it is analytic, so all those loops give the same integral, $2\pi i$, while a loop that does not go around 0 gives 0:

```cas
square = join(segment(1.0 - 1.0I, 1.0 + 1.0I, 50), segment(1.0 + 1.0I, -1.0 + 1.0I, 50), segment(-1.0 + 1.0I, -1.0 - 1.0I, 50), segment(-1.0 - 1.0I, 1.0 - 1.0I, 50));
[cint(w -> 1/w, square), cint(w -> 1/w, map(w -> 0.2 w + 0.1, C)), cint(w -> 1/w, map(w -> w + 3, C))]
```

## 7. Everything from one integral

All of complex analysis follows from these two facts: around a point $a$, $\oint (z - a)^n\,dz$ is $2\pi i$ for $n = -1$ and $0$ otherwise, and Cauchy's theorem. 

**Cauchy's integral formula.** $\frac{f(z) - f(a)}{z - a}$ is analytic (its value at $a$ is $f'(a)$), so its integral around $a$ is 0, and $\oint \frac{f(z)}{z - a}\,dz = f(a) \oint \frac{dz}{z - a} = 2\pi i\, f(a)$. The values of $f$ on a circle determine its values inside:

```cas
a0 = 0.3 + 0.2I
[cint(w -> exp(w)/(w - a0), C)/(2pi I), exp(a0)]
```

**Power series.** Expand $\frac{1}{z - a}$ as a geometric series in $a$ inside that formula: $f(a) = \sum_n c_n a^n$, with
$$c_n = \frac{1}{2\pi i} \oint \frac{f(z)}{z^{n + 1}}\,dz.$$
So a function that is complex differentiable *once* has a power series, and therefore derivatives of every order. Nothing like this is true for real functions. The integrals give the Taylor coefficients of $e^z$, which are $\frac{1}{n!}$:

```cas
coef(f, n) = cint(w -> f(w)/w^(n + 1), C)/(2pi I);
[coef(exp, n) for n in 0..5]
N([1/n! for n in 0..5])
```

The series converges on every disc where $f$ is analytic. That explains a puzzle of real analysis: $\frac{1}{1 + x^2}$ is smooth on the whole real line, yet its Taylor series at 0 diverges for $|x| > 1$:

```cas
series(1/(1 + x^2), x, 0, 12)
partial(x0, n) = total([(-x0^2)^k for k in 0..n])
[partial(0.9, 60), 1/(1 + 0.9^2)]
[partial(1.1, 60), 1/(1 + 1.1^2)]
```

On the real line nothing happens at $|x| = 1$. In the plane, $\frac{1}{1 + z^2}$ has poles at $\pm i$, at distance 1 from 0, and the disc of convergence cannot reach past them. Around $x = 1$, the poles are at distance $|1 - i| = \sqrt2$, so the radius of convergence there is $\sqrt2$, and the coefficients $c_n$ of the series in powers of $t = x - 1$ should shrink like $(1/\sqrt2)^n$. They do: $|c_n|\,\sqrt2^n$ neither grows nor dies out.

```cas
s1 = series(1/(1 + (1 + t)^2), t, 0, 41) - O(t^41);
[N(abs(coeff(s1, t, n)) sqrt(2)^n) for n in 30..40]
```

## 8. Residues

Near an isolated singularity $a$, $f$ has a **Laurent series**, a power series with negative powers as well: $f(z) = \sum_{n = -\infty}^{\infty} c_n (z - a)^n$. Integrate it term by term around $a$: every term vanishes except $c_{-1}$, which gives $2\pi i\,c_{-1}$. That coefficient is the **residue**. For $\frac{e^z}{z^3}$, divide the series of $e^z$ by $z^3$: the coefficient of $\frac1z$ comes from the $\frac{z^2}{2}$ of $e^z$, so the residue is $\frac12$.

```cas
series(exp(z), z, 0, 6)
laurent(exp(z)/z^3, z, 0, 3)
cint(w -> exp(w)/w^3, C)/(2pi I)
residue(exp(z)/z^3, z, 0)
```

A loop around several singularities can be shrunk, by Cauchy's theorem, to small circles around each of them. This is the **residue theorem**:
$$\oint f(z)\,dz = 2\pi i \sum_k \operatorname{Res}(f, a_k).$$

It computes real integrals. Take $\int_{-\infty}^\infty \frac{dx}{1 + x^4}$. Close the segment $[-R, R]$ with a half circle of radius $R$ in the upper half plane. The integral over the half circle tends to 0, because $\frac{1}{1 + z^4}$ is about $\frac{1}{R^4}$ on a path of length $\pi R$. Meanwhile the integral over the closed loop does not change at all, by Cauchy's theorem, since no pole crosses the path. The columns are $R$, the segment, the half circle and their sum:

```cas
f4(w) = 1/(1 + w^4)
arc(R, n) = [R exp(1.0 I pi k/n) for k in 0..n]
loop(R) = [cint(f4, segment(-R, R, 200)), cint(f4, arc(R, 100))]
[[R, loop(R)[1], loop(R)[2], total(loop(R))] for R in [2.0, 5.0, 20.0]]
```

The loop encloses the poles $e^{i\pi/4}$ and $e^{3i\pi/4}$, the roots of $1 + z^4$ in the upper half plane. At a simple root $a$ of $q$, $\frac{1}{q(z)} \approx \frac{1}{q'(a)(z - a)}$, so the residue is $\frac{1}{q'(a)} = \frac{1}{4a^3}$:

```cas
exact = 2pi I (1/(4exp(I pi/4)^3) + 1/(4exp(3I pi/4)^3))
N(exact)
```

So $\int_{-\infty}^\infty \frac{dx}{1 + x^4} = \frac{\pi}{\sqrt2}$. `integrate` finds no antiderivative for it over the rationals, but the built-in `residues` (here for the poles in the disc of radius $\frac65$ around $i$) and numerical integration agree:

```cas
residues(1/(z^4 + 1), z, I, 6/5)
nintegrate(1/(x^4 + 1), x, -oo, oo)
```

## 9. Counting zeros, again

Back to section 4. Near a zero $a$ of order $m$, $f(z) = (z - a)^m g(z)$, and $\frac{f'}{f} = \frac{m}{z - a} + \frac{g'}{g}$ has residue $m$. So
$$\frac{1}{2\pi i}\oint \frac{f'(z)}{f(z)}\,dz$$
counts the zeros inside the loop. It is also the number of turns of $f(z)$ around 0, since $\frac{f'}{f}\,dz = d \log f$ and the imaginary part of $\log f$ is the angle. The winding numbers we counted by hand were these integrals:

```cas
dP(z) = 3z^2 - 2
[[r, cint(w -> dP(w)/P(w), circle(r, 200))/(2pi I)] for r in [0.5, 1.2, 2]]
```

This is the *argument principle*. Starting from a pair of real numbers and one rule for multiplying them, we found rotations, Euler's formula, the fundamental theorem of algebra, the Cauchy–Riemann equations, Cauchy's theorem, power series and residues. Each is a builtin in this notebook:

| We built | Builtin |
| --- | --- |
| pairs, `mul`, `norm2` | `I`, `abs`, `arg`, `conjugate`, `polar` |
| `turn` | `exp`, `from_polar` |
| `winding` | `roots`, `poles` |
| `quotient`, `cr`, `jacobian` | `diff`, `cauchy_riemann`, `is_analytic`, `harmonic_conjugate` |
| `cint` around a circle | `contour_integral` |
| `coef` | `series`, `laurent` |
| residues from series | `residue`, `residues` |
