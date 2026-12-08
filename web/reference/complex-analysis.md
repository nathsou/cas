# Complex analysis

Complex numbers are written with `I`, the imaginary unit: `3 + 4I`. Arithmetic on them is exact, and results are given in the rectangular form $a + bi$ where possible. `re`, `im`, `abs` and `arg` take them apart; `polar` and `from_polar` convert between the rectangular and polar forms $z = re^{i\theta}$.

The second half of this topic is the theory of functions of a complex variable: **poles** and **residues** of meromorphic functions, **Laurent series**, contour integrals by the **residue theorem**, and the **Cauchy–Riemann equations** that characterize analytic functions.

```
> w = (1 + 2I)^2
w = -3 + 4*I
> [re(w), im(w), abs(w), arg(w)]
[-3, 4, 5, -atan(4/3) + pi]
> residues(1/(z^2 + 1), z)
[[-I, I/2], [I, -I/2]]
> contour_integral(1/(z^2 + 1), z, I, 1)
pi
```

## re

`re(z)` gives the real part of the complex number *z*.

### Details
- *z* must be a closed expression (without symbols): `re(x)` stays unevaluated, because a symbol may stand for a complex number. To split an expression with symbols taken as real, use `expand_complex`.
- Elementary functions of complex numbers are split too: $\operatorname{Re} e^{a + bi} = e^a\cos b$, $\operatorname{Re}\log z = \log|z|$.
- Threads over lists.

### Examples
#### Basic examples
```
> re((1 + 2I)^2)
-3
> re(1/(1 + I))
1/2
```
#### Scope
Functions of complex numbers:
```
> re(exp(I pi/3))
1/2
> re(log(-1))
0
> re(I^I)
exp(-pi/2)
```
Lists:
```
> re([1 + I, 2 - 3I])
[1, 2]
```
#### Properties and relations
$\operatorname{Re} z = (z + \bar z)/2$:
```
> z = (2 - I)^3
z = 2 - 11*I
> re(z) - (z + conjugate(z))/2
0
```
#### Possible issues
Symbols are not assumed to be real:
```
> re(x + I y)
re(x + I*y)
> expand_complex(x + I y)
x + I*y
```

### See also
im, conjugate, abs, expand_complex

## im

`im(z)` gives the imaginary part of the complex number *z*.

### Details
- As for `re`, *z* must be a closed expression; `expand_complex` splits expressions with real symbols.
- Threads over lists.

### Examples
#### Basic examples
```
> im((1 + 2I)^2)
4
> im(exp(I pi/3))
sqrt(3)/2
```
#### Scope
```
> im(sqrt(-2))
sqrt(2)
> im(log(I))
pi/2
```
#### Properties and relations
$\operatorname{Im} z = (z - \bar z)/(2i)$:
```
> z = (3 + I)/(1 - 2I)
z = 1/5 + 7*I/5
> im(z) - (z - conjugate(z))/(2I)
0
```

### See also
re, conjugate, arg, expand_complex

## conjugate

`conjugate(z)` gives the complex conjugate $\bar z = a - bi$ of $z = a + bi$.

### Details
- *z* must be a closed expression; with symbols the call stays unevaluated.
- Conjugation reflects in the real axis. It respects sums, products and quotients, and $z\bar z = |z|^2$ is real.
- `conj` is an alias. Threads over lists.

### Examples
#### Basic examples
```
> conjugate(2 - 3I)
2 + 3*I
> conjugate((1 + I)/(2 - I))
1/5 - 3*I/5
```
#### Scope
```
> conjugate(exp(I pi/4))
sqrt(2)/2 - sqrt(2)*I/2
> conjugate([I, 1 + I])
[-I, 1 - I]
```
#### Properties and relations
$z\bar z = |z|^2$:
```
> (1 + 2I) conjugate(1 + 2I)
5
> abs(1 + 2I)^2
5
```
Dividing by a complex number multiplies by its conjugate:
```
> z = 3 - 4I
z = 3 - 4*I
> conjugate(z)/abs(z)^2 - 1/z
0
```

