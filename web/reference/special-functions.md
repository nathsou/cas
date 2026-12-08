# Special functions

The special functions keep their exact values where they are known: $\zeta(2) = \pi^2/6$, $\psi(1) = -\gamma$, $W(2e^2) = 2$, $J_{1/2}(x) = \sqrt{2/(\pi x)}\,\sin x$. Elsewhere they stay symbolic, and `diff`, `limit`, `sum` and `integrate` know them: $\int \sin(x)/x\,dx = \operatorname{Si}(x)$, $\sum 1/k^3 = \zeta(3)$.

Their numerical values come from series, asymptotic expansions and the arithmetic-geometric mean, computed in decimal arithmetic with enough extra digits to absorb cancellation. `N(e, d)` gives them to any number of digits, each one correct. Float arguments give floats, and they can be plotted.

```
> zeta(4)
pi^4/90
> sum(1/k^3, k, 1, oo)
zeta(3)
> N(zeta(3), 30)
1.20205690315959428539973816151
> integrate(sin(x)/x, x, 0, oo)
pi/2
> diff(besselj(0, x), x)
-besselj(1, x)
```

## erfc

`erfc(x)` gives the complementary error function $\operatorname{erfc}(x) = 1 - \operatorname{erf}(x) = \frac{2}{\sqrt\pi}\int_x^\infty e^{-t^2}\,dt$.

### Details
- For large $x$, $\operatorname{erfc}(x)$ is tiny, and computing it as $1 - \operatorname{erf}(x)$ in floating point would give 0; `erfc` computes it directly, with a continued fraction.
- $\operatorname{erfc}(0) = 1$, $\operatorname{erfc}(\infty) = 0$ and $\operatorname{erfc}(-\infty) = 2$.

### Examples
#### Basic examples
```
> erfc(0.5)
0.479500122186953
> erfc(oo)
0
```
#### Scope
Very small values:
```
> N(erfc(10), 20)
2.0884875837625447570e-45
> N(1 - erf(10.0))
0.0
```
#### Applications
The probability that a standard normal variable exceeds 6:
```
> N(erfc(6/sqrt(2))/2)
9.86587645037694e-10
```
#### Properties and relations
```
> diff(erfc(x), x)
-2/(sqrt(pi)*exp(x^2))
> N(erf(0.3) + erfc(0.3))
1.0
```

### See also
erf, normal

## zeta

`zeta(s)` gives the Riemann zeta function $\zeta(s) = \sum_{k=1}^\infty k^{-s}$, continued analytically to all $s \ne 1$.

### Details
- At even positive integers, $\zeta(2n)$ is a rational multiple of $\pi^{2n}$; at negative integers and 0 it is rational, and 0 at the negative even integers. At odd integers above 1, it stays symbolic.
- $s = 1$ is a pole: `zeta(1)` is complex infinity, `zoo`.
- Real values are computed by Borwein's accelerated alternating series for $s \ge 1/2$, and by the functional equation $\zeta(s) = 2^s\pi^{s-1}\sin\frac{\pi s}2\,\Gamma(1-s)\,\zeta(1-s)$ below.

### Examples
#### Basic examples
```
> zeta(2)
pi^2/6
> [zeta(0), zeta(-1), zeta(-2)]
[-1/2, -1/12, 0]
```
#### Scope
```
> zeta(10)
pi^10/93555
> N(zeta(3), 25)
1.202056903159594285399738
> zeta(0.5)
-1.46035450880959
```
#### Applications
Sums of powers:
```
> sum(1/k^6, k, 1, oo)
pi^6/945
> sum(1/k^5, k, 1, oo)
zeta(5)
```
The probability that two random integers are coprime is $1/\zeta(2)$:
```
> N(1/zeta(2))
0.607927101854027
```
#### Properties and relations
Euler's product over the 168 primes below 1000:
```
> N(product(1/(1 - prime(k)^-2), k, 1, 168))
1.64472519023867
> N(zeta(2))
1.64493406684823
```
A plot of the real zeta function:
```
> plot(zeta(x), x, -8, 6)
(plot of zeta(x))
```

### See also
harmonic, bernoulli, polygamma, sum

## digamma

`digamma(x)` gives the digamma function $\psi(x) = \Gamma'(x)/\Gamma(x)$.

### Details
- At positive integers, $\psi(n) = H_{n-1} - \gamma$; at half-integers, $\psi(n + \frac12) = -\gamma - 2\log 2 + \sum_{k=1}^n \frac2{2k-1}$. The non-positive integers are poles.
- `psi` is an alias.

