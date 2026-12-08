# Lists

A list is written with brackets: `[1, 2, 3]`. Lists hold any expressions, including other lists: a matrix is a list of rows. Elements are numbered from 1: `v[1]` is the first element of `v`, and `M[i, j]` the element in row *i* and column *j*.

Arithmetic works element by element: `[1, 2] + [3, 4]` is `[4, 6]`, and `2 [1, 2]` is `[2, 4]`. Most functions **thread** over lists: `sqrt([1, 4, 9])` is `[1, 2, 3]`.

Lists are built with `seq` and `range`, transformed with `map`, `select` and `fold`, and taken apart with `first`, `last`, `rest` and indexing.

```
> v = seq(k^2, k, 1, 6)
v = [1, 4, 9, 16, 25, 36]
> v[2]
4
> map(t -> t + 1, v)
[2, 5, 10, 17, 26, 37]
> select(t -> mod(t, 2) == 0, v)
[4, 16, 36]
> fold((a, b) -> a + b, v)
91
```

## seq

`seq(e, k, a, b)` gives the list of the values of *e* for $k = a, a + 1, \ldots, b$.

`seq(e, k, a, b, step)` uses the given step, which may be negative or fractional.

### Details
- *k* is a local variable: a value assigned to it outside is not used, and not changed.
- The bounds and the step may be exact or floats. With $b < a$ (and a positive step) the list is empty.
- Nested `seq` builds tables and matrices.
- `table` is an alias.

### Examples
#### Basic examples
```
> seq(k^2, k, 1, 10)
[1, 4, 9, 16, 25, 36, 49, 64, 81, 100]
```
#### Scope
Steps:
```
> seq(k, k, 0, 1, 1/4)
[0, 1/4, 1/2, 3/4, 1]
> seq(k, k, 10, 1, -3)
[10, 7, 4, 1]
> seq(k, k, 0.0, 1.0, 0.25)
[0.0, 0.25, 0.5, 0.75, 1.0]
```
Symbolic elements:
```
> seq(x^k/k!, k, 0, 4)
[1, x, x^2/2, x^3/6, x^4/24]
```
Nested lists:
```
> seq(seq(i j, j, 1, 3), i, 1, 3)
[[1, 2, 3], [2, 4, 6], [3, 6, 9]]
```
#### Applications
Partial sums of the harmonic series:
```
> seq(sum(1/j, j, 1, n), n, 1, 6)
[1, 3/2, 11/6, 25/12, 137/60, 49/20]
```
A table of values:
```
> seq([x, x^2, 2^x], x, 1, 5)
[[1, 1, 2], [2, 4, 4], [3, 9, 8], [4, 16, 16], [5, 25, 32]]
```
#### Properties and relations
`range` is `seq` without an expression:
```
> seq(k, k, 1, 5)
[1, 2, 3, 4, 5]
> range(5)
[1, 2, 3, 4, 5]
```

### See also
range, map, sum, matrix

## range

`range(n)` gives the list $[1, 2, \ldots, n]$.

`range(a, b)` gives $[a, a + 1, \ldots, b]$, and `range(a, b, step)` uses the given step.

### Details
- The bounds and the step must be integers; `seq` allows any numbers.
- `range(0)` is the empty list.

### Examples
#### Basic examples
```
> range(5)
[1, 2, 3, 4, 5]
> range(2, 6)
[2, 3, 4, 5, 6]
```
#### Scope
```
> range(1, 10, 2)
[1, 3, 5, 7, 9]
> range(10, 1, -3)
[10, 7, 4, 1]
> range(0)
[]
```
#### Applications
Combined with `map` and `select`:
```
> select(isprime, range(50))
[2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47]
> map(k -> k!, range(6))
[1, 2, 6, 24, 120, 720]
```

### See also
seq, map, select

## map

`map(f, xs)` applies the function *f* to each element of *xs*.

### Details
- *f* can be a lambda (`t -> t^2`), a builtin function name (`sin`), or a function you defined.
- `map` does not descend into nested lists: *f* receives each element, lists included.
- Many functions thread over lists on their own: `sin([0, pi])` works without `map`.

### Examples
#### Basic examples
```
> map(t -> t^2, [1, 2, 3])
[1, 4, 9]
```
#### Scope
Builtin functions:
```
> map(sin, [0, pi/6, pi/2])
[0, 1/2, 1]
```
Functions you define:
```
> f(t) = t^2 + 1
f(t) = t^2 + 1
> map(f, [1, 2, 3])
[2, 5, 10]
```
Nested lists:
```
> map(row -> total(row), [[1, 2], [3, 4]])
[3, 7]
```
#### Applications
Derivatives of a list of functions:
```
> map(g -> diff(g, x), [sin(x), x^3, exp(2x)])
[cos(x), 3*x^2, 2*exp(2*x)]
```
#### Properties and relations
Threading over lists gives the same result as `map` for most functions:
```
> map(sqrt, [1, 4, 9])
[1, 2, 3]
> sqrt([1, 4, 9])
[1, 2, 3]
```

