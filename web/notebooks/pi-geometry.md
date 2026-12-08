# π by geometry

$\pi$ is the ratio of the circumference of a circle to its diameter, and the area of a circle of radius 1. Every method in this notebook measures a circle: by polygons, by counting points, by areas, and by chance. Its companion, *π by algorithms*, computes $\pi$ from series and iterations, to many more digits.

```cas
N(pi)
```

## Polygons

A regular $n$-gon inscribed in the unit circle has perimeter $2n\sin\frac{\pi}{n}$; the circumscribed one, $2n\tan\frac{\pi}{n}$. Half the perimeters bracket $\pi$:
$$n\sin\frac{\pi}{n} < \pi < n\tan\frac{\pi}{n}.$$

For small $n$ these are exact radicals:

```cas
ns = [4, 6, 8, 12]
inner = map(n -> n sin(pi/n), ns)
outer = map(n -> n tan(pi/n), ns)
```

```cas
N(inner)
N(outer)
```

### Archimedes' algorithm

Archimedes did not know $\sin$ and $\tan$ of $\frac{\pi}{96}$. He started from the hexagon, where the half perimeters are $3$ and $2\sqrt3$, and doubled the number of sides four times, to 96. Doubling uses only the means of the two values $a$ (outside) and $b$ (inside):
$$a' = \frac{2ab}{a + b}\ \text{(harmonic mean)},\qquad b' = \sqrt{a'b}\ \text{(geometric mean)}.$$

```cas
double(p) = [2 p[1] p[2]/(p[1] + p[2]), sqrt(2 p[1] p[2]^2/(p[1] + p[2]))]
archimedes = nestlist(double, [2 sqrt(3.0), 3.0], 4)
```

With the 96-gon, $3.14103 < \pi < 3.14271$. Archimedes rounded these, with the square roots done by hand, to $3\frac{10}{71} < \pi < 3\frac17$:

```cas
N([223/71, 22/7])
```

Each doubling divides the gap by about 4: the error is of order $\frac{1}{n^2}$.

```cas
map(p -> p[1] - p[2], nestlist(double, [2 sqrt(3.0), 3.0], 10))
```

### Viète's formula

The areas of the inscribed $2^k$-gons, starting from the square, give the first infinite product in history (Viète, 1593):
$$\frac{2}{\pi} = \sqrt{\tfrac12}\cdot\sqrt{\tfrac12 + \tfrac12\sqrt{\tfrac12}}\cdot\sqrt{\tfrac12 + \tfrac12\sqrt{\tfrac12 + \tfrac12\sqrt{\tfrac12}}}\cdots$$

Each factor comes from the previous one by $t \mapsto \sqrt{\frac12 + \frac t2}$:

```cas
nestlist(t -> sqrt(1/2 + t/2), sqrt(1/2), 2)
viete(k) = 2/fold((a, b) -> a b, nestlist(t -> sqrt(1/2 + t/2), sqrt(0.5), k), 1)
map(viete, [1, 2, 5, 10, 20])
```

## Counting lattice points

The disc of radius $r$ contains about $\pi r^2$ points with integer coordinates (Gauss). Column $x$ of the disc holds the $2\lfloor\sqrt{r^2 - x^2}\rfloor + 1$ points with $|y| \le \sqrt{r^2 - x^2}$, and `isqrt` computes the floor of the square root exactly:

```cas
lattice(r) = total(map(x -> 2 isqrt(r^2 - x^2) + 1, range(-r, r)))
counts = map(lattice, [10, 100, 1000])
```

```cas
N(map(k -> counts[k]/[10, 100, 1000][k]^2, range(3)))
```

The error grows more slowly than the perimeter $2\pi r$: how much more slowly is the *Gauss circle problem*, open since 1800.

## Areas

The area under $\sqrt{1 - x^2}$ from 0 to 1 is a quarter of the unit disc:

```cas
4 integrate(sqrt(1 - x^2), x, 0, 1)
```

Approximating that area with $n$ rectangles (the midpoint rule):

```cas
mids(n) = 4 total(map(k -> sqrt(1 - ((k - 0.5)/n)^2), range(n)))/n
map(mids, [10, 100, 1000, 10000])
```

The error decreases like $n^{-3/2}$ only: the slope of the circle is infinite at $x = 1$, which spoils the usual $n^{-2}$ of the midpoint rule.

```cas
map(n -> mids(n) - N(pi), [10, 100, 1000, 10000])
```

## Monte Carlo

Throw points uniformly into the square $[-1, 1]^2$. The fraction that falls in the unit disc tends to the ratio of the areas, $\frac{\pi}{4}$.

```cas
n = 20000
pts = random(-1, 1, [n, 2]);
inside = select(p -> p[1]^2 + p[2]^2 <= 1, pts);
N(4 length(inside)/n)
```

```cas
listplot(seq(inside[k], k, 1, 2000))
```

The error of a Monte Carlo estimate decreases like $\frac{1}{\sqrt n}$: a hundred times more points for one more digit. Run the cells again for new random points.

### Buffon's needle

Drop a needle of length 1 on a floor of parallel lines spaced 1 apart. It crosses a line with probability $\frac{2}{\pi}$ (Buffon, 1777). The needle's centre is at distance $d \in [0, \frac12]$ from the nearest line and its angle with the lines is $\theta \in [0, \frac{\pi}{2}]$; it crosses when $d \le \frac12\sin\theta$.

```cas
m = 20000
d = random(0, 1/2, m);
theta = random(0, pi/2, m);
crossings = length(select(k -> d[k] <= sin(theta[k])/2, range(m)))
N(2 m/crossings)
```
