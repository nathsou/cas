# Complex analysis

Complex numbers are written with `I`, the imaginary unit, $i^2 = -1$. This notebook goes from complex arithmetic to analytic functions, domain colouring, residues and the computation of real integrals with the residue theorem.

## Complex numbers

```cas
z1 = 3 + 4I
z2 = 1 - 2I
[z1 + z2, z1 z2, z1/z2]
```

The real and imaginary parts, the modulus $|z|$, the argument and the conjugate $\bar z$:

```cas
[re(z1), im(z1), abs(z1), arg(z1), conjugate(z1)]
```

A complex number is a point of the plane, in Cartesian or polar coordinates $z = r e^{i\theta}$:

```cas
polar(1 + I)
from_polar(2, pi/3)
```

### Euler's formula

$e^{i\theta} = \cos\theta + i\sin\theta$. With $\theta = \pi$ it gives Euler's identity $e^{i\pi} + 1 = 0$.

```cas
expand_complex(exp(I theta))
exp(I pi) + 1
```

De Moivre's formula, $(\cos t + i\sin t)^n = \cos nt + i\sin nt$, gives the multiple-angle formulas. For $n = 3$, the real part is $\cos 3t$:

```cas
expand_complex((cos(t) + I sin(t))^3)
```

### Roots of unity

The solutions of $z^n = 1$ are $e^{2\pi i k/n}$, the vertices of a regular $n$-gon. For $n = 5$ they have exact forms with $\sqrt5$:

```cas
w = from_polar(1, 2pi/5)
expand(w^5)
```

They add up to zero:

```cas
expand(total(map(k -> w^k, range(0, 4))))
```

Some values that are surprising at first: $i^i$ is real, and $\log i = i\pi/2$.

```cas
I^I
N(I^I)
expand_complex(log(I))
```

## Analytic functions

$f(x + iy) = u + iv$ is **analytic** (complex differentiable) when $u$ and $v$ satisfy the Cauchy–Riemann equations
$$\frac{\partial u}{\partial x} = \frac{\partial v}{\partial y},\qquad \frac{\partial u}{\partial y} = -\frac{\partial v}{\partial x}.$$

For $z^2 = (x^2 - y^2) + i(2xy)$ they hold; for $\bar z = x - iy$ they do not.

```cas
cauchy_riemann(x^2 - y^2, 2x y, x, y)
cauchy_riemann(x, -y, x, y)
```

```cas
is_analytic(z^2, z)
is_analytic(exp(z) sin(z), z)
is_analytic(conjugate(z), z)
is_analytic(abs(z)^2, z)
```

The real part of an analytic function is **harmonic**, and determines the imaginary part up to a constant, its harmonic conjugate:

```cas
harmonic_conjugate(x^2 - y^2, x, y)
harmonic_conjugate(exp(x) cos(y), x, y)
```

Complex functions mix the trigonometric and hyperbolic functions:

```cas
expand_complex(sin(x + I y))
```

## Seeing complex functions

A function of a complex variable maps the plane to the plane, which a graph cannot show. **Domain colouring** colours each point $z$ by $f(z)$: the hue is the argument (red for positive reals, then yellow, green, cyan, blue, magenta), and the brightness grows with the modulus.

Zeros are dark points where all the colours meet, counterclockwise; poles are bright points with the colours in the opposite order. Here $f$ has zeros at $\pm1$ and poles at $\pm i$:

```cas
cplot((z^2 - 1)/(z^2 + 1), z)
```

A zero of order 3 at the origin shows the colours three times:

```cas
cplot(z^3, z)
```

The exponential is periodic with period $2\pi i$, and never zero:

```cas
cplot(exp(z), z, -3, 3, -7, 7)
```

## Residues

Near a pole $a$, $f$ has a **Laurent series**, with negative powers of $z - a$:

```cas
laurent(exp(z)/z^3, z, 0, 3)
laurent(1/sin(z), z, 0, 5)
```

The coefficient of $\frac{1}{z - a}$ is the **residue** of $f$ at $a$:

```cas
residue(exp(z)/z^3, z, 0)
poles(1/(z^4 + 1), z)
residues(1/(z^4 + 1), z)
```

### The residue theorem

For a closed curve around some poles of $f$,
$$\oint f(z)\,dz = 2\pi i \sum \operatorname{Res}(f, a_k).$$

The integral of $\frac1z$ around the unit circle is the classic example, $2\pi i$:

```cas
contour_integral(1/z, z, 0, 1)
contour_integral(exp(z)/z^3, z, 0, 1)
```

$\cot z$ has poles at the multiples of $\pi$, each of residue 1. The circle $|z| = 7$ encloses five of them: $0, \pm\pi, \pm2\pi$.

```cas
contour_integral(cot(z), z, 0, 7)
```

## Real integrals by residues

$\int_{-\infty}^{\infty}\frac{dx}{x^4 + 1}$ has no simple antiderivative over the rationals:

```cas
integrate(1/(x^4 + 1), x, -oo, oo)
```

Close the real line with a large half circle in the upper half plane. The integral over the arc tends to 0, so the real integral is $2\pi i$ times the sum of the residues at the poles in the upper half plane, $e^{i\pi/4}$ and $e^{3i\pi/4}$:

```cas
upper = residues(1/(z^4 + 1), z, I, 6/5)
exact = 2 pi I total(map(p -> p[2], upper))
```

It agrees with numerical integration:

```cas
N(exact)
nintegrate(1/(x^4 + 1), x, -oo, oo)
```

The same method gives $\int_{-\infty}^\infty \frac{dx}{(x^2 + 1)^2} = \frac{\pi}{2}$, from the double pole at $i$:

```cas
2 pi I residue(1/(z^2 + 1)^2, z, I)
integrate(1/(x^2 + 1)^2, x, -oo, oo)
```