### See also
select, fold, seq, nest

## select

`select(f, xs)` gives the elements of *xs* for which `f(x)` is true.

### Details
- The test may give `true`/`false`, or a comparison or equation that can be decided, such as `t > 2` or `mod(t, 3) == 0`.
- A condition that cannot be decided (because of a symbol) counts as false.
- `filter` is an alias.

### Examples
#### Basic examples
```
> select(t -> t > 2, [1, 2, 3, 4])
[3, 4]
```
#### Scope
Builtin predicates:
```
> select(isprime, range(30))
[2, 3, 5, 7, 11, 13, 17, 19, 23, 29]
```
Equations:
```
> select(t -> mod(t, 3) == 0, range(20))
[3, 6, 9, 12, 15, 18]
```
Combined conditions:
```
> select(n -> and(isprime(n), isprime(n + 2)), range(100))
[3, 5, 11, 17, 29, 41, 59, 71]
```
#### Applications
The roots of a polynomial that are real:
```
> select(r -> im(r) == 0, roots(x^5 - 3x + 1))
[-1.38879198440725, 0.334734141943353, 1.21464804269846]
```
Perfect numbers:
```
> select(n -> sigma(n) == 2n, range(1000))
[6, 28, 496]
```

### See also
map, fold, if, and

## fold

`fold(f, xs, init)` combines the elements of *xs* from the left: $f(\ldots f(f(\mathit{init}, x_1), x_2)\ldots, x_n)$.

`fold(f, xs)` starts from the first element instead: $f(\ldots f(x_1, x_2)\ldots, x_n)$.

### Details
- *f* takes two arguments: the accumulated value and the next element.
- With an empty list, `init` is returned; without `init`, an empty list is an error.
- Known as *reduce* in other languages; `reduce` is an alias. `foldlist` gives all the intermediate values.

### Examples
#### Basic examples
```
> fold((a, b) -> a*b, range(1, 10))
3628800
```
#### Scope
An initial value:
```
> fold((a, b) -> a + b, [1, 2, 3], 100)
106
> fold((a, b) -> a + b, [], 0)
0
```
Symbolic values:
```
> fold((a, b) -> a b + 1, [x, y, z])
z*(x*y + 1) + 1
```
#### Applications
Digits to a number, by Horner's rule:
```
> fold((acc, d) -> 10 acc + d, [1, 2, 3, 4])
1234
```
The continued fraction $[1; 2, 2, 2, 2]$, folded from the right by reversing:
```
> fold((acc, a) -> a + 1/acc, reverse([1, 2, 2, 2, 2]))
41/29
> N(sqrt(2))
1.4142135623731
```
The greatest common divisor of a list:
```
> fold(gcd, [84, 126, 210])
42
```
#### Possible issues
An empty list needs an initial value:
```
> fold((a, b) -> a + b, [])
Error: fold: an empty list needs an initial value
```

### See also
foldlist, nest, total, map

## foldlist

`foldlist(f, xs, init)` gives the list of the successive values of `fold`: $[\mathit{init}, f(\mathit{init}, x_1), f(f(\mathit{init}, x_1), x_2), \ldots]$.

`foldlist(f, xs)` starts from the first element.

### Details
- The last element is `fold(f, xs, init)`. With an initial value the result has one more element than *xs*.
- `scan` is an alias.

### Examples
#### Basic examples
```
> foldlist((a, b) -> a + b, [1, 2, 3, 4])
[1, 3, 6, 10]
```
#### Scope
```
> foldlist((a, b) -> a + b, [1, 2, 3, 4], 100)
[100, 101, 103, 106, 110]
> foldlist((a, b) -> a*b, range(1, 8))
[1, 2, 6, 24, 120, 720, 5040, 40320]
```
#### Applications
A random walk with fixed steps:
```
> foldlist((a, b) -> a + b, [1, -1, 1, 1, -1, 1, 1, 1], 0)
[0, 1, 0, 1, 2, 1, 2, 3, 4]
```

### See also
fold, nestlist, total

## length

`length(xs)` gives the number of elements of the list *xs*.

### Details
- Only the top level is counted: a matrix has as many elements as rows.
- `len` and `size` are aliases.

