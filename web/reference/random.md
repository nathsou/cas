# Random numbers

`random`, `randint` and `shuffle` draw **pseudo-random** numbers: a deterministic sequence that passes the usual statistical tests for randomness. The generator is xoshiro128** (Blackman and Vigna, 2018). It has a period of $2^{128} - 1$, and each float uses 53 random bits, so every double in $[0, 1)$ that is a multiple of $2^{-53}$ is equally likely.

The notebook seeds the generator once, when it starts, so each session draws different numbers. `seed(n)` restarts the sequence from a known point: the same seed gives the same numbers, which makes a computation reproducible. The examples below call `seed` first for that reason.

The generator is fast: it is built into the kernel, so `random(0, 1, 10^5)` takes a few milliseconds. It is **not** suitable for cryptography.

```
> seed(1)
> random()
0.782634883023767
> randint(1, 6, 10)
[4, 3, 1, 5, 4, 2, 5, 6, 5, 5]
> total(random(0, 1, 10^4))/10^4
0.497335410771095
```

## random

`random()` gives a pseudo-random float uniformly distributed in $[0, 1)$.

`random(a, b)` gives a float uniformly distributed in $[a, b)$.

`random(a, b, n)` gives a list of *n* such floats, and `random(a, b, [n1, n2, …])` an array of the given dimensions.

`random(d)` draws a value from the distribution *d*, such as `normal(0, 1)` or `poisson(3)`; `random(d, n)` draws *n* of them.

### Details
- The float is $a + (b - a)\,u$, where $u = k/2^{53}$ for a uniformly random integer $0 \le k < 2^{53}$.
- *a* and *b* can be exact: `random(0, pi)` is a float between 0 and $\pi$.
- A list of *n* values draws them in order, so `random(0, 1, 3)` gives the same numbers as three calls to `random()` after the same seed.
- The distributions are those of the statistics functions: `normal` (by the Box–Muller transform), `uniform`, `exponential` (by inversion), `poisson` and `binomial_distribution` (integers). Their parameters must be numbers.
- At most $10^7$ values can be drawn in one call. Long lists are shown shortened, with a note of how many entries are left out; the value itself is complete.

### Examples
#### Basic examples
```
> seed(7)
> random()
0.0294191041160879
> random(-1, 1, 4)
[-0.130262269315828, -0.398130391881541, -0.80671310473766, -0.789769916605851]
```
#### Scope
An array of dimensions $2 \times 3$:
```
> seed(7)
> random(0, 10, [2, 3])
[[0.294191041160879, 4.34868865342086, 3.00934804059229], [0.966434476311699, 1.05115041697075, 3.98869231426731]]
```
Distributions:
```
> seed(7)
> random(normal(100, 15), 3)
[96.6370025745609, 110.423671452181, 94.3103660095616]
> random(poisson(3), 10)
[3, 1, 4, 3, 0, 1, 3, 2, 2, 2]
```
Exact bounds:
```
> seed(7)
> random(0, pi)
0.0924228413662951
```
#### Applications
The mean of $n$ uniform values tends to $\frac12$, with an error of order $1/\sqrt{12n}$:
```
> seed(1)
> x = random(0, 1, 10^5);
> total(x)/length(x)
0.499676780198819
```
**Monte Carlo integration**: the mean of $f$ at uniform points of $[a, b]$, times $b - a$, estimates $\int_a^b f$. Here $\int_0^1 e^{-x^2}\,dx \approx 0.746824$:
```
> seed(1)
> u = random(0, 1, 10^4);
> total(map(t -> exp(-t^2), u))/10^4
0.748928858311625
> nintegrate(exp(-x^2), x, 0, 1)
0.746824132812427
```
**Estimating $\pi$**: a point uniform in the square $[-1, 1]^2$ lies in the unit disc with probability $\pi/4$:
```
> seed(1)
> pts = random(-1, 1, [10^4, 2]);
> N(4 length(select(p -> p[1]^2 + p[2]^2 < 1, pts))/10^4)
3.1348
```
#### Properties and relations
The values are those of a sequence: after the same seed, a list of $n$ values is the same as $n$ single draws:
```
> seed(3)
> random(0, 1, 3)
[0.74318842171264, 0.505990986068325, 0.783286488866719]
> seed(3)
> [random(), random(), random()]
[0.74318842171264, 0.505990986068325, 0.783286488866719]
```
#### Possible issues
`random(n)` is not a form of `random`: give both bounds.
```
> random(5)
Error: random expects (), (a, b) or (a, b, n)
```
Each call draws new values, so an expression that uses `random` twice uses two different numbers:
```
> seed(1)
> random() - random()
-0.0917729206695452
```