### Examples
#### Basic examples
```
> digamma(1)
-euler_gamma
> digamma(5)
25/12 - euler_gamma
> digamma(1/2)
-2*log(2) - euler_gamma
```
#### Scope
```
> N(digamma(1/3), 20)
-3.1320337800208063230
> diff(gamma(x), x)
gamma(x)*digamma(x)
```
#### Properties and relations
The recurrence $\psi(x + 1) = \psi(x) + 1/x$:
```
> N(digamma(4.5) - digamma(3.5))
0.285714285714286
> N(1/3.5)
0.285714285714286
```

### See also
polygamma, gamma, harmonic, euler_gamma

## polygamma

`polygamma(n, x)` gives the $n$-th derivative of the digamma function, $\psi^{(n)}(x)$.

### Details
- $n$ is an integer $\ge 0$; `polygamma(0, x)` is `digamma(x)`.
- At positive integers, $\psi^{(n)}(m) = (-1)^{n+1} n! \left(\zeta(n+1) - \sum_{k<m} k^{-n-1}\right)$.

### Examples
#### Basic examples
```
> polygamma(1, 1)
pi^2/6
> polygamma(2, 1)
-2*zeta(3)
```
#### Scope
```
> polygamma(1, 3)
pi^2/6 - 5/4
> N(polygamma(3, 1/2))
97.4090910340024
```
#### Properties and relations
```
> diff(digamma(x), x, 2)
polygamma(2, x)
```

### See also
digamma, zeta

## beta

`beta(a, b)` gives the beta function $B(a, b) = \frac{\Gamma(a)\Gamma(b)}{\Gamma(a+b)} = \int_0^1 t^{a-1}(1-t)^{b-1}\,dt$.

### Details
- It is evaluated exactly when the gamma values are known: integers and half-integers.

### Examples
#### Basic examples
```
> beta(2, 3)
1/12
> beta(1/2, 1/2)
pi
```
#### Scope
```
> N(beta(1/3, 1/4), 20)
6.3535864855534215305
> diff(beta(x, 2), x)
beta(x, 2)*(digamma(x) - digamma(x + 2))
```
#### Properties and relations
The integral:
```
> integrate(t^2 (1 - t)^3, t, 0, 1)
1/60
> beta(3, 4)
1/60
```

### See also
gamma, binomial

## lambertw

`lambertw(x)` gives the principal branch of the Lambert $W$ function: the solution $w \ge -1$ of $w e^w = x$, for $x \ge -1/e$.

### Details
- $W(x e^x) = x$ for $x \ge -1$, so `lambertw(2 exp(2))` is 2; $W(0) = 0$, $W(e) = 1$ and $W(-1/e) = -1$.
- Numerical values use Newton's method.
- `productlog` is an alias.

### Examples
#### Basic examples
```
> lambertw(2 exp(2))
2
> N(lambertw(1), 30)
0.567143290409783872999968662210
```
#### Scope
```
> lambertw(-1/E)
-1
> diff(lambertw(x), x)
lambertw(x)/(x*(lambertw(x) + 1))
```
#### Applications
The solution of $x^x = 100$ is $e^{W(\log 100)}$:
```
> r = N(exp(lambertw(log(100))), 20);
> [r, r^r]
[3.5972850235404175055, 100.00000000000000000]
```
The omega constant $\Omega = W(1)$ satisfies $\Omega = e^{-\Omega}$:
```
> N(lambertw(1) - exp(-lambertw(1)), 30)
0
```

### See also
log, exp, nsolve

## Si

`Si(x)` gives the sine integral $\operatorname{Si}(x) = \int_0^x \frac{\sin t}t\,dt$.

### Details
- It is odd, and tends to $\pm\pi/2$ at $\pm\infty$.
- `sin_integral` is an alias.

### Examples
#### Basic examples
```
> integrate(sin(x)/x, x)
Si(x)
> N(Si(1), 20)
0.94608307036718301494
```
#### Scope
```
> Si(oo)
pi/2
> Si(-x)
-Si(x)
```
#### Applications
The Dirichlet integral:
```
> integrate(sin(x)/x, x, 0, oo)
pi/2
```
The Gibbs phenomenon: the overshoot of a Fourier series at a jump is $\operatorname{Si}(\pi)/(\pi/2) - 1$, about 18%:
```
> N(Si(pi)/(pi/2) - 1)
0.178979744472167
```
#### Properties and relations
```
> plot(Si(x), x, 0, 30)
(plot of Si(x))
```

### See also
Ci, sin, nintegrate

## Ci

`Ci(x)` gives the cosine integral $\operatorname{Ci}(x) = -\int_x^\infty \frac{\cos t}t\,dt = \gamma + \log x + \int_0^x \frac{\cos t - 1}t\,dt$, for $x > 0$.