### Examples
#### Basic examples
```
> length([1, 2, 3])
3
> length([])
0
```
#### Scope
```
> length([[1, 2], [3, 4], [5, 6]])
3
> length(flatten([[1, 2], [3, 4], [5, 6]]))
6
```
#### Applications
```
> length(primes(1000))
168
```

### See also
flatten, total

## first

`first(xs)` gives the first element of *xs*.

### Details
- Same as `xs[1]`; an empty list gives an error.

### Examples
#### Basic examples
```
> first([1, 2, 3])
1
```
#### Possible issues
```
> first([])
Error: first: the list is empty
```

### See also
last, rest

## last

`last(xs)` gives the last element of *xs*.

### Details
- Same as `xs[length(xs)]`; an empty list gives an error.

### Examples
#### Basic examples
```
> last([1, 2, 3])
3
```
#### Applications
The last convergent of the Newton iteration for $\sqrt 2$:
```
> last(nestlist(t -> (t + 2/t)/2, 1, 4))
665857/470832
```

### See also
first, rest

## rest

`rest(xs)` gives *xs* without its first element.

### Details
- The rest of an empty list is empty.

### Examples
#### Basic examples
```
> rest([1, 2, 3])
[2, 3]
> rest([])
[]
```
#### Applications
Differences of consecutive elements:
```
> v = [1, 4, 9, 16, 25]
v = [1, 4, 9, 16, 25]
> rest(v) - reverse(rest(reverse(v)))
[3, 5, 7, 9]
```

### See also
first, last

## reverse

`reverse(xs)` gives the elements of *xs* in reverse order.

### Examples
#### Basic examples
```
> reverse([1, 2, 3])
[3, 2, 1]
```
#### Applications
Palindromic numbers:
```
> select(n -> digits(n) == reverse(digits(n)), range(100, 200))
[101, 111, 121, 131, 141, 151, 161, 171, 181, 191]
```

### See also
sort, rest

## sort

`sort(xs)` gives the elements of *xs* in increasing order.

### Details
- Numbers, including exact irrationals such as $\pi$ and $\sqrt{10}$, are sorted by value. Lists are sorted lexicographically. Other expressions are sorted in a canonical order, after the numbers.
- The sort is stable.

### Examples
#### Basic examples
```
> sort([3, 1, 2])
[1, 2, 3]
```
#### Scope
Exact values:
```
> sort([pi, 3, sqrt(10), 22/7])
[3, pi, 22/7, sqrt(10)]
```
Lists:
```
> sort([[2, 1], [1, 5], [1, 2, 0]])
[[1, 2, 0], [1, 5], [2, 1]]
```
Symbols:
```
> sort([x, 2, a])
[2, a, x]
```
#### Applications
The median of a list:
```
> sort([7, 1, 4, 9, 2])[3]
4
```
Sort in decreasing order:
```
> reverse(sort([3, 1, 2]))
[3, 2, 1]
```

### See also
reverse, max, min

## flatten

`flatten(xs)` removes all the nesting from *xs*, giving the list of its innermost elements.

### Examples
#### Basic examples
```
> flatten([[1, 2], [3, [4]]])
[1, 2, 3, 4]
```
#### Applications
The entries of a matrix:
```
> flatten([[1, 2], [3, 4]])
[1, 2, 3, 4]
```

### See also
join, length

## join

`join(a, b, …)` concatenates lists.

### Details
- Arguments that are not lists are added as single elements.
- `concat` is an alias.

### Examples
#### Basic examples
```
> join([1, 2], [3])
[1, 2, 3]
```
#### Scope
```
> join([1], [2], [3, 4])
[1, 2, 3, 4]
> join([1, 2], 3)
[1, 2, 3]
```

### See also
flatten, rest

## total

`total(xs)` gives the sum of the elements of *xs*.

### Details
- The sum is exact and simplified. A list of vectors or matrices of the same size is summed element by element.
- The total of an empty list is 0.

### Examples
#### Basic examples
```
> total([1, 2, 3])
6
```
#### Scope
Symbolic elements:
```
> total([x, y, x])
y + 2*x
```
Vectors:
```
> total([[1, 2], [3, 4], [5, 6]])
[9, 12]
```
#### Applications
The mean of a list:
```
> v = [2, 3, 5, 7, 11]
v = [2, 3, 5, 7, 11]
> total(v)/length(v)
28/5
```
#### Properties and relations
`sum` adds the values of an expression; `total` adds the elements of a list:
```
> total(range(100))
5050
> sum(k, k, 1, 100)
5050
```

### See also
sum, fold, length