### See also
re, im, abs

## abs

`abs(z)` gives the absolute value of a real number, or the modulus $|z| = \sqrt{a^2 + b^2}$ of a complex number $z = a + bi$.

### Details
- Exact for numbers and closed expressions: real expressions of known sign, such as $1 - \sqrt 2$, are returned with the right sign; complex ones give $\sqrt{a^2 + b^2}$.
- With symbols, `abs(x)` stays unevaluated; its derivative is `sign(x)`. In floating-point code (plots, `nintegrate`) it is evaluated numerically.
- Threads over lists.

### Examples
#### Basic examples
```
> abs(-5)
5
> abs(3 + 4I)
5
```
#### Scope
Closed real expressions:
```
> abs(1 - sqrt(2))
sqrt(2) - 1
> abs(sin(1) - 1)
1 - sin(1)
```
Complex expressions:
```
> abs((3 + 4I)/(1 - I))
5*sqrt(2)/2
> abs(exp(I pi/7))
1
> abs(I^I)
exp(-pi/2)
```
Lists:
```
> abs([-1, 2, -3])
[1, 2, 3]
```
#### Properties and relations
$|zw| = |z||w|$:
```
> abs((1 + 2I)(3 - I)) - abs(1 + 2I) abs(3 - I)
0
```
The derivative of $|x|$ is its sign:
```
> diff(abs(x), x)
sign(x)
```
#### Possible issues
Symbols are not assumed to be real or positive:
```
> abs(x + I y)
abs(x + I*y)
> expand_complex(abs(x + I y))
sqrt(x^2 + y^2)
```

### See also
arg, polar, sign, norm

## arg

`arg(z)` gives the argument of the complex number *z*: the angle $\theta \in (-\pi, \pi]$ with $z = |z|e^{i\theta}$.

### Details
- The principal value, computed as $\operatorname{atan2}(\operatorname{Im} z, \operatorname{Re} z)$; exact angles are found where the ratio is a known tangent.
- Negative reals have argument $\pi$; the argument of 0 is undefined.
- `angle` is an alias. Threads over lists.

### Examples
#### Basic examples
```
> arg(-1 + I)
3*pi/4
> arg(1 + sqrt(3) I)
pi/3
```
#### Scope
```
> arg(-1)
pi
> arg(-I)
-pi/2
> arg(3 + 4I)
atan(4/3)
```
#### Properties and relations
$\arg z = \operatorname{Im}\log z$ for the principal logarithm:
```
> arg(-2 + 2I)
3*pi/4
> im(log(-2 + 2I))
3*pi/4
```
#### Possible issues
The argument of a product is the sum of the arguments only up to a multiple of $2\pi$:
```
> arg((-1)(-1 + I))
-pi/4
> arg(-1) + arg(-1 + I)
7*pi/4
```

### See also
abs, polar, atan2, from_polar

## polar

`polar(z)` gives the polar form `[r, θ]` of *z*: its modulus and argument, with $z = re^{i\theta}$.

### Details
- Equivalent to `[abs(z), arg(z)]`, with $\theta$ in $(-\pi, \pi]$.

### Examples
#### Basic examples
```
> polar(1 + I)
[sqrt(2), pi/4]
```
#### Scope
```
> polar(-2)
[2, pi]
> polar(I)
[1, pi/2]
> polar(-1 - I)
[sqrt(2), -3*pi/4]
> polar(3 - 4I)
[5, -atan(4/3)]
```
#### Properties and relations
`from_polar` is the inverse:
```
> p = polar(-1 - I)
p = [sqrt(2), -3*pi/4]
> from_polar(p[1], p[2])
-1 - I
```
#### Applications
Powers are easy in polar form, by de Moivre's formula $(re^{i\theta})^n = r^n e^{in\theta}$:
```
> p = polar(1 + I)
p = [sqrt(2), pi/4]
> from_polar(p[1]^10, 10 p[2])
32*I
> expand_complex((1 + I)^10)
32*I
```

