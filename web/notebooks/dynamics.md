# Iteration and chaos

Take a function $g$ and a starting value $x_0$, and apply $g$ again and again:
$$x_{n+1} = g(x_n).$$
This simple process, a **discrete dynamical system**, can settle on a value, cycle forever, or wander in a way that looks random although nothing in it is. `nestlist(g, x0, n)` gives $x_0, x_1, \ldots, x_n$.

## Fixed points

Press the cosine key of a calculator again and again: whatever you start from, the display settles on $0.739085\ldots$

```cas
nestlist(cos, 1.0, 10)
```

```cas
last(nestlist(cos, 1.0, 100))
```

The limit is a **fixed point**: a solution of $\cos x = x$. Iterating found it without solving anything:

```cas
nsolve(cos(x) == x, x, 1)
```

Why does it converge? Near a fixed point $x^*$, $g(x) \approx x^* + g'(x^*)(x - x^*)$, so each step multiplies the error by about $g'(x^*)$. The fixed point **attracts** when $|g'(x^*)| < 1$ and **repels** when $|g'(x^*)| > 1$. Here $|{-\sin x^*}| \approx 0.67$:

```cas
dottie = last(nestlist(cos, 1.0, 100))
-sin(dottie)
```

So the error shrinks by a factor of about 0.67 per step: linearly, one digit every 6 steps. The **cobweb** picture shows it: go from the curve $y = g(x)$ to the diagonal $y = x$ and back.

```cas
plot([cos(x), x], x, 0, 1.6)
```

The same equation in another form can repel. $x = \arccos x$ has the same fixed point, but there $|g'| = 1/0.67 > 1$, and the iterates run away from $0.739$:

```cas
nestlist(acos, 0.74, 10)
```

## The golden ratio

The fixed point of $x \mapsto 1 + \frac1x$ satisfies $x^2 = x + 1$: it is the **golden ratio** $\varphi$.

```cas
solve(x == 1 + 1/x, x)
```

In exact arithmetic the iterates from 1 are ratios of consecutive **Fibonacci numbers**, $F_{n+1}/F_n$:

```cas
nestlist(t -> 1 + 1/t, 1, 10)
```

```cas
seq(fibonacci(n + 1)/fibonacci(n), n, 1, 10)
```

They approach $\varphi$ from both sides, alternately, because $g'(\varphi) = -1/\varphi^2 \approx -0.38$ is negative:

```cas
phi = (1 + sqrt(5))/2
N(map(r -> r - phi, nestlist(t -> 1 + 1/t, 1, 10)))
```

The Fibonacci recurrence $F_{n+1} = F_n + F_{n-1}$ is itself an iteration, of a vector by a matrix:
$$\begin{pmatrix}F_{n+1}\\F_n\end{pmatrix} = \begin{pmatrix}1 & 1\\1 & 0\end{pmatrix}\begin{pmatrix}F_n\\F_{n-1}\end{pmatrix}.$$
The powers of the matrix contain the Fibonacci numbers, and its eigenvalues are $\varphi$ and $-1/\varphi$. That gives **Binet's formula** $F_n = \frac{\varphi^n - (-1/\varphi)^n}{\sqrt5}$:

```cas
F = [[1, 1], [1, 0]]
F^10
eigenvals(F)
```

```cas
binet(n) = (phi^n - (-1/phi)^n)/sqrt(5)
[simplify(binet(10)), fibonacci(10)]
```

## Continued fractions

Every real number $x$ can be written
$$x = a_0 + \cfrac{1}{a_1 + \cfrac{1}{a_2 + \cfrac{1}{\ddots}}}$$
with integers $a_k \ge 1$ after $a_0$. The terms come from an iteration on the fractional part: take $a = \lfloor t \rfloor$, then continue with $1/(t - a)$. In exact arithmetic it gives the true terms, even for irrational numbers:

```cas
step(s) = [floor(1/s[2]), 1/s[2] - floor(1/s[2])]
cf(x, n) = map(s -> s[1], nestlist(step, [floor(x), x - floor(x)], n - 1))
cf(sqrt(2), 10)
```

The golden ratio is all ones, the slowest continued fraction there is: in that sense $\varphi$ is the irrational number hardest to approximate by fractions.

```cas
cf(phi, 10)
```

