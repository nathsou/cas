# Polynomials

Polynomials are ordinary expressions: there is no separate polynomial type. The functions of this section read an expression as a polynomial in a variable, with coefficients that may contain other symbols, compute with it, and give back an expression.

Internally, a polynomial uses a *recursive dense* representation, like Maxima's CRE form: a polynomial in $x$ whose coefficients are polynomials in the remaining variables, with integer coefficients at the bottom. Greatest common divisors use primitive polynomial remainder sequences, factoring uses the algorithms described under `factor`, and modular arithmetic uses primes below $2^{26}$ so that products stay exact in JavaScript doubles.

When a function takes an optional variable and you leave it out, the only symbol of the polynomial is used; with several symbols, you must say which one.

```
> p = x^3 - 6x^2 + 11x - 6
p = x^3 - 6*x^2 + 11*x - 6
> factor(p)
(x - 3)*(x - 2)*(x - 1)
> coeffs(p, x)
[-6, 11, -6, 1]
> roots(p)
[1.0, 2.0, 3.0]
```

## gcd

`gcd(a, b, …)` gives the greatest common divisor of integers or polynomials.

`gcd(list)` gives the gcd of the elements of a list.

### Details
- For integers, the result is non-negative; `gcd(0, 0)` is `0`. Integers use Euclid's algorithm, on machine integers when they fit.
- For polynomials, the gcd is computed over $\mathbb{Z}$ with primitive polynomial remainder sequences, recursively in each variable, and made primitive with a positive leading coefficient. As polynomials over $\mathbb{Q}$, `gcd(2x, 4x)` is `x`.
- Several variables are allowed; symbols in the arguments are all treated as polynomial variables.

