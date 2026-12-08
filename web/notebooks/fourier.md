# Fourier series

A periodic function, even a discontinuous one, is a sum of sines and cosines. On $[-\pi, \pi]$,
$$f(x) = \frac{a_0}{2} + \sum_{n \ge 1}\left(a_n\cos nx + b_n\sin nx\right),$$
with the coefficients
$$a_n = \frac1\pi\int_{-\pi}^{\pi} f(x)\cos nx\,dx,\qquad b_n = \frac1\pi\int_{-\pi}^{\pi} f(x)\sin nx\,dx.$$

`integrate` computes them for a general $n$.

## The square wave

The square wave is $-1$ on $(-\pi, 0)$ and $1$ on $(0, \pi)$. It is odd, so the $a_n$ vanish, and $b_n = \frac{2}{\pi}\int_0^\pi \sin nx\,dx$:

```cas
b(n) = 2/pi integrate(sin(n x), x, 0, pi)
b(n)
map(b, range(8))
```

The formula holds for every $n$; for integers, $\cos n\pi = (-1)^n$, so $b_n = \frac{4}{n\pi}$ for odd $n$ and 0 for even $n$. The partial sums:

```cas
square(m, x) = sum(4 sin((2k - 1) x)/(pi (2k - 1)), k, 1, m)
square(3, x)
```

```cas
plot([sign(x), square(1, x), square(3, x), square(10, x)], x, -pi, pi)
```

### The Gibbs phenomenon

Near the jump, the partial sums overshoot. Zoom in on the plot above near $x = 0$: the overshoot does not shrink as $m$ grows, it only gets narrower. The maximum of the $m$-th partial sum is near $x = \frac{\pi}{2m}$:

```cas
N(map(m -> square(m, pi/(2m)), [10, 100, 1000]))
```

It tends to $\frac2\pi\operatorname{Si}(\pi) \approx 1.17898$: about 9% of the jump, which is 2, on each side. With the sine integral computed numerically:

```cas
2/pi nintegrate(sin(t)/t, t, 0, pi)
```

### Leibniz's series

At $x = \frac\pi2$ the square wave is 1, and $\sin\frac{(2k - 1)\pi}{2} = (-1)^{k-1}$, which gives
$$1 = \frac4\pi\left(1 - \frac13 + \frac15 - \cdots\right),\qquad \frac\pi4 = 1 - \frac13 + \frac15 - \cdots$$

```cas
square(4, pi/2)
N(square(1000, pi/2))
```

## The sawtooth

$f(x) = x$ on $(-\pi, \pi)$, repeated: also odd.

```cas
saw(n) = 1/pi integrate(x sin(n x), x, -pi, pi)
saw(n)
map(saw, range(6))
```

So $b_n = \frac{2(-1)^{n+1}}{n}$, and
$$x = 2\left(\sin x - \frac{\sin 2x}{2} + \frac{\sin 3x}{3} - \cdots\right).$$

```cas
sawsum(m, x) = sum(2 (-1)^(n + 1) sin(n x)/n, n, 1, m)
plot([x, sawsum(3, x), sawsum(20, x)], x, -pi, pi)
```

### Parseval's identity

The energy of a function is the sum of the energies of its harmonics:
$$\frac1\pi\int_{-\pi}^{\pi} f(x)^2\,dx = \frac{a_0^2}{2} + \sum_{n\ge1}\left(a_n^2 + b_n^2\right).$$

For the sawtooth, the left side is $\frac{2\pi^2}{3}$, and the right side is $\sum \frac{4}{n^2}$:

```cas
1/pi integrate(x^2, x, -pi, pi)
sum(4/n^2, n, 1, oo)
```

The two agree: Parseval's identity proves Euler's $\sum \frac{1}{n^2} = \frac{\pi^2}{6}$.

## The triangle wave

$|x|$ is even and continuous, so its series has only cosines, and its coefficients decay like $\frac{1}{n^2}$ instead of $\frac1n$: the series converges fast and uniformly, without any Gibbs overshoot.

```cas
tri(n) = 2/pi integrate(x cos(n x), x, 0, pi)
tri(n)
map(tri, range(6))
```

```cas
a0 = 2/pi integrate(x, x, 0, pi)
trisum(m, x) = a0/2 + sum(tri(2k - 1) cos((2k - 1) x), k, 1, m)
plot([abs(x), trisum(1, x), trisum(3, x)], x, -pi, pi)
```

Already three terms are hard to tell from $|x|$. The maximum error:

```cas
N(map(m -> trisum(m, 0), [1, 3, 10, 100]))
```

At $x = 0$ the series gives $\frac\pi2 - \frac4\pi\sum\frac{1}{(2k - 1)^2} = 0$, another way to the Basel problem: $\sum_{k \ge 1}\frac{1}{(2k - 1)^2} = \frac{\pi^2}{8}$.

```cas
sum(1/(2k - 1)^2, k, 1, oo)
```
