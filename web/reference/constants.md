# Constants

The mathematical constants are exact symbols: `pi` is $\pi$ itself, not an approximation. They are simplified where possible ($\sin\pi = 0$, $e^{i\pi} = -1$, $\log e = 1$) and evaluated to floats by `N`.

```
> [pi, E, I, oo]
[pi, e, I, oo]
> N([pi, E])
[3.14159265358979, 2.71828182845905]
> exp(I pi) + 1
0
```

## pi

`pi` is the constant $\pi = 3.14159\ldots$, the ratio of the circumference of a circle to its diameter.

### Details
- Exact: trigonometric functions of rational multiples of $\pi$ are simplified where exact values are known.
- `Pi` and `π` are aliases.

### Examples
#### Basic examples
```
> N(pi)
3.14159265358979
> sin(pi/6)
1/2
```
#### Scope
```
> cos(2pi/3)
-1/2
> exp(I pi/2)
I
```
#### Applications
The Basel problem:
```
> sum(1/k^2, k, 1, oo)
pi^2/6
```
The Gaussian integral:
```
> integrate(exp(-x^2), x, -oo, oo)
sqrt(pi)
```
#### Neat examples
Wallis' product $\frac{\pi}{2} = \prod_{k \ge 1}\frac{4k^2}{4k^2 - 1}$, with 1000 factors:
```
> N(2 product(4.0 k^2/(4k^2 - 1), k, 1, 1000))
3.1408077460304
```

### See also
E, N, sin

## E

`E` is Euler's number $e = 2.71828\ldots$, the base of the natural logarithm.

### Details
- `E^x` is the same as `exp(x)`, and `log(E) = 1`. It is printed `e`, and `e` in the input means the same.

### Examples
#### Basic examples
```
> N(E)
2.71828182845905
> log(E^3)
3
```
#### Scope
```
> E^(I pi)
-1
> diff(E^x, x)
exp(x)
```
#### Applications
$e$ as a limit and as a series:
```
> limit((1 + 1/n)^n, n, oo)
e
> sum(1/k!, k, 0, oo)
e
```

### See also
exp, log, pi

## euler_gamma

`euler_gamma` is Euler's constant $\gamma = 0.57721\ldots$, the limit of $1 + \frac12 + \cdots + \frac1n - \log n$.

### Details
- It is printed `euler_gamma` and shown as $\gamma$. `EulerGamma` is an alias.
- It appears in values of the digamma function, and in the expansions of the exponential, cosine and logarithmic integrals and of the Bessel functions of the second kind.
- `N(euler_gamma, d)` computes it to *d* digits by the Brent–McMillan algorithm.

### Examples
#### Basic examples
```
> N(euler_gamma)
0.577215664901533
> N(euler_gamma, 40)
0.5772156649015328606065120900824024310422
```
#### Scope
```
> digamma(1)
-euler_gamma
> polygamma(0, 4)
11/6 - euler_gamma
```
#### Applications
The harmonic numbers grow like $\log n + \gamma$:
```
> N(harmonic(1000) - log(1000))
0.577715581568208
> N(harmonic(1000) - log(1000) - euler_gamma)
0.00049991666667548
```

### See also
digamma, harmonic, Ei, E

## I

`I` is the imaginary unit $i$, with $i^2 = -1$.

### Details
- Complex numbers are written $a + bI$. `i` is an alias.
- Square roots of negative numbers give multiples of `I`.

### Examples
#### Basic examples
```
> I^2
-1
> (1 + 2I)(3 - I)
5 + 5*I
```
#### Scope
```
> sqrt(-9)
3*I
> I^I
exp(-pi/2)
> N(I^I)
0.207879576350762
```
#### Applications
Euler's identity:
```
> exp(I pi) + 1
0
```

### See also
re, im, abs, arg, expand_complex

## oo

`oo` is positive infinity, $\infty$.

### Details
- Used as a bound for limits, sums and integrals, and as a result.
- `-oo` is negative infinity. Division by zero gives `zoo`, the complex infinity (infinite modulus, unknown direction). Indeterminate forms such as $\infty - \infty$ give `nan`.
- `inf`, `infinity` and `∞` are aliases.

### Examples
#### Basic examples
```
> limit(1/x, x, oo)
0
> integrate(1/x^2, x, 1, oo)
1
```
#### Scope
Arithmetic with infinity:
```
> oo + 1
oo
> -2 oo
-oo
> 1/0
zoo
```
Indeterminate forms:
```
> oo - oo
nan
> 0 oo
nan
```
#### Applications
Infinite series:
```
> sum(1/2^k, k, 0, oo)
2
> sum(1/k, k, 1, oo)
oo
```

### See also
limit, sum, integrate

## true

`true` is the Boolean value true.

### Details
- Comparisons that can be decided give `true` or `false`; `if`, `select`, `while`, `and`, `or` and `not` use them.
- Equations written with `==` stay equations when shown, but are decided as conditions.

### Examples
#### Basic examples
```
> 3 > 2
true
> and(true, 2 > 1)
true
```
#### Scope
```
> pi > 3
true
> sqrt(2) < 3/2
true
```

### See also
false, if, and

## false

`false` is the Boolean value false.

### Details
- See `true`.

### Examples
#### Basic examples
```
> 2 > 3
false
> not(false)
true
```
#### Scope
```
> select(t -> false, [1, 2, 3])
[]
```

### See also
true, if, or
