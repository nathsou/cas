# Probability and Monte Carlo

Probabilities can be computed exactly, with fractions, or estimated by simulation, with `random` and `randint`. This notebook does both and compares them. The random numbers change each time the notebook runs; `seed(n)` would make them reproducible.

## Two dice

The 36 outcomes of two dice are equally likely. The distribution of their sum, exactly:

```cas
outcomes = flatten(map(a -> map(b -> a + b, range(6)), range(6)));
exact = map(s -> length(select(t -> t == s, outcomes))/36, range(2, 12))
```

And by simulation, with 6000 throws:

```cas
throws = map(total, randint(1, 6, [6000, 2]));
freq = map(s -> length(select(t -> t == s, throws))/6000, range(2, 12));
N(freq)
listplot(transpose([range(2, 12), freq]))
```

The expected value of the sum is $\sum_s s\,P(s) = 7$:

```cas
total(map(k -> (k + 1) exact[k], range(11)))
N(total(throws)/6000)
```

## The birthday problem

In a group of $n$ people, the probability that two share a birthday is
$$1 - \frac{365}{365}\cdot\frac{364}{365}\cdots\frac{365 - n + 1}{365}.$$

```cas
birthday(n) = 1 - product((365 - k)/365, k, 0, n - 1)
N(map(birthday, [10, 20, 23, 30, 50]))
```

It exceeds one half from only 23 people:

```cas
first(select(n -> birthday(n) > 1/2, range(60)))
listplot(N(map(birthday, range(80))))
```

A simulation: draw 23 birthdays, sort them, and look for two equal neighbours.

```cas
shared(xs) = length(select(k -> xs[k] == xs[k + 1], range(length(xs) - 1))) > 0
hits = select(t -> shared(sort(randint(1, 365, 23))), range(2000));
N(length(hits)/2000)
```

## The Monty Hall problem

A car is behind one of three doors. You pick a door; the host, who knows where the car is, opens another door with a goat behind it, and offers to let you switch. Should you? Switching wins exactly when your first pick was wrong, which happens with probability $\frac23$:

```cas
switching(t) = if(randint(1, 3) == randint(1, 3), 0, 1)
N(total(map(switching, range(3000)))/3000)
```

## The binomial distribution

The number of heads in $n$ fair coin tosses is $k$ with probability $\binom{n}{k}/2^n$:

```cas
coins(n) = map(k -> binomial(n, k)/2^n, range(0, n))
coins(10)
```

Mean and variance, exactly: $\frac n2$ and $\frac n4$.

```cas
pmf = coins(10);
mean = total(map(k -> k pmf[k + 1], range(0, 10)))
total(map(k -> (k - mean)^2 pmf[k + 1], range(0, 10)))
```

## The law of large numbers

The proportion of heads in $n$ tosses tends to $\frac12$, with fluctuations of order $\frac{1}{\sqrt n}$:

```cas
tosses = randint(0, 1, 5000);
running = map(k -> k[1]/k[2], transpose([rest(foldlist((a, b) -> a + b, tosses, 0)), range(5000)]));
N(last(running))
listplot(N(running))
```

## Random walks

Each step goes up or down by 1 with equal probability. After $n$ steps the walk is typically at distance $\sqrt n$ from the start, but it wanders far and comes back:

```cas
walk = foldlist((s, d) -> s + 2d - 1, randint(0, 1, 4000), 0);
listplot(walk)
[min(walk), max(walk), last(walk)]
```

The mean square distance after $n$ steps is exactly $n$. Over 500 walks of 100 steps:

```cas
ends = map(t -> total(2 randint(0, 1, 100) - 1), range(500));
N(total(map(x -> x^2, ends))/500)
```

## The central limit theorem

The sum of many independent random numbers is approximately normal, whatever their distribution. The sum of 12 uniform numbers on $[0, 1)$, minus 6, has mean 0 and variance 1, and its histogram follows the bell curve $\frac{1}{\sqrt{2\pi}}e^{-x^2/2}$:

```cas
samples = map(t -> total(random(0, 1, 12)) - 6, range(5000));
bins = seq(b, b, -4, 3.75, 0.25);
density = map(b -> [b + 0.125, length(select(v -> v >= b and v < b + 0.25, samples))/(5000 * 0.25)], bins);
listplot(density)
plot(exp(-x^2/2)/sqrt(2pi), x, -4, 4)
```

The mean and the variance of the samples:

```cas
m = total(samples)/5000
total(map(v -> (v - m)^2, samples))/5000
```