### See also
from_polar, abs, arg

## from_polar

`from_polar(r, θ)` gives the complex number $re^{i\theta}$, as $a + bi$.

`from_polar(θ)` gives $e^{i\theta}$, on the unit circle.

### Details
- The result is $r\cos\theta + ir\sin\theta$, exact when $\theta$ is a multiple of $\pi/12$ or another angle with known sine and cosine.
- `cis` is an alias (for "cos + i sin").

### Examples
#### Basic examples
```
> from_polar(2, pi/3)
1 + sqrt(3)*I
> from_polar(pi/2)
I
```
#### Scope
```
> from_polar(sqrt(2), -3pi/4)
-1 - I
> from_polar(1, 2pi/5)
(sqrt(5) - 1 + I*sqrt(2*sqrt(5) + 10))/4
```
#### Applications
The cube roots of unity:
```
> map(k -> from_polar(1, 2 pi k/3), range(0, 2))
[1, -1/2 + sqrt(3)*I/2, -1/2 - sqrt(3)*I/2]
```
#### Properties and relations
`polar` is the inverse:
```
> polar(from_polar(2, 3pi/4))
[2, 3*pi/4]
```

### See also
polar, exp, expand_complex

## expand_complex

`expand_complex(e)` rewrites *e* as $a + bi$ with *a* and *b* real, taking every symbol to be real.

### Details
- Splits sums, products, quotients and powers; `exp`, `log` and `sqrt`; `sin`, `cos`, `tan`, `cot`, `sec`, `csc`, `sinh`, `cosh`, `tanh`; and `abs`, `arg`, `re`, `im`, `conjugate`.
- The formulas follow from Euler's formula $e^{x + iy} = e^x(\cos y + i\sin y)$, for example $\sin(x + iy) = \sin x\cosh y + i\cos x\sinh y$ and $\log(x + iy) = \log\sqrt{x^2 + y^2} + i\operatorname{atan2}(y, x)$ (principal branch).
- Functions without a known decomposition give an error.
- `rectform` and `rect` are aliases.

### Examples
#### Basic examples
```
> expand_complex(exp(x + I y))
cos(y)*exp(x) + I*exp(x)*sin(y)
```
#### Scope
Powers and quotients:
```
> expand_complex((x + I y)^3)
x^3 - 3*x*y^2 + I*(3*x^2*y - y^3)
> expand_complex(1/(x + I y))
x/(x^2 + y^2) - I*y/(x^2 + y^2)
```
Elementary functions:
```
> expand_complex(sin(x + I y))
sin(x)*cosh(y) + I*cos(x)*sinh(y)
> expand_complex(cosh(x + I y))
cos(y)*cosh(x) + I*sin(y)*sinh(x)
> expand_complex(log(x + I y))
log(sqrt(x^2 + y^2)) + I*atan2(y, x)
```
Numbers:
```
> expand_complex((1 + I)^10)
32*I
```
#### Applications
Euler's formula:
```
> expand_complex(exp(I t))
cos(t) + I*sin(t)
```
The real and imaginary parts of $z^2$ are harmonic conjugates:
```
> expand_complex((x + I y)^2)
x^2 - y^2 + 2*I*x*y
> harmonic_conjugate(x^2 - y^2, x, y)
2*x*y
```
#### Possible issues
Functions without a decomposition:
```
> expand_complex(gamma(I))
Error: expand_complex: cannot split gamma(I) into real and imaginary parts
```

### See also
re, im, abs, arg, trig_to_exp

## residue

`residue(f, z, z0)` gives the residue of *f* at $z = z_0$: the coefficient of $(z - z_0)^{-1}$ in the Laurent series of *f* around $z_0$.