### See also
randint, seed, shuffle, nintegrate

## randint

`randint(a, b)` gives a pseudo-random integer uniformly distributed from *a* to *b*, inclusive.

`randint(a, b, n)` gives a list of *n* such integers, and `randint(a, b, [n1, n2, …])` an array of the given dimensions.

### Details
- Every integer of $a, a + 1, \ldots, b$ has probability exactly $\frac{1}{b - a + 1}$ when the range has fewer than $2^{31}$ values: draws that would bias the remainder are rejected.
- Ranges of any size are allowed, such as $[1, 10^{100}]$. For those, the integer is built from 64 more random bits than the range needs, so the bias is below $2^{-64}$.
- `random_integer` is an alias.

### Examples
#### Basic examples
Ten rolls of a die:
```
> seed(1)
> randint(1, 6, 10)
[1, 5, 4, 3, 1, 5, 4, 2, 5, 6]
```
#### Scope
Large ranges:
```
> seed(1)
> randint(1, 10^30)
525013331569066787241946513109
```
A random $0/1$ matrix:
```
> seed(1)
> randint(0, 1, [3, 3])
[[0, 0, 1], [0, 0, 0], [1, 1, 0]]
```
#### Applications
The frequency of each face of a die tends to $\frac16$:
```
> seed(1)
> rolls = randint(1, 6, 6000);
> map(k -> length(select(r -> r == k, rolls)), range(6))
[949, 1004, 1036, 998, 999, 1014]
```
**Coprime integers**: two random integers are coprime with probability $6/\pi^2 \approx 0.608$:
```
> seed(1)
> pairs = randint(1, 10^9, [10^4, 2]);
> N(length(select(p -> gcd(p[1], p[2]) == 1, pairs))/10^4)
0.6122
> N(6/pi^2)
0.607927101854027
```
A random walk of 1000 steps of $\pm 1$:
```
> seed(1)
> walk = foldlist((s, d) -> s + 2d - 1, randint(0, 1, 1000), 0);
> [min(walk), max(walk), last(walk)]
[-68, 8, -66]
```
#### Possible issues
The range must not be empty:
```
> randint(5, 1)
Error: randint: the range 5..1 is empty
```

### See also
random, shuffle, seed

## seed

`seed(n)` restarts the pseudo-random numbers from the integer seed *n*.

### Details
- After `seed(n)`, `random`, `randint` and `shuffle` give the same values every time: use it to make a computation reproducible.
- Any integer is a seed, including negative and large ones. Different seeds give unrelated sequences: the seed is mixed with MurmurHash3's finalizer before it becomes the generator's state.
- Without `seed`, the notebook and the REPL seed the generator when they start, so each session differs. Running a notebook again continues the sequence; it does not restart it.
- `seed_random` is an alias.

### Examples
#### Basic examples
```
> seed(42)
> randint(1, 100, 5)
[92, 32, 53, 30, 54]
> seed(42)
> randint(1, 100, 5)
[92, 32, 53, 30, 54]
```

### See also
random, randint, shuffle

## shuffle

`shuffle(xs)` gives the elements of the list *xs* in a uniformly random order.

### Details
- Uses the Fisher–Yates algorithm: each of the $n!$ orders is equally likely.

### Examples
#### Basic examples
```
> seed(1)
> shuffle(range(10))
[3, 7, 4, 2, 10, 1, 8, 6, 5, 9]
```
#### Applications
A random permutation has on average one fixed point; the probability that it has none (a **derangement**) tends to $1/e \approx 0.368$:
```
> seed(1)
> fixed(p) = length(select(k -> p[k] == k, range(length(p))))
fixed(p) = (defined)
> trials = seq(fixed(shuffle(range(20))), t, 1, 2000);
> N(total(trials)/2000)
1.0365
> N(length(select(f -> f == 0, trials))/2000)
0.356
```
#### Properties and relations
Shuffling keeps the elements:
```
> seed(1)
> sort(shuffle(range(10)))
[1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
```

### See also
random, randint, sort