### Details
- `cos_integral` is an alias.

### Examples
#### Basic examples
```
> integrate(cos(x)/x, x)
Ci(x)
> N(Ci(1), 20)
0.33740392290096813466
```
#### Scope
```
> Ci(oo)
0
> diff(Ci(2 x), x)
cos(2*x)/x
```

### See also
Si, cos, euler_gamma

## Ei

`Ei(x)` gives the exponential integral $\operatorname{Ei}(x) = -\int_{-x}^\infty \frac{e^{-t}}t\,dt$, a principal value for $x > 0$.

### Details
- Its series is $\operatorname{Ei}(x) = \gamma + \log|x| + \sum_{k\ge1} \frac{x^k}{k\,k!}$.
- `exp_integral` and `expint` are aliases.

### Examples
#### Basic examples
```
> integrate(exp(x)/x, x)
Ei(x)
> N(Ei(1), 20)
1.8951178163559367555
```
#### Scope
```
> N(Ei(-1))
-0.21938393439552
> integrate(exp(-2 x)/x, x)
Ei(-2*x)
> integrate(sinh(x)/x, x)
Ei(x)/2 - Ei(-x)/2
```

### See also
li, exp, euler_gamma

## li

`li(x)` gives the logarithmic integral $\operatorname{li}(x) = \int_0^x \frac{dt}{\log t}$, a principal value for $x > 1$.

### Details
- $\operatorname{li}(x) = \operatorname{Ei}(\log x)$. It has a singularity at $x = 1$.
- `log_integral` and `logint` are aliases.

### Examples
#### Basic examples
```
> integrate(1/log(x), x)
li(x)
> N(li(2), 20)
1.0451637801174927848
```
#### Applications
The logarithmic integral approximates the number of primes below $x$ better than $x/\log x$:
```
> [primepi(10^6), N(li(10^6)), N(10^6/log(10^6))]
[78498, 78627.5491594622, 72382.413650542]
```

### See also
Ei, primepi, log

## elliptic_k

`elliptic_k(m)` gives the complete elliptic integral of the first kind $K(m) = \int_0^{\pi/2} \frac{d\theta}{\sqrt{1 - m\sin^2\theta}}$, for $m < 1$.

### Details
- The argument is the parameter $m = k^2$, not the modulus $k$.
- Computed by the arithmetic-geometric mean: $K(m) = \frac{\pi}{2\,\operatorname{agm}(1, \sqrt{1-m})}$.
- `ellipk` is an alias.

### Examples
#### Basic examples
```
> elliptic_k(0)
pi/2
> N(elliptic_k(1/2), 20)
1.8540746773013719184
```
#### Applications
The period of a pendulum of length $L$ released at angle $\theta_0$ is $4\sqrt{L/g}\,K(\sin^2(\theta_0/2))$. At 90°, it is 18% longer than the small-angle period $2\pi\sqrt{L/g}$:
```
> N(4 elliptic_k(sin(pi/4)^2)/(2 pi))
1.1803405990161
```
#### Properties and relations
```
> nintegrate(1/sqrt(1 - sin(t)^2/2), t, 0, pi/2)
1.85407467730137
```

### See also
elliptic_e

## elliptic_e

`elliptic_e(m)` gives the complete elliptic integral of the second kind $E(m) = \int_0^{\pi/2} \sqrt{1 - m\sin^2\theta}\,d\theta$, for $m \le 1$.

### Details
- The argument is the parameter $m = k^2$. `ellipe` is an alias.

### Examples
#### Basic examples
```
> [elliptic_e(0), elliptic_e(1)]
[pi/2, 1]
> N(elliptic_e(1/2), 20)
1.3506438810476755025
```
#### Applications
The perimeter of an ellipse with semi-axes $a \ge b$ is $4a\,E(1 - b^2/a^2)$:
```
> N(4*2*elliptic_e(1 - 1/4))
9.68844822054768
```
#### Properties and relations
Legendre's relation $E(m)K(1-m) + E(1-m)K(m) - K(m)K(1-m) = \pi/2$:
```
> m = 1/3;
> N(elliptic_e(m) elliptic_k(1 - m) + elliptic_e(1 - m) elliptic_k(m) - elliptic_k(m) elliptic_k(1 - m) - pi/2, 20)
0
```

### See also
elliptic_k

## besselj

`besselj(nu, x)` gives the Bessel function of the first kind $J_\nu(x)$, a solution of $x^2y'' + xy' + (x^2 - \nu^2)y = 0$ that is finite at 0.