### Examples
#### Basic examples
```
> gcd(12, 18)
6
> gcd(x^2 - 1, x^2 + 2x + 1)
x + 1
```
#### Scope
Several arguments, or a list:
```
> gcd(12, 18, 27)
3
> gcd([x^3 - x, x^2 - x, x^4 - 1])
x - 1
```
Several variables:
```
> gcd(x^2 - y^2, x^2 + 2x y + y^2)
x + y
```
#### Properties and relations
The product of the gcd and the lcm is the product of the arguments, up to a constant:
```
> expand(gcd(x^2 - 1, x^2 - 2x + 1) lcm(x^2 - 1, x^2 - 2x + 1))
x^4 - 2*x^3 + 2*x - 1
> expand((x^2 - 1)(x^2 - 2x + 1))
x^4 - 2*x^3 + 2*x - 1
```
A repeated root of $p$ is a root of $\gcd(p, p')$:
```
> gcd(x^3 - 3x + 2, diff(x^3 - 3x + 2, x))
x - 1
```

### See also
lcm, gcdex, cancel, factor

## lcm

`lcm(a, b, …)` gives the least common multiple of integers or polynomials.

### Details
- Computed as $ab/\gcd(a, b)$, pairwise from the left.
- For polynomials the result is expanded.

### Examples
#### Basic examples
```
> lcm(4, 6, 10)
60
> lcm(x^2 - 1, x^2 - 2x + 1)
x^3 - x^2 - x + 1
```
#### Applications
The least common multiple of $1, \dots, n$:
```
> lcm(range(20))
232792560
```

### See also
gcd, together

## degree

`degree(p, x)` gives the degree of the polynomial *p* in *x*.

`degree(p)` uses the only variable of *p*.

### Details
- *p* is expanded first, so `degree((x + 1)^3 - x^3, x)` is 2.
- The degree of a nonzero constant is 0, and that of the zero polynomial is $-1$.
- Other symbols are treated as constants.

### Examples
#### Basic examples
```
> degree(x^3 + x, x)
3
```
#### Scope
Several variables:
```
> degree(x^2 y^3 + x y, y)
3
```
Cancellation after expansion:
```
> degree((x + 1)^3 - x^3, x)
2
```
#### Possible issues
Not a polynomial:
```
> degree(1/x + x, x)
Error: degree: not a polynomial in x
```

### See also
coeffs, coeff

## coeffs

`coeffs(p, x)` gives the list of coefficients of the polynomial *p* in *x*, lowest degree first.

### Details
- The $k$-th element (from 1) is the coefficient of $x^{k-1}$, so the list has `degree(p, x) + 1` elements.
- *p* is expanded first; coefficients may contain other symbols.

### Examples
#### Basic examples
```
> coeffs(3x^2 + 2x + 1, x)
[1, 2, 3]
```
#### Scope
Symbolic coefficients:
```
> coeffs(a x^2 + b x + c, x)
[c, b, a]
> coeffs((x + y)^3, x)
[y^3, 3*y^2, 3*y, 1]
```
#### Applications
Rebuild the polynomial:
```
> cs = coeffs(2x^3 - x + 5, x)
cs = [5, -1, 0, 2]
> total(map(k -> cs[k] x^(k - 1), range(length(cs))))
2*x^3 - x + 5
```

### See also
coeff, degree, roots

## coeff

`coeff(p, x, n)` gives the coefficient of $x^n$ in the polynomial *p*.

### Details
- *p* is expanded first. A power above the degree, or a negative one, gives 0.

### Examples
#### Basic examples
```
> coeff((x + 1)^4, x, 2)
6
```
#### Scope
Symbolic coefficients:
```
> coeff((x + y)^5, x, 3)
10*y^2
```
Powers beyond the degree:
```
> coeff(x^2 + 1, x, 7)
0
```
#### Applications
Binomial coefficients from a power:
```
> coeff((1 + x)^10, x, 4)
210
> binomial(10, 4)
210
```

### See also
coeffs, degree, series

## divide

`divide(p, q, x)` gives `[quotient, remainder]` of the polynomial division of *p* by *q* in *x*.

`divide(a, b)` with integers gives the integer quotient and remainder.

### Details
- The quotient $s$ and remainder $r$ satisfy $p = s q + r$ with $\deg r < \deg q$.
- Division is over the rational functions of the other symbols, so coefficients may become fractions.
- For integers, the quotient is rounded towards $-\infty$ and the remainder has the sign of the divisor, like `mod`.

### Examples
#### Basic examples
```
> divide(x^3 + 1, x + 1, x)
[x^2 - x + 1, 0]
> divide(x^3 + 2x + 1, x^2 + 1, x)
[x, x + 1]
```
#### Scope
Integers:
```
> divide(17, 5)
[3, 2]
> divide(-17, 5)
[-4, 3]
```
Fractional coefficients:
```
> divide(x^2, 2x + 1, x)
[x/2 - 1/4, 1/4]
```
#### Properties and relations
Check $p = s q + r$:
```
> d = divide(x^4 + 3x + 1, x^2 + x, x)
d = [x^2 - x + 1, 2*x + 1]
> expand(d[1] (x^2 + x) + d[2])
x^4 + 3*x + 1
```

### See also
quo, rem, mod, gcd

## quo

`quo(p, q, x)` gives the quotient of the polynomial division of *p* by *q*.

### Details
- The first element of `divide(p, q, x)`; see there.

### Examples
#### Basic examples
```
> quo(x^3 + 1, x - 1, x)
x^2 + x + 1
> quo(17, 5)
3
```

### See also
divide, rem

## rem

`rem(p, q, x)` gives the remainder of the polynomial division of *p* by *q*.

### Details
- The second element of `divide(p, q, x)`; see there.
- The remainder of the division by $x - a$ is $p(a)$ (the remainder theorem).

### Examples
#### Basic examples
```
> rem(x^3 + 1, x - 1, x)
2
> rem(17, 5)
2
```
#### Properties and relations
The remainder theorem:
```
> rem(x^5 - 3x + 7, x - 2, x)
33
> subs(x^5 - 3x + 7, x = 2)
33
```

### See also
divide, quo, mod

## resultant

`resultant(p, q, x)` gives the resultant of the polynomials *p* and *q* with respect to *x*.

### Details
- The resultant is the determinant of the Sylvester matrix of *p* and *q*, computed by fraction-free elimination. It is zero exactly when *p* and *q* have a common root (or both leading coefficients vanish).
- With $p = a \prod (x - \alpha_i)$ and $q = b \prod (x - \beta_j)$ of degrees $m$ and $n$: $\operatorname{res}(p, q) = a^n b^m \prod_{i,j} (\alpha_i - \beta_j)$.
- Other symbols are kept: the resultant *eliminates* $x$, leaving a polynomial in the others.

### Examples
#### Basic examples
```
> resultant(x^2 - 2, x - y, x)
y^2 - 2
```
#### Scope
A common root makes the resultant vanish:
```
> resultant(x^2 - 1, x^2 + x - 2, x)
0
```
#### Applications
Eliminate a variable from a system: the points on both curves have their $x$ among the roots of
```
> factor(resultant(x^2 + y^2 - 5, x y - 2, y))
(x - 2)*(x - 1)*(x + 1)*(x + 2)
```
Find the minimal polynomial of $\sqrt{2} + \sqrt{3}$:
```
> resultant(x^2 - 2, (y - x)^2 - 3, x)
y^4 - 10*y^2 + 1
```

### See also
discriminant, solve, gcd

## discriminant

`discriminant(p, x)` gives the discriminant of the polynomial *p* in *x*.

### Details
- For $p = a_n x^n + \dots$ with roots $r_i$: $\operatorname{disc}(p) = a_n^{2n-2} \prod_{i<j} (r_i - r_j)^2$, computed as $(-1)^{n(n-1)/2} \operatorname{res}(p, p') / a_n$.
- It is zero exactly when *p* has a repeated root.

### Examples
#### Basic examples
```
> discriminant(a x^2 + b x + c, x)
b^2 - 4*a*c
```
#### Scope
The cubic $x^3 + p x + q$:
```
> discriminant(x^3 + p x + q, x)
-4*p^3 - 27*q^2
```
Numeric polynomials:
```
> discriminant(x^3 - 3x + 2)
0
```
#### Applications
The sign of the discriminant of a real cubic counts its real roots: positive for three, negative for one.
```
> discriminant(x^3 - x)
4
> discriminant(x^3 + x)
-4
```

### See also
resultant, sqf, roots

## roots

`roots(p)` gives all complex roots of the polynomial *p* numerically, repeated by multiplicity.

`roots(p, x)` names the variable. *p* may also be an equation.

### Details
- Coefficients must be numbers (real or complex); use `solve` for exact roots or symbolic coefficients.
- Uses the Aberth–Ehrlich method: all roots are refined simultaneously from starting points on a circle given by the Cauchy bound, with cubic convergence. Iteration stops when every correction is below $10^{-15}$ times the bound.
- A root whose imaginary part is negligible is returned as a real float. Real roots come first in increasing order, then complex ones by increasing imaginary part.
- Multiple roots converge more slowly and are less accurate: a root of multiplicity $m$ gets about $16/m$ correct digits.

### Examples
#### Basic examples
```
> roots(x^5 - x - 1)
[1.16730397826142, 0.181232444469875 - 1.08395410131771*I, -0.764884433600585 - 0.352471546031726*I, -0.764884433600585 + 0.352471546031726*I, 0.181232444469875 + 1.08395410131771*I]
```
#### Scope
Equations:
```
> roots(x^3 = 2)
[1.25992104989487, -0.629960524947437 - 1.09112363597172*I, -0.629960524947437 + 1.09112363597172*I]
```
Complex coefficients:
```
> roots(x^2 - 2I x - 2)
[-1.0 + 1.0*I, 1.0 + 1.0*I]
```
#### Applications
Keep the real roots:
```
> select(r -> im(r) == 0, roots(x^5 - x - 1))
[1.16730397826142]
```
#### Properties and relations
`solve` gives exact roots when it can:
```
> solve(x^3 - 2, x)
[2^(1/3), -2^(1/3)/2 + 2^(1/3)*sqrt(3)*I/2, -2^(1/3)/2 - 2^(1/3)*sqrt(3)*I/2]
```
#### Possible issues
Repeated roots lose accuracy:
```
> roots((x - 1)^4)
[1.00009802624428 - 0.00021963804614382*I, 0.999848607045229 - 0.0000700499228839*I, 1.00009554487793 + 0.00009344069798*I, 0.999870769369735 + 0.00012082652027085*I]
```

### See also
solve, nsolve, factor, neigenvals
