# π by algorithms

Floats have about 15 significant digits, so `N(pi)` stops there. But integers and fractions are exact, of any size: with them we can compute $\pi$ to 100 digits, by three independent methods, and check that they agree. On the way: slow series, fast series, and an iteration that doubles the number of correct digits at each step.

```cas
N(pi)
```

## Series that converge slowly

**Leibniz** (1674): $\frac{\pi}{4} = 1 - \frac13 + \frac15 - \frac17 + \cdots$, from $\arctan 1 = \frac{\pi}{4}$. A thousand terms give only three digits; the error after $n$ terms is about $\frac1n$.

```cas
leibniz(n) = 4 sum((-1)^k/(2k + 1), k, 0, n)
N(map(leibniz, [10, 100, 1000]))
```

**Euler** (1734): $\sum \frac{1}{k^2} = \frac{\pi^2}{6}$, the Basel problem:

```cas
sum(1/k^2, k, 1, oo)
basel(n) = sqrt(6 sum(1/k^2, k, 1, n))
N(map(basel, [10, 100, 1000]))
```

**Wallis** (1656): $\frac{\pi}{2} = \frac21\cdot\frac23\cdot\frac43\cdot\frac45\cdot\frac65\cdot\frac67\cdots = \prod_{k\ge1}\frac{4k^2}{4k^2 - 1}$:

```cas
wallis(n) = 2 product(4k^2/(4k^2 - 1), k, 1, n)
N(map(wallis, [10, 100, 1000]))
```

## Machin's formula

The series of $\arctan x = x - \frac{x^3}{3} + \frac{x^5}{5} - \cdots$ converges fast when $x$ is small. Machin (1706) found
$$\frac{\pi}{4} = 4\arctan\frac15 - \arctan\frac{1}{239},$$
which he used to compute 100 digits by hand. Check it exactly with the addition formula for the tangent, $\tan(a + b) = \frac{\tan a + \tan b}{1 - \tan a\tan b}$: four times $\arctan\frac15$ has tangent $\frac{120}{119}$, and taking away $\arctan\frac1{239}$ leaves tangent 1.

```cas
add(p, q) = (p + q)/(1 - p q)
t4 = add(add(1/5, 1/5), add(1/5, 1/5))
add(t4, -1/239)
```

Each term of the series for $\arctan\frac15$ gains $\log_{10}25 \approx 1.4$ digits, so 75 terms give more than 100 digits. The sum is a single, exact fraction:

```cas
at(x, n) = sum((-1)^k x^(2k + 1)/(2k + 1), k, 0, n)
machin = 16 at(1/5, 75) - 4 at(1/239, 25);
length(digits(denom(machin)))
```

Multiply by $10^{100}$ and round down to read the digits:

```cas
d1 = floor(10^100 machin)
```

## Chudnovsky's series

Ramanujan (1914) found series for $\frac1\pi$ that gain several digits per term, such as
$$\frac{1}{\pi} = \frac{2\sqrt2}{9801}\sum_{k \ge 0}\frac{(4k)!\,(1103 + 26390k)}{(k!)^4\,396^{4k}}.$$
Two terms already exhaust the precision of a float:

```cas
ramanujan(n) = 9801/(2 sqrt(2) sum((4k)! (1103 + 26390k)/((k!)^4 * 396^(4k)), k, 0, n))
N(map(ramanujan, [0, 1]) - pi)
```

The Chudnovsky brothers (1988) found a series in the same spirit that gains 14 digits per term, used for most records since:
$$\pi = \frac{426880\sqrt{10005}}{\sum_{k\ge0}\frac{(-1)^k(6k)!\,(13591409 + 545140134k)}{(3k)!\,(k!)^3\,640320^{3k}}}.$$

Eight terms are enough for 100 digits. The square root is computed exactly as an integer: `isqrt(10005 * 10^200)` is $\lfloor\sqrt{10005}\cdot10^{100}\rfloor$.