### Details
- Computed from the Laurent series (as `laurent`), with `tan`, `cot`, `sec`, `csc` and `tanh` rewritten as quotients of sines and cosines.
- At a simple pole the residue is $\lim_{z\to z_0}(z - z_0)f(z) = g(z_0)/h'(z_0)$ for $f = g/h$. At a pole of order $m$ it is $\frac{1}{(m-1)!}\lim_{z\to z_0}\frac{d^{m-1}}{dz^{m-1}}\left[(z - z_0)^m f(z)\right]$.
- At a point where *f* is analytic, the residue is 0. Essential singularities, such as that of $e^{1/z}$ at 0, are not supported.

### Examples
#### Basic examples
```
> residue(1/(z^2 + 1), z, I)
-I/2
```
#### Scope
Poles of higher order:
```
> residue(exp(z)/z^3, z, 0)
1/2
> residue(z/(z - 1)^2, z, 1)
1
> residue(exp(z)/(z - 1)^3, z, 1)
e/2
```
Trigonometric functions:
```
> residue(1/sin(z), z, pi)
-1
> residue(cot(z)/z^2, z, 0)
-1/3
> residue(1/(z^2 sin(z)), z, 0)
1/6
```
#### Properties and relations
The residue is the coefficient of $1/(z - z_0)$ in the Laurent series:
```
> laurent(exp(z)/z^3, z, 0, 2)
1/z^3 + 1/z^2 + 1/(2*z) + 1/6 + z/24 + O(z^2)
> residue(exp(z)/z^3, z, 0)
1/2
```
Removable singularities have residue 0:
```
> residue(sin(z)/z, z, 0)
0
```
#### Possible issues
Essential singularities:
```
> residue(exp(1/z), z, 0)
Error: residue: cannot expand the function around 0
```

### See also
residues, poles, laurent, contour_integral

## poles

`poles(f, z)` gives the poles of *f* with their orders, as pairs `[z0, order]`.

`poles(f, z, c, r)` gives only the poles inside the disc $|z - c| < r$.

### Details
- The candidates are the zeros of the denominator of *f*, written over a common denominator (with `tan`, `cot`, `sec`, `csc` and `tanh` as quotients). The order of each is found from the Laurent series, so removable singularities, such as $z = 0$ for $\sin(z)/z$, are not poles.
- Polynomial factors are solved as by `solve`: exactly when possible, numerically otherwise. The order of a numerical pole is its multiplicity as a root of the denominator.
- Factors $\sin(az + b)$, $\cos(az + b)$, $\sinh(az + b)$ and $\cosh(az + b)$ have infinitely many zeros: a disc is then needed. Exponentials have no zeros.
- An error is raised when a pole falls on the boundary circle, or for functions whose poles cannot be found, such as `gamma`.
- `singularities` is an alias.

### Examples
#### Basic examples
```
> poles(1/(z^2 (z - 1)), z)
[[0, 2], [1, 1]]
```
#### Scope
Complex poles:
```
> poles(1/(z^4 + 1), z)
[[sqrt(2)*(1 + I)/2, 1], [sqrt(2)*(-1 + I)/2, 1], [-sqrt(2)*(1 + I)/2, 1], [-sqrt(2)*(-1 + I)/2, 1]]
```
Numerical poles:
```
> poles(1/(z^5 - z - 1), z)
[[1.16730397826142, 1], [0.181232444469875 - 1.08395410131771*I, 1], [-0.764884433600585 - 0.352471546031726*I, 1], [-0.764884433600585 + 0.352471546031726*I, 1], [0.181232444469875 + 1.08395410131771*I, 1]]
```
Trigonometric functions, in a disc:
```
> poles(tan(z), z, 0, 4)
[[-pi/2, 1], [pi/2, 1]]
> poles(csc(z)^2, z, 0, 4)
[[-pi, 2], [0, 2], [pi, 2]]
```
#### Properties and relations
Removable singularities are not poles:
```
> poles(sin(z)/z, z)
[]
> poles((z - 1)/(z^2 - 1), z)
[[-1, 1]]
```
#### Possible issues
Periodic functions need a disc:
```
> poles(tan(z), z)
Error: poles: cos(z) has infinitely many zeros; give a disc to look in
```
Only denominators that are polynomials or sines and cosines of linear arguments are solved:
```
> poles(1/(exp(z) - 1), z, 0, 7)
Error: poles: cannot find the zeros of exp(z) - 1
```

