# Statistics

Data is a list of values. The descriptive statistics are **exact** for exact data: the mean of `[1, 2, 3, 4]` is $5/2$, and the standard deviation of integers is a radical. Floats give floats. Symbolic data gives formulas.

Distributions are written as expressions such as `normal(0, 1)` or `poisson(3)`. `pdf`, `cdf`, `mean`, `variance`, `stdev` and `quantile` apply to them, and `random(d, n)` draws from them.

```
> data = [2, 4, 4, 4, 5, 5, 7, 9];
> [mean(data), median(data), mode(data)]
[5, 9/2, [4]]
> stdev(data)
4*sqrt(14)/7
> cdf(normal(0, 1), 1.96)
0.975002104851779
```

## mean

`mean(xs)` gives the arithmetic mean $\bar x = \frac1n \sum x_i$ of the values *xs*.

`mean(d)` gives the mean of the distribution *d*.

### Details
- Exact values give an exact mean; the values may be symbolic.
- `average` is an alias.

### Examples
#### Basic examples
```
> mean([1, 2, 3, 4])
5/2
> mean([1.5, 2.5, 4.0])
2.66666666666667
```
#### Scope
Symbolic values:
```
> mean([a, b, c])
a/3 + b/3 + c/3
```
Distributions:
```
> mean(exponential(3))
1/3
> mean(binomial_distribution(10, p))
10*p
```
#### Applications
The mean of many draws approaches the mean of the distribution:
```
> seed(1)
> N(mean(random(poisson(4), 10^4)))
3.9777
```
#### Properties and relations
The mean minimizes the sum of squared deviations:
```
> xs = [1, 2, 6];
> solve(diff(total(map(x -> (x - c)^2, xs)), c) = 0, c)
[3]
> mean(xs)
3
```

### See also
median, geometric_mean, harmonic_mean, variance, total

## median

`median(xs)` gives the middle value of *xs* in sorted order, or the mean of the two middle values when there is an even number of them.

### Details
- The values must be real numbers; exact values such as $\pi$ or $\sqrt 2$ are compared by value and returned exactly.
- `median(xs)` is `quantile(xs, 1/2)`.

### Examples
#### Basic examples
```
> median([3, 1, 4, 1, 5])
3
> median([3, 1, 4, 1])
2
```
#### Scope
```
> median([pi, 3, sqrt(10)])
pi
```
#### Applications
The median is robust: one outlier hardly moves it, while it moves the mean a lot:
```
> xs = [10, 11, 12, 13, 1000];
> [median(xs), mean(xs)]
[12, 1046/5]
```

### See also
mean, quantile, quartiles, sort

## mode

`mode(xs)` gives the list of the values that occur most often in *xs*.

### Details
- Several values may tie; they are listed in order of first appearance.
- Values are compared as expressions: `1` and `1.0` are different.
- `commonest` is an alias.

### Examples
#### Basic examples
```
> mode([1, 2, 2, 3, 3])
[2, 3]
> mode([a, b, a])
[a]
```
#### Applications
The most common digits of $2^{1000}$, and the count of each digit:
```
> mode(digits(2^1000))
[7, 5, 4]
> tally(digits(2^1000))
[[1, 34], [0, 28], [7, 35], [5, 35], [8, 30], [6, 34], [2, 23], [3, 25], [9, 23], [4, 35]]
```

### See also
tally, median, mean

## variance

`variance(xs)` gives the sample variance $s^2 = \frac1{n-1}\sum (x_i - \bar x)^2$ of the values *xs*.

`variance(d)` gives the variance of the distribution *d*.