Square roots are periodic (Lagrange's theorem), and $e$ has a famous pattern:

```cas
cf(sqrt(7), 12)
cf(e, 15)
```

$\pi$ shows no pattern at all:

```cas
cf(pi, 8)
```

Cutting the expansion gives the **convergents**, the best rational approximations. Folding from the end evaluates a truncated continued fraction:

```cas
conv(a) = fold((acc, t) -> t + 1/acc, rest(reverse(a)), last(a))
map(n -> conv(cf(pi, n)), range(5))
```

$\frac{22}{7}$ is Archimedes' value. The large term 292 that follows $\frac{355}{113}$ explains why that fraction, found by Zu Chongzhi in the fifth century, is so good: correct to 7 digits.

```cas
N([22/7 - pi, 355/113 - pi])
```

## The logistic map

A population of size $x \in [0, 1]$ grows at rate $r$ but is limited by the resources it consumes:
$$x_{n+1} = r\,x_n(1 - x_n).$$
For $r = 2.8$, it settles on the fixed point $1 - \frac1r$:

```cas
logistic(r) = t -> r t (1 - t)
listplot(nestlist(logistic(2.8), 0.2, 40))
```

For $r = 3.2$, the fixed point has become repelling ($|g'| = |2 - r| > 1$), and the population alternates between two values, a cycle of period 2:

```cas
listplot(nestlist(logistic(3.2), 0.2, 40))
```

For $r = 3.5$ the period doubles again, to 4:

```cas
last(nestlist(logistic(3.5), 0.2, 1000))
nestlist(logistic(3.5), last(nestlist(logistic(3.5), 0.2, 1000)), 4)
```

For $r = 3.9$ there is no pattern: the map is **chaotic**.

```cas
listplot(nestlist(logistic(3.9), 0.2, 100))
```

### The bifurcation diagram

For each $r$, iterate long enough to forget the start, then plot the values the orbit keeps visiting. `fold(join, …)` puts the points of all the orbits in one list. The period doubles at $r_1 = 3$, $r_2 = 1 + \sqrt6 \approx 3.449$, $r_3 \approx 3.544$, …, faster and faster, until chaos at $r_\infty \approx 3.5699$. Inside the chaos there are windows of order, such as the period 3 near $r = 3.83$.

```cas
orbit(r) = map(t -> [r, t], nestlist(logistic(r), nest(logistic(r), 0.5, 200), 60))
listplot(fold(join, seq(orbit(r), r, 2.8, 4, 0.01)))
```

The gaps between the doublings shrink by a factor that tends to **Feigenbaum's constant** $\delta \approx 4.669$, the same for every smooth map with one hump:

```cas
r1 = 3
r2 = 1 + sqrt(6)
r3 = 3.544090359
r4 = 3.564407266
N([(r2 - r1)/(r3 - r2), (r3 - r2)/(r4 - r3)])
```

### Sensitive dependence on initial conditions

Two starting values that differ by $10^{-10}$ follow each other for a while, then become unrelated: an error doubles about every step, so after 35 steps it has reached the size of the values. That is why weather can be forecast for days and not for months.

```cas
a = nestlist(logistic(3.9), 0.2, 60);
b = nestlist(logistic(3.9), 0.2 + 1e-10, 60);
listplot(seq(abs(a[k] - b[k]), k, 1, 61))
```

The **Lyapunov exponent** $\lambda = \lim \frac1n\sum \ln|g'(x_k)|$ measures the rate: errors grow like $e^{\lambda n}$. Positive means chaos, negative means an attracting cycle:

```cas
lyapunov(r) = total(map(t -> log(abs(r (1 - 2t))), nestlist(logistic(r), 0.3, 2000)))/2001
[lyapunov(2.8), lyapunov(3.2), lyapunov(3.5), lyapunov(3.9), lyapunov(4)]
```

For $r = 4$ the exact value is $\ln 2 \approx 0.693$: the map $4x(1 - x)$ is conjugate to the doubling map $\theta \mapsto 2\theta$ by $x = \sin^2 \pi\theta$, so it doubles errors exactly.

## The Collatz problem

Halve $n$ if it is even, otherwise take $3n + 1$. Starting from 27:

```cas
collatz(n) = if(mod(n, 2) == 0, n/2, 3n + 1)
nestlist(collatz, 27, 20)
```

To count the steps until 1, iterate on pairs $[n, 	ext{count}]$ with `while`:

```cas
steps(n) = while(s -> s[1] != 1, s -> [collatz(s[1]), s[2] + 1], [n, 0])[2]
steps(27)
```

The path from 27 climbs as high as 9232 before falling to 1:

```cas
orbit27 = nestlist(collatz, 27, steps(27));
max(orbit27)
listplot(orbit27)
```

The **Collatz conjecture** (1937) says every start reaches 1. It has been checked beyond $2^{68}$ but never proved. The number of steps varies wildly with $n$:

```cas
listplot(seq(steps(n), n, 1, 1000))
```

A heuristic says why it should be true: an odd step multiplies by about 3, and the even steps that follow divide by 2 twice on average, so in the long run each odd step shrinks $n$ by a factor of about $\frac34$.