### See also
residues, residue, solve, roots

## residues

`residues(f, z)` gives the poles of *f* with the residue of *f* at each, as pairs `[z0, residue]`.

`residues(f, z, c, r)` gives only those inside the disc $|z - c| < r$.

### Details
- The poles are found as by `poles`, and the residue at each as by `residue`. At numerical simple poles, the residue $g(z_0)/h'(z_0)$ is computed numerically.
- The sum of all the residues of a rational function, including the residue at infinity, is 0. When the degree of the denominator exceeds that of the numerator by at least 2, the residue at infinity vanishes, so the finite residues sum to 0.

### Examples
#### Basic examples
```
> residues(tan(z), z, 0, 2)
[[-pi/2, -1], [pi/2, -1]]
```
#### Scope
```
> residues(z/(z^2 - 3z + 2), z)
[[1, -1], [2, 2]]
> residues(1/(z^5 - 1), z)
[[1, 1/5], [0.309016994374947 - 0.951056516295154*I, 0.0618033988749894 - 0.190211303259031*I], [-0.809016994374947 - 0.587785252292473*I, -0.16180339887499 - 0.117557050458495*I], [-0.809016994374948 + 0.587785252292473*I, -0.161803398874989 + 0.117557050458495*I], [0.309016994374947 + 0.951056516295154*I, 0.0618033988749895 + 0.190211303259031*I]]
```
#### Applications
The integral $\int_{-\infty}^{\infty}\frac{dx}{x^4 + 1}$ is $2\pi i$ times the sum of the residues in the upper half plane:
```
> rs = residues(1/(z^4 + 1), z)
rs = [[sqrt(2)*(1 + I)/2, -sqrt(2)*(1 + I)/8], [sqrt(2)*(-1 + I)/2, -sqrt(2)*(-1 + I)/8], [-sqrt(2)*(1 + I)/2, sqrt(2)*(1 + I)/8], [-sqrt(2)*(-1 + I)/2, sqrt(2)*(-1 + I)/8]]
> simplify(2 pi I total(map(p -> p[2], select(p -> im(p[1]) > 0, rs))))
sqrt(2)*pi/2
> N(sqrt(2) pi/2)
2.22144146907918
> nintegrate(1/(x^4 + 1), x, -oo, oo)
2.22144146907918
```
#### Properties and relations
The residues of a rational function with a denominator of degree at least two more than the numerator sum to 0:
```
> rs = residues(z/((z - 1)(z - 2)(z - 3)), z)
rs = [[1, 1/2], [2, -2], [3, 3/2]]
> total(map(p -> p[2], rs))
0
```

### See also
residue, poles, contour_integral

## contour_integral

`contour_integral(f, z, c, r)` gives the integral $\oint f\,dz$ counterclockwise around the circle $|z - c| = r$.

### Details
- By the **residue theorem**: $\oint_\gamma f\,dz = 2\pi i\sum \operatorname{Res}(f, z_k)$, summed over the poles $z_k$ inside the circle.
- *f* must be meromorphic inside and on the circle; an error is raised when a pole lies on the circle.
- With numerical poles the result is a float.
- `contour` is an alias.