### Details
- The denominator is $n - 1$ (Bessel's correction), which makes $s^2$ an unbiased estimate of the variance of the population the data is drawn from. For the variance with denominator $n$, multiply by $(n-1)/n$.
- At least two values are needed.
- `var` is an alias.

### Examples
#### Basic examples
```
> variance([1, 2, 3, 4])
5/3
> variance([a, b])
a^2/2 - a*b + b^2/2
```
#### Scope
Distributions:
```
> variance(uniform(a, b))
(b - a)^2/12
> variance(poisson(l))
l
```
#### Properties and relations
The population variance:
```
> xs = [2, 4, 4, 4, 5, 5, 7, 9];
> n = length(xs);
> variance(xs) (n - 1)/n
4
> mean(map(x -> x^2, xs)) - mean(xs)^2
4
```

### See also
stdev, covariance, mean

## stdev

`stdev(xs)` gives the sample standard deviation $s = \sqrt{s^2}$ of the values *xs*.

`stdev(d)` gives the standard deviation of the distribution *d*.

### Details
- It is the square root of `variance`, with denominator $n - 1$.
- `std` and `standard_deviation` are aliases.

### Examples
#### Basic examples
```
> stdev([2, 4, 4, 4, 5, 5, 7, 9])
4*sqrt(14)/7
> N(stdev([2, 4, 4, 4, 5, 5, 7, 9]))
2.13808993529939
```
#### Scope
```
> stdev(normal(m, s))
s
> stdev(exponential(l))
1/l
```
#### Applications
The standard error of the mean of $n$ draws is $\sigma/\sqrt n$:
```
> seed(2)
> means = seq(mean(random(0, 1, 100)), k, 1, 200);
> [stdev(means), N(stdev(uniform(0, 1))/10)]
[0.0268437218817059, 0.0288675134594813]
```

### See also
variance, standardize, mean

## quantile

`quantile(xs, q)` gives the *q*-quantile of the values *xs*: the value below which a fraction *q* of them lies.

`quantile(d, q)` gives the *q*-quantile of the distribution *d*: the value *x* with `cdf(d, x)` $= q$.

### Details
- For data, the values are sorted and the quantile is interpolated linearly between them: at position $h = (n - 1)\,q$, counting from 0, it is $x_{\lfloor h \rfloor} + (h - \lfloor h \rfloor)(x_{\lfloor h \rfloor + 1} - x_{\lfloor h \rfloor})$. This is the usual definition of spreadsheets, R (type 7) and NumPy.
- An exact *q* gives an exact result for exact data. A list of probabilities gives a list of quantiles.
- For a discrete distribution, the quantile is the smallest *k* with $P(X \le k) \ge q$. For the normal distribution, it is computed numerically.

### Examples
#### Basic examples
```
> quantile([1, 2, 3, 4, 5], 1/4)
2
> quantile(range(10), [0.1, 0.9])
[1.9, 9.1]
```
#### Scope
Distributions:
```
> quantile(normal(0, 1), 0.975)
1.95996398454005
> quantile(exponential(2), 1/2)
log(2)/2
> quantile(poisson(4), 0.5)
4
```
#### Applications
A 95% interval for a normal variable with mean 100 and standard deviation 15:
```
> quantile(normal(100, 15), [0.025, 0.975])
[70.6005402318992, 129.399459768101]
```
#### Properties and relations
`quantile` inverts `cdf`:
```
> cdf(normal(0, 1), quantile(normal(0, 1), 0.8))
0.8
```

### See also
median, quartiles, cdf

## quartiles

`quartiles(xs)` gives the quantiles $1/4$, $1/2$ and $3/4$ of the values *xs*.

### Examples
#### Basic examples
```
> quartiles(range(10))
[13/4, 11/2, 31/4]
```
#### Applications
The interquartile range, a robust measure of spread:
```
> q = quartiles([1, 3, 3, 4, 5, 6, 6, 7, 8, 100]);
> q[3] - q[1]
7/2
```

### See also
quantile, median

## covariance

`covariance(xs, ys)` gives the sample covariance $\frac1{n-1}\sum (x_i - \bar x)(y_i - \bar y)$ of two lists of the same length.

### Details
- `covariance(xs, xs)` is `variance(xs)`.
- `cov` is an alias.

### Examples
#### Basic examples
```
> covariance([1, 2, 3], [2, 4, 7])
5/2
```
#### Properties and relations
```
> xs = [1, 5, 2, 8];
> [covariance(xs, xs), variance(xs)]
[10, 10]
```

### See also
correlation, variance

## correlation

`correlation(xs, ys)` gives Pearson's correlation coefficient $r = \frac{\operatorname{cov}(x, y)}{s_x s_y}$ of two lists.

### Details
- $-1 \le r \le 1$, with $\pm 1$ exactly when the points lie on a line.
- Exact data gives an exact coefficient, often a radical.
- `corr` is an alias.

### Examples
#### Basic examples
```
> correlation([1, 2, 3, 4], [1, 3, 2, 4])
4/5
> correlation([1, 2, 3], [6, 4, 2])
-1
```
#### Scope
```
> correlation([1, 2, 3], [1, 4, 9])
4*sqrt(3)/7
```
#### Applications
The square of $r$ is the fraction of the variance that the best line explains:
```
> xs = [1, 2, 3, 4, 5];
> ys = [2, 4, 5, 4, 5];
> correlation(xs, ys)^2
3/5
> line = fit(transpose([xs, ys]), 1, x);
> 1 - total(map(p -> (p[2] - subs(line, x, p[1]))^2, transpose([xs, ys])))/((length(ys) - 1) variance(ys))
3/5
```

### See also
covariance, fit

## geometric_mean

`geometric_mean(xs)` gives $\sqrt[n]{x_1 x_2 \cdots x_n}$.

### Details
- The values should be positive.

### Examples
#### Basic examples
```
> geometric_mean([1, 2, 4])
2
> geometric_mean([2, 3])
sqrt(6)
```
#### Applications
The average growth factor of an investment that gains 50% and then loses 50%:
```
> geometric_mean([3/2, 1/2])
sqrt(3)/2
```
#### Properties and relations
The harmonic, geometric and arithmetic means, in increasing order:
```
> xs = [1, 2, 4, 8];
> N([harmonic_mean(xs), geometric_mean(xs), mean(xs)])
[2.13333333333333, 2.82842712474619, 3.75]
```

### See also
mean, harmonic_mean

## harmonic_mean

`harmonic_mean(xs)` gives $n / \sum 1/x_i$.

### Examples
#### Basic examples
```
> harmonic_mean([1, 2, 4])
12/7
```
#### Applications
The average speed over two equal distances, at 30 and 60 km/h:
```
> harmonic_mean([30, 60])
40
```

### See also
mean, geometric_mean

## standardize

`standardize(xs)` gives the z-scores $(x_i - \bar x)/s$ of the values *xs*.

### Details
- The result has mean 0 and standard deviation 1.
- `zscore` is an alias.

### Examples
#### Basic examples
```
> standardize([1, 2, 3])
[-1, 0, 1]
> standardize([2, 4, 4, 4, 5, 5, 7, 9])
[-3*sqrt(14)/8, -sqrt(14)/8, -sqrt(14)/8, -sqrt(14)/8, 0, 0, sqrt(14)/4, sqrt(14)/2]
```
#### Properties and relations
```
> z = standardize([3, 1, 4, 1, 5, 9]);
> [mean(z), stdev(z)]
[0, 1]
```

### See also
mean, stdev

## fit

`fit(data, [f1, f2, …], x)` gives the combination $c_1 f_1 + c_2 f_2 + \cdots$ of the functions $f_i$ of *x* that fits the data best in the least-squares sense.

`fit(data, d, x)` fits a polynomial of degree *d*.

### Details
- The data is a list of points `[x, y]`, or of values $y_1, y_2, \ldots$ taken at $x = 1, 2, \ldots$
- The coefficients minimize $\sum_i (y_i - \sum_j c_j f_j(x_i))^2$. They are found from the normal equations, exactly for exact data.
- There must be at least as many points as functions, and the functions must be independent on the points.

### Examples
#### Basic examples
```
> fit([[0, 1], [1, 3], [2, 5]], [1, x], x)
2*x + 1
> fit([1, 4, 9, 16], 2, x)
x^2
```
#### Scope
A line through points that are not on a line:
```
> fit([[1, 2], [2, 4], [3, 5], [4, 4], [5, 5]], 1, x)
3*x/5 + 11/5
```
Other functions:
```
> fit([[0, 0], [pi/2, 1], [pi, 0], [3 pi/2, -1]], [sin(x), cos(x)], x)
sin(x)
```
Floats:
```
> fit([[0, 1.0], [1, 2.7], [2, 7.4], [3, 20.1]], [1, x, x^2], x)
2.75*x^2 - 2.05*x + 1.25
```
#### Applications
An exponential fit $y = a\,b^x$, by fitting a line to the logarithms:
```
> data = [[0, 2.0], [1, 5.4], [2, 14.8], [3, 40.2]];
> line = fit(map(p -> [p[1], log(p[2])], data), 1, x)
line = 1.00103876723949*x + 0.690451926772065
> [exp(subs(line, x, 0)), exp(diff(line, x))]
[1.99461675029515, 2.72110695764195]
```

### See also
lstsq, correlation, listplot

## bin_counts

`bin_counts(xs)` gives the number of values of *xs* in each of a set of bins chosen automatically.

`bin_counts(xs, k)` uses *k* bins of equal width from the smallest value to the largest.

`bin_counts(xs, [a, b, w])` uses the bins $[a, a + w), [a + w, a + 2w), \ldots$ up to *b*.

### Details
- Automatically, integer data spanning at most 60 has one bin per integer; other data has about $1 + \log_2 n$ bins (Sturges' rule) with a round width.
- With `[a, b, w]`, values outside $[a, b)$ are not counted.
- These are the counts that `histogram` draws.

### Examples
#### Basic examples
```
> bin_counts([1, 2, 2, 3, 3, 3])
[1, 2, 3]
> bin_counts([0.1, 0.5, 0.9, 1.2], [0, 2, 0.5])
[1, 2, 1, 0]
```
#### Applications
The distribution of the sum of two dice, over all 36 outcomes:
```
> bin_counts(flatten(seq(seq(i + j, j, 1, 6), i, 1, 6)))
[1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1]
```

### See also
histogram, tally

## histogram

`histogram(xs)` plots the number of values of *xs* in each of a set of bins chosen automatically.

`histogram(xs, k)` uses *k* bins of equal width, and `histogram(xs, [a, b, w])` the bins of width *w* from *a* to *b*.

### Details
- The bins are those of `bin_counts`. Hover over a bar to see its bin and count.

### Examples
#### Basic examples
```
> histogram([1, 2, 2, 3, 3, 3])
(plot of histogram)
```
#### Applications
Draws from a normal distribution:
```
> seed(1)
> histogram(random(normal(0, 1), 2000))
(plot of histogram)
```
The sum of 12 uniform numbers is close to normal:
```
> seed(1)
> histogram(seq(total(random(0, 1, 12)), k, 1, 2000), [2, 10, 0.25])
(plot of histogram)
```

### See also
bin_counts, listplot, tally

## normal

`normal(mu, sigma)` represents the normal distribution with mean *mu* and standard deviation *sigma*.

`normal()` is the standard normal distribution, with mean 0 and standard deviation 1.

### Details
- The density is $\frac{1}{\sigma\sqrt{2\pi}}\, e^{-(x - \mu)^2/(2\sigma^2)}$ and the distribution function $\frac12\left(1 + \operatorname{erf}\frac{x - \mu}{\sigma\sqrt 2}\right)$.
- *sigma* must be positive. The parameters may be symbolic.
- Draws with `random(normal(mu, sigma), n)` use the Box–Muller transform.

### Examples
#### Basic examples
```
> pdf(normal(0, 1), x)
sqrt(2)/(2*sqrt(pi)*exp(x^2/2))
> cdf(normal(0, 1), 1)
erf(sqrt(2)/2)/2 + 1/2
```
#### Scope
```
> pdf(normal(m, s), x)
sqrt(2)/(2*sqrt(pi)*s*exp((x - m)^2/(2*s^2)))
> [mean(normal(m, s)), variance(normal(m, s))]
[m, s^2]
```
#### Applications
The probability of a value within one, two and three standard deviations of the mean:
```
> N(map(k -> cdf(normal(0, 1), k) - cdf(normal(0, 1), -k), [1, 2, 3]))
[0.682689492137086, 0.954499736103641, 0.99730020393674]
```
#### Properties and relations
The density integrates to 1:
```
> integrate(pdf(normal(0, 1), x), x, -oo, oo)
1
```

### See also
uniform, exponential, pdf, cdf, erf

## uniform

`uniform(a, b)` represents the continuous uniform distribution on $[a, b]$.

`uniform()` is the uniform distribution on $[0, 1]$.

### Details
- The density is $1/(b - a)$ on $[a, b]$ and 0 elsewhere. `pdf` and `cdf` evaluate at numbers; at a symbol they stay unevaluated.
- `random(uniform(a, b))` is the same as `random(a, b)`.

### Examples
#### Basic examples
```
> cdf(uniform(0, 4), 1)
1/4
> [mean(uniform(a, b)), variance(uniform(a, b))]
[a/2 + b/2, (b - a)^2/12]
```
#### Scope
```
> pdf(uniform(0, 2), [-1, 1, 3])
[0, 1/2, 0]
```

### See also
normal, random

## exponential

`exponential(lambda)` represents the exponential distribution with rate *lambda*: the waiting time between events that occur at random, *lambda* times per unit of time on average.

### Details
- The density is $\lambda e^{-\lambda x}$ for $x \ge 0$ and 0 for $x < 0$. `pdf` and `cdf` evaluate at numbers; at a symbol they stay unevaluated.
- The mean is $1/\lambda$.

### Examples
#### Basic examples
```
> pdf(exponential(2), 1)
2/exp(2)
> cdf(exponential(2), 1)
1 - exp(-2)
```
#### Scope
```
> [mean(exponential(l)), variance(exponential(l))]
[1/l, 1/l^2]
> quantile(exponential(l), 1/2)
log(2)/l
```
#### Applications
The exponential distribution has no memory: $P(X > s + t \mid X > s) = P(X > t)$:
```
> d = exponential(3);
> (1 - cdf(d, 5))/(1 - cdf(d, 2)) - (1 - cdf(d, 3))
0
```

### See also
poisson, normal

## poisson

`poisson(lambda)` represents the Poisson distribution with mean *lambda*: the number of events in a unit of time, when they occur at random *lambda* times per unit on average.

### Details
- $P(X = k) = \lambda^k e^{-\lambda}/k!$ for integers $k \ge 0$.
- `cdf` sums the probabilities, exactly. `random` uses inversion, and the normal approximation for $\lambda > 500$.

### Examples
#### Basic examples
```
> pdf(poisson(2), 3)
4/(3*exp(2))
> cdf(poisson(2), 3)
19/(3*exp(2))
```
#### Scope
```
> pdf(poisson(l), 2)
l^2/(2*exp(l))
> [mean(poisson(l)), variance(poisson(l))]
[l, l]
```
#### Applications
The Poisson distribution approximates the binomial distribution with many trials and a small probability:
```
> N([pdf(binomial_distribution(1000, 1/500), 3), pdf(poisson(2), 3)])
[0.180627732317323, 0.180447044315484]
```

### See also
binomial_distribution, exponential

## binomial_distribution

`binomial_distribution(n, p)` represents the number of successes in *n* independent trials that each succeed with probability *p*.

### Details
- $P(X = k) = \binom nk p^k (1 - p)^{n - k}$ for $0 \le k \le n$.
- *n* must be a non-negative integer and *p* between 0 and 1.

### Examples
#### Basic examples
```
> pdf(binomial_distribution(10, 1/2), 5)
63/256
> cdf(binomial_distribution(4, 1/2), 2)
11/16
```
#### Scope
```
> pdf(binomial_distribution(3, p), 2)
-3*p^3 + 3*p^2
> [mean(binomial_distribution(n, p)), variance(binomial_distribution(n, p))]
[n*p, -n*p^2 + n*p]
```
#### Applications
The probability of at least 60 heads in 100 tosses of a fair coin:
```
> N(1 - cdf(binomial_distribution(100, 1/2), 59))
0.0284439668204904
```

### See also
binomial, poisson, normal

## pdf

`pdf(d, x)` gives the probability density of the distribution *d* at *x*; for a discrete distribution, the probability $P(X = x)$.

### Details
- For the normal distribution, *x* may be symbolic. For the others, `pdf` evaluates at numbers and stays unevaluated at a symbol, since the formula depends on where *x* is.
- A list of points gives a list of values. `pmf` is an alias.

### Examples
#### Basic examples
```
> pdf(normal(0, 1), 0)
sqrt(2)/(2*sqrt(pi))
> pdf(poisson(3), [0, 1, 2])
[exp(-3), 3/exp(3), 9/(2*exp(3))]
```
#### Applications
A plot of the density:
```
> plot(pdf(normal(0, 1), x), x, -4, 4)
(plot of sqrt(2)/(2*sqrt(pi)*exp(x^2/2)))
```
#### Properties and relations
The probabilities of a discrete distribution add up to 1:
```
> total(pdf(binomial_distribution(6, 1/3), range(0, 6)))
1
```

### See also
cdf, quantile, mean

## cdf

`cdf(d, x)` gives the probability $P(X \le x)$ for the distribution *d*.

### Details
- For the normal distribution it is expressed with `erf`, and *x* may be symbolic. For discrete distributions it sums the probabilities, exactly.
- A list of points gives a list of values.

### Examples
#### Basic examples
```
> cdf(normal(0, 1), 1.96)
0.975002104851779
> cdf(poisson(2), 3)
19/(3*exp(2))
```
#### Scope
```
> cdf(normal(m, s), x)
erf(sqrt(2)*(x - m)/(2*s))/2 + 1/2
```
#### Properties and relations
The derivative of the distribution function is the density:
```
> simplify(diff(cdf(normal(0, 1), x), x) - pdf(normal(0, 1), x))
0
```

### See also
pdf, quantile