```cas
chud = sum((-1)^k (6k)! (13591409 + 545140134k)/((3k)! (k!)^3 * 640320^(3k)), k, 0, 7);
d2 = floor(426880 isqrt(10005 * 10^200)/chud)
d1 - d2
```

The two methods agree on all 100 digits.

## The Gauss–Legendre algorithm

Gauss's **arithmetic–geometric mean**: replace $a$ and $b$ by their arithmetic mean $\frac{a + b}{2}$ and their geometric mean $\sqrt{ab}$. The two converge to each other extremely fast. Brent and Salamin (1975) turned it into an algorithm for $\pi$: start with $a = 1$, $b = \frac{1}{\sqrt2}$, $t = \frac14$, $p = 1$, and repeat
$$a' = \tfrac{a + b}{2},\quad b' = \sqrt{ab},\quad t' = t - p(a - a')^2,\quad p' = 2p;$$
then $\pi \approx \frac{(a + b)^2}{4t}$.

Here the numbers are integers scaled by $10^{110}$ (fixed-point arithmetic), with `isqrt` for the square roots, so the 10 extra digits absorb the rounding:

```cas
S = 10^110;
gl(s) = [floor((s[1] + s[2])/2), isqrt(s[1] s[2]), s[3] - s[4] floor(((s[1] - s[2])/2)^2/S), 2 s[4]]
estimate(s) = floor((s[1] + s[2])^2/(4 s[3])/10^10)
```

Each iteration **doubles** the number of correct digits: one step gives 3, then 9, 19, 41, 84, and the sixth step all 100.

```cas
steps = nestlist(gl, [S, isqrt(S^2/2), S/4, 1], 7);
correct(d) = length(digits(d1)) - length(digits(abs(d - d1)))
map(s -> correct(estimate(s)), rest(steps))
```

```cas
d3 = estimate(last(steps))
d3 - d1
```

Three algorithms, from three centuries, agree on 100 digits:

$\pi = 3.$1415926535 8979323846 2643383279 5028841971 6939937510 5820974944 5923078164 0628620899 8628034825 3421170679…

## Digits in base 16

The Bailey–Borwein–Plouffe formula (1995),
$$\pi = \sum_{k\ge0}\frac{1}{16^k}\left(\frac{4}{8k + 1} - \frac{2}{8k + 4} - \frac{1}{8k + 5} - \frac{1}{8k + 6}\right),$$
was found by a computer search. It allows computing the $n$-th hexadecimal digit of $\pi$ without the previous ones. Each term gains 1.2 decimal digits:

```cas
bbp(n) = sum((4/(8k + 1) - 2/(8k + 4) - 1/(8k + 5) - 1/(8k + 6))/16^k, k, 0, n)
bbp(2)
N(map(n -> bbp(n) - pi, [0, 2, 5, 10]))
```

## Continued fractions

The best rational approximations of $\pi$ come from its continued fraction $\pi = 3 + \cfrac{1}{7 + \cfrac{1}{15 + \cfrac{1}{1 + \cfrac{1}{292 + \cdots}}}}$. Its terms are read from the 100-digit approximation:

```cas
cf(x, n) = map(first, nestlist(p -> [floor(1/(p[2] - p[1])), 1/(p[2] - p[1])], [floor(x), x], n))
terms = cf(d1/10^100, 10)
```

Cutting the continued fraction gives the convergents $3$, $\frac{22}{7}$, $\frac{333}{106}$, $\frac{355}{113}$, … The large term 292 makes $\frac{355}{113}$ (Zu Chongzhi, 5th century) exceptionally good: six correct decimals with a three-digit denominator.

```cas
convergent(ts) = fold((acc, t) -> t + 1/acc, reverse(ts), oo)
convs = map(n -> convergent(seq(terms[k], k, 1, n)), range(5))
N(convs - pi)
```