### Examples
#### Basic examples
```
> contour_integral(1/z, z, 0, 1)
2*I*pi
```
#### Scope
Poles of higher order:
```
> contour_integral(exp(z)/z^2, z, 0, 1)
2*I*pi
> contour_integral(exp(z)/(z - 1)^3, z, 0, 2)
e*I*pi
```
Circles not centered at 0:
```
> contour_integral(1/(z^2 + 1), z, I, 1)
pi
```
Trigonometric functions:
```
> contour_integral(1/sin(z), z, 0, 4)
-2*I*pi
> contour_integral(cot(z), z, 0, 10)
14*I*pi
```
#### Applications
The **argument principle**: $\frac{1}{2\pi i}\oint f'/f\,dz$ is the number of zeros minus the number of poles inside the contour, counted with multiplicity. Here $f = (z^2 + 1)/z^3$ has two zeros and a pole of order 3:
```
> f(z) = (z^2 + 1)/z^3
f(z) = (z^2 + 1)/z^3
> contour_integral(diff(f(z), z)/f(z), z, 0, 2)/(2 pi I)
-1
```
Count the roots of $z^5 - 1$ near 1:
```
> contour_integral(5z^4/(z^5 - 1), z, 1, 1/2)/(2 pi I)
1
> contour_integral(5z^4/(z^5 - 1), z, 0, 2)/(2 pi I)
5.0
```
**Cauchy's integral formula**: $f^{(n)}(a) = \frac{n!}{2\pi i}\oint\frac{f(z)}{(z - a)^{n+1}}dz$:
```
> 2!/(2 pi I) contour_integral(cos(z)/z^3, z, 0, 1)
-1
> subs(diff(cos(z), z, 2), z, 0)
-1
```
#### Properties and relations
**Cauchy's theorem**: the integral of an analytic function vanishes:
```
> contour_integral(z^2, z, 0, 1)
0
```
Poles outside the circle do not count:
```
> contour_integral(1/(z - 2), z, 0, 1)
0
```
#### Possible issues
Poles on the contour:
```
> contour_integral(1/(z - 1), z, 0, 1)
Error: contour_integral: the pole 1 lies on the contour
```

### See also
residues, residue, poles, integrate

## laurent

`laurent(f, z, z0, n)` gives the Laurent series of *f* around $z_0$, up to the term in $(z - z_0)^{n-1}$.

`laurent(f, z, z0)` stops at order 4.

### Details
- The series $\sum_{k \ge -m} a_k (z - z_0)^k$, with finitely many negative powers: *f* may have a pole at $z_0$ but not an essential singularity.
- Computed as by `series`, which handles poles the same way.
- The coefficient $a_{-1}$ is the residue, and the number of negative powers is the order of the pole.

### Examples
#### Basic examples
```
> laurent(exp(z)/z^2, z, 0, 3)
1/z^2 + 1/z + 1/2 + z/6 + z^2/24 + O(z^3)
```
#### Scope
Around other points:
```
> laurent(1/(z (z - 1)), z, 1, 3)
1/(z - 1) - 1 + (z - 1) - (z - 1)^2 + O((z - 1)^3)
> laurent(1/(z^2 - 1), z, 1, 2)
1/(2*(z - 1)) - 1/4 + (z - 1)/8 + O((z - 1)^2)
```
Trigonometric functions:
```
> laurent(cot(z), z, 0, 5)
1/z - z/3 - z^3/45 + O(z^5)
> laurent(1/sin(z)^2, z, 0, 4)
1/z^2 + 1/3 + z^2/15 + O(z^4)
```
#### Applications
The generating function of the Bernoulli numbers, $\frac{z}{e^z - 1} = \sum B_n\frac{z^n}{n!}$, gives $B_0 = 1$, $B_1 = -1/2$, $B_2 = 1/6$, $B_3 = 0$, $B_4 = -1/30$:
```
> laurent(z/(exp(z) - 1), z, 0, 6)
1 - z/2 + z^2/12 - z^4/720 + O(z^6)
```
#### Properties and relations
The Laurent series around 0 of $1/(z(z-1))$, convergent for $0 < |z| < 1$:
```
> laurent(1/(z (z - 1)), z, 0)
-1/z - 1 - z - z^2 - z^3 + O(z^4)
```
#### Possible issues
Essential singularities are not expanded:
```
> laurent(exp(1/z), z, 0)
series(exp(1/z), z, 0, 4)
```

### See also
series, residue, poles

## is_analytic

`is_analytic(f, z)` tests whether $f(z)$ satisfies the Cauchy–Riemann equations, where it is defined.

`is_analytic(f)` uses the only variable of *f*.