### Details
- $J_\nu(x) = \sum_k \frac{(-1)^k}{k!\,\Gamma(k+\nu+1)}\left(\frac x2\right)^{2k+\nu}$.
- Orders $\pm\frac12$ give elementary functions; negative integer orders reduce to positive ones, $J_{-n} = (-1)^n J_n$.
- Threads over a list of points.

### Examples
#### Basic examples
```
> N(besselj(0, 1), 20)
0.76519768655796655145
> besselj(1/2, x)
sqrt(2)*sin(x)*sqrt(1/(pi*x))
```
#### Scope
```
> diff(besselj(0, x), x)
-besselj(1, x)
> besselj(-3, x)
-besselj(3, x)
> besselj(0, [0, 2.4048255577])
[1, -2.19464561362145e-12]
```
#### Applications
The vibration modes of a drum are zeros of $J_0$:
```
> nsolve(besselj(0, x), x, 5)
5.52007811028631
```
#### Properties and relations
It satisfies Bessel's equation:
```
> y = besselj(2, x);
> N(subs(x^2 diff(y, x, 2) + x diff(y, x) + (x^2 - 4) y, x, 17/10), 20)
0
```
```
> plot([besselj(0, x), besselj(1, x), besselj(2, x)], x, 0, 20)
(plot of besselj(0, x), besselj(1, x), besselj(2, x))
```

### See also
bessely, besseli, besselk

## bessely

`bessely(nu, x)` gives the Bessel function of the second kind $Y_\nu(x)$, for $x > 0$.

### Details
- $Y_\nu = \frac{J_\nu \cos\nu\pi - J_{-\nu}}{\sin \nu\pi}$, and its limit at integer orders. It tends to $-\infty$ at 0.

### Examples
#### Basic examples
```
> N(bessely(0, 1), 20)
0.088256964215676957983
> bessely(1/2, x)
-sqrt(2)*cos(x)*sqrt(1/(pi*x))
```
#### Properties and relations
The Wronskian $J_\nu Y_\nu' - J_\nu' Y_\nu = \frac{2}{\pi x}$:
```
> w = besselj(1, x) diff(bessely(1, x), x) - diff(besselj(1, x), x) bessely(1, x);
> N(subs(w - 2/(pi x), x, 3), 20)
0
```

### See also
besselj, besselk

## besseli

`besseli(nu, x)` gives the modified Bessel function of the first kind $I_\nu(x) = \sum_k \frac{1}{k!\,\Gamma(k+\nu+1)}\left(\frac x2\right)^{2k+\nu}$.

### Examples
#### Basic examples
```
> N(besseli(0, 1), 20)
1.2660658777520083356
> besseli(1/2, x)
sqrt(2)*sinh(x)*sqrt(1/(pi*x))
```
#### Applications
The von Mises distribution on the circle has density $e^{\kappa\cos\theta}/(2\pi I_0(\kappa))$:
```
> N(nintegrate(exp(2 cos(t)), t, 0, 2 pi)/(2 pi besseli(0, 2)))
1.0
```

### See also
besselk, besselj

## besselk

`besselk(nu, x)` gives the modified Bessel function of the second kind $K_\nu(x)$, for $x > 0$.

### Details
- $K_\nu = \frac\pi2\,\frac{I_{-\nu} - I_\nu}{\sin\nu\pi}$, and its limit at integer orders. $K_{-\nu} = K_\nu$.
- It decays like $e^{-x}$, so values at large $x$ need many digits of cancellation, which the computation provides.

### Examples
#### Basic examples
```
> N(besselk(0, 1), 20)
0.42102443824070833334
> besselk(1/2, x)
sqrt(2)*sqrt(pi/x)/(2*exp(x))
```
#### Scope
```
> N(besselk(1, 50), 15)
3.44410222671756e-23
```

### See also
besseli, bessely

## bernoulli

`bernoulli(n)` gives the Bernoulli number $B_n$, defined by $\frac{t}{e^t - 1} = \sum_n B_n \frac{t^n}{n!}$.

### Details
- $B_1 = -\frac12$, and $B_n = 0$ for odd $n > 1$.

### Examples
#### Basic examples
```
> seq(bernoulli(n), n, 0, 10)
[1, -1/2, 1/6, 0, -1/30, 0, 1/42, 0, -1/30, 0, 5/66]
```
#### Properties and relations
The generating function:
```
> series(t/(exp(t) - 1), t, 0, 8)
1 - t/2 + t^2/12 - t^4/720 + t^6/30240 + O(t^8)
```
Values of zeta:
```
> [zeta(-5), -bernoulli(6)/6]
[-1/252, -1/252]
```

### See also
zeta, harmonic