### Details
- Substitutes $z = x + iy$ with real *x* and *y*, splits $f = u + iv$ as `expand_complex` does, and checks $u_x = v_y$ and $u_y = -v_x$ symbolically.
- Points where *f* is undefined are ignored: $1/z$ is analytic on $\mathbb{C}\setminus\{0\}$, and is reported as analytic.
- Functions of $\bar z$, $|z|$, $\operatorname{Re} z$ or $\operatorname{Im} z$ are not analytic, unless constant.
- `analytic` and `holomorphic` are aliases.

### Examples
#### Basic examples
```
> is_analytic(z^2 + exp(z), z)
true
> is_analytic(conjugate(z), z)
false
```
#### Scope
```
> is_analytic(sin(z)/z, z)
true
> is_analytic(1/z, z)
true
> is_analytic(abs(z)^2, z)
false
> is_analytic(re(z), z)
false
> is_analytic(exp(conjugate(z)), z)
false
```
#### Properties and relations
$f$ is analytic exactly when its real and imaginary parts satisfy the Cauchy–Riemann equations:
```
> expand_complex(exp(x + I y))
cos(y)*exp(x) + I*exp(x)*sin(y)
> cauchy_riemann(exp(x) cos(y), exp(x) sin(y), x, y)
true
```

### See also
cauchy_riemann, harmonic_conjugate, expand_complex

## cauchy_riemann

`cauchy_riemann(u, v, x, y)` tests whether $u + iv$ satisfies the Cauchy–Riemann equations in the variables *x* and *y*: $u_x = v_y$ and $u_y = -v_x$.

### Details
- The two equations are checked after `simplify`, everywhere *u* and *v* are defined.
- With continuous partial derivatives, they are equivalent to $u + iv$ being analytic as a function of $z = x + iy$.

### Examples
#### Basic examples
```
> cauchy_riemann(x^2 - y^2, 2x y, x, y)
true
```
#### Scope
```
> cauchy_riemann(exp(x) cos(y), exp(x) sin(y), x, y)
true
> cauchy_riemann(x, -y, x, y)
false
```
#### Properties and relations
A harmonic conjugate satisfies the equations by construction:
```
> u = x^3 - 3x y^2
u = x^3 - 3*x*y^2
> v = harmonic_conjugate(u, x, y)
v = 3*x^2*y - y^3
> cauchy_riemann(u, v, x, y)
true
```

### See also
is_analytic, harmonic_conjugate, diff

## harmonic_conjugate

`harmonic_conjugate(u, x, y)` gives a function $v(x, y)$ such that $u + iv$ is analytic.

### Details
- *u* must be harmonic: $u_{xx} + u_{yy} = 0$. Otherwise there is an error.
- $v$ is found by integrating the Cauchy–Riemann equations: $v = \int u_x\,dy + g(x)$, with $g'(x) = -u_y - \partial_x\int u_x\,dy$.
- The harmonic conjugate is unique up to an additive constant; the one returned has constant 0.

### Examples
#### Basic examples
```
> harmonic_conjugate(x^2 - y^2, x, y)
2*x*y
```
#### Scope
```
> harmonic_conjugate(x^3 - 3x y^2, x, y)
3*x^2*y - y^3
> harmonic_conjugate(exp(x) cos(y), x, y)
exp(x)*sin(y)
> harmonic_conjugate(sin(x) cosh(y), x, y)
cos(x)*sinh(y)
```
#### Applications
Recover the analytic function $f = u + iv$ with $u = e^x\cos y$: it is $e^z$.
```
> v = harmonic_conjugate(exp(x) cos(y), x, y)
v = exp(x)*sin(y)
> expand_complex(exp(x + I y)) - (exp(x) cos(y) + I v)
0
```
#### Possible issues
Functions that are not harmonic:
```
> harmonic_conjugate(x^2 + y^2, x, y)
Error: harmonic_conjugate: the function is not harmonic, or the integrals failed
```

### See also
cauchy_riemann, is_analytic, diff
