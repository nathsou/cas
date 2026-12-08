# Lists

A list is written with brackets: `[1, 2, 3]`. Lists hold any expressions, including other lists: a matrix is a list of rows. Elements are numbered from 1: `v[1]` is the first element of `v`, `v[-1]` the last, and `M[i, j]` the element in row *i* and column *j*. A **slice** `v[a..b]` gives the elements from position *a* to *b*; negative positions count from the end, so `v[2..-1]` is all but the first.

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
> v[2..4]
[4, 9, 16]
```

Other functions count, search and rearrange: `count`, `position`, `tally`, `unique`, `sortby`, `groupby`, `partition`, `zip`, `take` and `drop`. The set functions (`union`, `intersection`, …) are in **Sets**.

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
- `a..b` is `range(a, b)`. A `for` loop through a range counts without building the list.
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
- `map(xs, f)`, with the list first, is the same, so that `xs |> map(f)` and `xs.map(f)` work.
- *f* can be a lambda (`t -> t^2`), a builtin function name (`sin`), or a function you defined.
- `map` does not descend into nested lists: *f* receives each element, lists included.
- Many functions thread over lists on their own: `sin([0, pi])` works without `map`.
- On an iterator, `map` gives an iterator whose values are computed as it is gone through (see Iterators in Programming).

### Examples
#### Basic examples
```
> map(t -> t^2, [1, 2, 3])
[1, 4, 9]
```
#### Scope
In a pipe, or as a method:
```
> [1, 2, 3] |> map(t -> t^2)
[1, 4, 9]
> range(5).map(t -> 2^t)
[2, 4, 8, 16, 32]
```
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
- `select(xs, f)`, with the list first, is the same, so that `xs |> select(f)` and `xs.select(f)` work.
- The test may give `true`/`false`, or a comparison or equation that can be decided, such as `t > 2` or `mod(t, 3) == 0`.
- A condition that cannot be decided (because of a symbol) counts as false.
- `filter` is an alias.
- On an iterator, `select` gives an iterator of the values that pass, computed as it is gone through.

### Examples
#### Basic examples
```
> select(t -> t > 2, [1, 2, 3, 4])
[3, 4]
```
#### Scope
In a pipe, or as a method:
```
> range(30) |> select(isprime)
[2, 3, 5, 7, 11, 13, 17, 19, 23, 29]
> range(10).select(t -> mod(t, 3) == 0)
[3, 6, 9]
```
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
- `fold(xs, f, init)`, with the list first, is the same, so that `xs |> fold(f, init)` works.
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
In a pipe:
```
> range(5) |> fold((a, b) -> 10a + b)
12345
```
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
- `foldlist(xs, f, init)`, with the list first, is the same, so that `xs |> foldlist(f)` works.
- The last element is `fold(f, xs, init)`. With an initial value the result has one more element than *xs*.
- `scan` is an alias.

### Examples
#### Basic examples
```
> foldlist((a, b) -> a + b, [1, 2, 3, 4])
[1, 3, 6, 10]
```
#### Scope
In a pipe:
```
> range(6) |> foldlist((a, b) -> a b)
[1, 2, 6, 24, 120, 720]
```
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
- On an iterator, `first(it)` stops it after its first value: `first(1..oo |> select(n -> n^2 > 50))` is `8`.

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

## take

`take(xs, n)` gives the first *n* elements of *xs*.

`take(xs, -n)` gives the last *n* elements.

### Details
- If *xs* has fewer than *n* elements, all of them are given.
- The slice `xs[a..b]` gives the elements from position *a* to *b*. Negative positions count from the end: `xs[-3..-1]` is the same as `take(xs, -3)`.
- On an iterator, `take(it, n)` stops it after *n* values, so it works on infinite iterators: `take(1..oo |> select(isprime), 3)` is `[2, 3, 5]`.

### Examples
#### Basic examples
```
> take(range(10), 3)
[1, 2, 3]
> take(range(10), -3)
[8, 9, 10]
```
#### Scope
Slices:
```
> v = range(10, 100, 10)
v = [10, 20, 30, 40, 50, 60, 70, 80, 90, 100]
> v[3..5]
[30, 40, 50]
> v[2..-2]
[20, 30, 40, 50, 60, 70, 80, 90]
```
#### Applications
The five integers up to 30 with the largest totient:
```
> take(sortby(range(30), n -> -totient(n)), 5)
[29, 23, 25, 19, 27]
```
#### Properties and relations
`take` and `drop` split a list in two:
```
> join(take(range(6), 2), drop(range(6), 2))
[1, 2, 3, 4, 5, 6]
```

### See also
drop, first, last, rest

## drop

`drop(xs, n)` gives *xs* without its first *n* elements.

`drop(xs, -n)` gives *xs* without its last *n* elements.

### Details
- On an iterator, `drop(it, n)` gives an iterator that skips the first *n* values.

### Examples
#### Basic examples
```
> drop(range(10), 7)
[8, 9, 10]
> drop(range(10), -7)
[1, 2, 3]
```
#### Applications
The terms of a sequence after the first few, which have not settled yet:
```
> drop(nestlist(cos, 1.0, 40), 35)
[0.739084868386714, 0.739085311606762, 0.73908501304842, 0.739085214160917, 0.739085078689123, 0.739085169944554]
```

### See also
take, rest, partition

## zip

`zip(a, b, …)` gives the list of the first elements of the lists, then of their second elements, and so on: $[[a_1, b_1], [a_2, b_2], \ldots]$.

### Details
- The result is as long as the shortest list.
- For lists of the same length, `zip(a, b)` is `transpose([a, b])`.

### Examples
#### Basic examples
```
> zip([1, 2, 3], [x, y, z])
[[1, x], [2, y], [3, z]]
```
#### Scope
Three lists:
```
> zip(range(3), [a, b, c], [true, false, true])
[[1, a, true], [2, b, false], [3, c, true]]
```
#### Applications
Points for `listplot`:
```
> xs = seq(k/4, k, 0, 8);
> pts = zip(xs, map(t -> t^2, xs))
pts = [[0, 0], [1/4, 1/16], [1/2, 1/4], [3/4, 9/16], [1, 1], [5/4, 25/16], [3/2, 9/4], [7/4, 49/16], [2, 4]]
```
Pairs of consecutive elements:
```
> v = primes(20)
v = [2, 3, 5, 7, 11, 13, 17, 19]
> zip(v, drop(v, 1))
[[2, 3], [3, 5], [5, 7], [7, 11], [11, 13], [13, 17], [17, 19]]
```

### See also
transpose, partition, map

## count

`count(xs, x)` gives the number of elements of *xs* equal to *x*.

`count(xs, f)` gives the number of elements for which the function *f* is true.

### Details
- When the second argument is a lambda or the name of a function, it is applied to the elements; otherwise elements are compared with it.
- Equality is structural: `1` and `1.0` are different elements.

### Examples
#### Basic examples
```
> count([1, 2, 1, 3, 1], 1)
3
> count(range(100), isprime)
25
```
#### Scope
A lambda:
```
> count(range(1000), n -> mod(n, 7) == 3)
143
```
#### Applications
How often each sum of two dice occurs:
```
> sums = flatten(seq(seq(i + j, j, 1, 6), i, 1, 6));
> map(s -> count(sums, s), range(2, 12))
[1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1]
```
#### Properties and relations
`count(xs, f)` is the length of `select(f, xs)`:
```
> length(select(isprime, range(100)))
25
```

### See also
position, tally, select

## position

`position(xs, x)` gives the positions of the elements of *xs* equal to *x*.

`position(xs, f)` gives the positions of the elements for which *f* is true.

### Examples
#### Basic examples
```
> position([a, b, a, c], a)
[1, 3]
> position(digits(2^50), 9)
[6, 7, 8]
```
#### Applications
Where the prime gaps are larger than 10:
```
> p = primes(1000);
> position(differences(p), g -> g > 10)
[30, 46, 47, 62, 66, 91, 97, 99, 114, 121, 137, 139, 146, 150, 154, 162]
```

### See also
count, argmax, select

## unique

`unique(xs)` gives the elements of *xs* without repetitions, in the order in which they first appear.

### Details
- `union(xs)` also removes repetitions, but sorts the elements.
- `deduplicate` is an alias.

### Examples
#### Basic examples
```
> unique([3, 1, 3, 2, 1])
[3, 1, 2]
```
#### Applications
The distinct last digits of the squares:
```
> unique(map(n -> mod(n^2, 10), range(100)))
[1, 4, 9, 6, 5, 0]
```

### See also
union, tally

## tally

`tally(xs)` gives each distinct element of *xs* with the number of times it occurs: $[[x_1, n_1], [x_2, n_2], \ldots]$.

### Details
- The elements appear in the order of their first occurrence; use `sort` for another order.
- `counts` is an alias.

### Examples
#### Basic examples
```
> tally([a, b, a, c, a])
[[a, 3], [b, 1], [c, 1]]
```
#### Applications
Frequencies of the digits of $2^{1000}$:
```
> sort(tally(digits(2^1000)))
[[0, 28], [1, 34], [2, 23], [3, 25], [4, 35], [5, 35], [6, 34], [7, 35], [8, 30], [9, 23]]
```
The distribution of the number of distinct prime factors below 1000:
```
> sort(tally(map(n -> length(primefactors(n)), range(2, 1000))))
[[1, 193], [2, 508], [3, 275], [4, 23]]
```

### See also
count, unique, groupby, histogram

## any

`any(f, xs)` is true when *f* is true for some element of *xs*.

`any(xs)` is true when some element of *xs* is true.

### Details
- `any(xs, f)`, with the list first, is the same, so that `xs |> any(f)` works.
- The elements are tested in order, and the test stops at the first true one.
- A condition that is neither true nor false is an error.
- `any` of an empty list is false.

### Examples
#### Basic examples
```
> any(isprime, [4, 6, 7])
true
> any([1 > 2, 3 > 4])
false
```
#### Scope
In a pipe:
```
> [4, 6, 9] |> any(isprime)
false
```
#### Applications
Is 1000 a sum of two squares?
```
> any(k -> issquare(1000 - k^2), range(0, 31))
true
```

### See also
all, select, count

## all

`all(f, xs)` is true when *f* is true for every element of *xs*.

`all(xs)` is true when every element of *xs* is true.

### Details
- `all(xs, f)`, with the list first, is the same, so that `xs |> all(f)` works.
- The test stops at the first false element. `all` of an empty list is true.

### Examples
#### Basic examples
```
> all(t -> t > 0, [1, 2, 3])
true
> all([true, 1 > 2])
false
```
#### Scope
In a pipe:
```
> [2, 3, 5] |> all(isprime)
true
```
#### Applications
Fermat's little theorem fails for 341 in base 3, though it holds in base 2:
```
> all(a -> powmod(a, 340, 341) == 1, [2, 3])
false
> powmod(2, 340, 341)
1
```

### See also
any, select

## append

`append(xs, x)` adds *x* at the end of the list in the variable *xs*, and gives the new list.

### Details
- `append` changes the variable: `append(xs, x)` is `xs = appended(xs, x)`, and `xs.append(x)` is the same. It also works on an entry of a list, as in `append(m[2], x)`.
- Other variables that held the list keep their value: after `ys = xs; append(xs, 1)`, *ys* is unchanged.
- Given a list rather than a variable, as in `append([1, 2], 3)`, it gives the new list.
- In a loop, the list is extended in place when nothing else holds it, so building a list of *n* elements one at a time takes time proportional to *n*.
- To add the elements of a list, use `join`: `append(xs, [2])` adds the list `[2]` as one element.

### Examples
#### Basic examples
```
> xs = [1, 2]
xs = [1, 2]
> append(xs, 3)
xs = [1, 2, 3]
> xs
[1, 2, 3]
```
As a method:
```
> xs = []
xs = []
> xs.append(5)
xs = [5]
```
#### Scope
In the body of a loop:
```
> squares = []
squares = []
> for k in 1..5 { append(squares, k^2) }

> squares
[1, 4, 9, 16, 25]
```
In a function, on a local list:
```
> evens(n) = {
|   out = []
|   for k in 1..n { if mod(k, 2) == 0 { append(out, k) } }
|   out
| }
evens(n) = (defined)
> evens(10)
[2, 4, 6, 8, 10]
```
#### Properties and relations
Other variables keep the list they had:
```
> xs = [1]; ys = xs
ys = [1]
> append(xs, 2)
xs = [1, 2]
> ys
[1]
```

### See also
appended, prepend, join

## appended

`appended(xs, x)` gives a new list: *xs* with *x* added at the end. *xs* itself is unchanged.

### Examples
#### Basic examples
```
> appended([1, 2], 3)
[1, 2, 3]
> appended([1], [2])
[1, [2]]
```
#### Applications
The Collatz path of 6, built one step at a time:
```
> step(p) = appended(p, if(mod(last(p), 2) == 0, last(p)/2, 3 last(p) + 1))
step(p) = (defined)
> nest(step, [6], 8)
[6, 3, 10, 5, 16, 8, 4, 2, 1]
```

### See also
append, prepended, join

## prepend

`prepend(xs, x)` adds *x* at the start of the list in the variable *xs*, and gives the new list.

### Details
- Like `append`, it changes the variable; `prepended` gives a new list instead.

### Examples
#### Basic examples
```
> xs = [1, 2]
xs = [1, 2]
> prepend(xs, 0)
xs = [0, 1, 2]
```

### See also
prepended, append, join

## prepended

`prepended(xs, x)` gives a new list: *xs* with *x* added at the start. *xs* itself is unchanged.

### Examples
#### Basic examples
```
> prepended([1, 2], 0)
[0, 1, 2]
```

### See also
prepend, appended, join

## replace_at

`replace_at(xs, k, x)` gives *xs* with its *k*-th element replaced by *x*.

### Details
- Positions count from 1, and from the end when negative, as in `xs[k]`.
- In a program, `xs[k] = x` is `xs = replace_at(xs, k, x)`, and `m[i, j] = x` replaces an entry of a matrix.
- The list itself does not change: `replace_at` gives a new list.

### Examples
#### Basic examples
```
> replace_at([1, 2, 3], 2, x)
[1, x, 3]
> replace_at([1, 2, 3], -1, 0)
[1, 2, 0]
```
#### Scope
Assignment to an element:
```
> xs = [0, 0, 0]
xs = [0, 0, 0]
> xs[2] = 5
xs = [0, 5, 0]
> m = [[1, 2], [3, 4]]
m = [[1, 2], [3, 4]]
> m[1, 2] += 10
m = [[1, 12], [3, 4]]
```
#### Applications
Counting the residues mod 4 of the first primes:
```
> counts = [0, 0, 0, 0]
counts = [0, 0, 0, 0]
> for p in primes(100) { counts[mod(p, 4) + 1] += 1 }
> counts
[0, 11, 1, 13]
```

### See also
append, take


## takewhile

`takewhile(p, xs)` gives the elements of *xs* from the start for which *p* is true, up to the first for which it is false.

### Details
- `xs |> takewhile(p)` and `xs.takewhile(p)` give the list first.
- On an iterator, `takewhile` gives an iterator, and stops the one it goes through at the first value for which *p* is false: it can end an infinite iterator.

### Examples
#### Basic examples
```
> takewhile(x -> x < 3, [1, 2, 3, 1])
[1, 2]
> [1, 4, 9, 16, 25] |> takewhile(s -> s < 10)
[1, 4, 9]
```
#### Scope
On an infinite iterator:
```
> 1..oo |> map(n -> n!) |> takewhile(f -> f < 10^6) |> list
[1, 2, 6, 24, 120, 720, 5040, 40320, 362880]
```

### See also
take, select, list

## list

`list(it)` gives the list of the values of the iterator *it*.

### Details
- An iterator is what a function with `yield` gives when called, or `a..oo`, or `map`, `select`, `takewhile`, `drop` and `enumerate` applied to an iterator.
- Functions that expect a list, such as `sum` or `length`, take the list of an iterator's values themselves; `list` makes that list explicit.
- An infinite iterator gives an error after a million values: use `take` instead.
- Given a list, `list` gives it unchanged.

### Examples
#### Basic examples
```
> countdown(n) = { while n > 0 { yield n; n -= 1 } }
countdown(n) = (defined)
> list(countdown(5))
[5, 4, 3, 2, 1]
```
#### Properties and relations
`take` stops an infinite iterator:
```
> take(1..oo |> select(isprime), 8)
[2, 3, 5, 7, 11, 13, 17, 19]
```

### See also
take, takewhile, first

## enumerate

`enumerate(xs)` gives the elements of *xs* with their positions: `[[1, x1], [2, x2], …]`.

### Details
- In a for loop, `for [k, x] in enumerate(xs)` goes through the positions and the elements together.
- On an iterator, `enumerate` gives an iterator of the pairs.

### Examples
#### Basic examples
```
> enumerate([a, b, c])
[[1, a], [2, b], [3, c]]
```
#### Applications
The positions of the primes in a list:
```
> xs = [4, 7, 9, 11, 15]
xs = [4, 7, 9, 11, 15]
> [k for [k, x] in enumerate(xs) if isprime(x)]
[2, 4]
```

### See also
zip, range


## partition

`partition(xs, n)` splits *xs* into consecutive pieces of *n* elements.

`partition(xs, n, step)` gives pieces of *n* elements that start *step* elements apart, overlapping when *step* < *n*.

### Details
- A shorter piece at the end is dropped.
- `chunks` is an alias.

### Examples
#### Basic examples
```
> partition(range(7), 3)
[[1, 2, 3], [4, 5, 6]]
> partition(range(5), 2, 1)
[[1, 2], [2, 3], [3, 4], [4, 5]]
```
#### Applications
A list into a matrix:
```
> partition(range(9), 3)
[[1, 2, 3], [4, 5, 6], [7, 8, 9]]
```
Moving averages over 3 values:
```
> map(w -> total(w)/3, partition([1, 4, 2, 8, 5, 7], 3, 1))
[7/3, 14/3, 5, 20/3]
```

### See also
take, drop, zip

## sortby

`sortby(xs, f)` sorts the elements of *xs* by the values of the function *f*.

### Details
- The values are compared as in `sort`: numbers by value, lists element by element.
- The sort is stable: elements with the same value keep their order.
- `sort_by` is an alias.

### Examples
#### Basic examples
```
> sortby([-3, 1, -2], abs)
[1, -2, -3]
```
#### Applications
Integers by their number of divisors:
```
> sortby(range(12), numdivisors)
[1, 2, 3, 5, 7, 11, 4, 9, 6, 8, 10, 12]
```
Points by their distance to the origin:
```
> sortby([[3, 4], [1, 1], [0, 2]], p -> p[1]^2 + p[2]^2)
[[1, 1], [0, 2], [3, 4]]
```

### See also
sort, argmax

## argmax

`argmax(xs)` gives the position of the largest element of *xs*.

### Details
- When the largest value occurs several times, the first position is given.

### Examples
#### Basic examples
```
> argmax([3, 9, 2, 9])
2
```
#### Applications
The integer below 100 with the most divisors:
```
> d = map(numdivisors, range(100));
> argmax(d)
60
> d[argmax(d)]
12
```

### See also
argmin, max, position

## argmin

`argmin(xs)` gives the position of the smallest element of *xs*.

### Examples
#### Basic examples
```
> argmin([3, 9, 2, 9])
3
```
#### Applications
The fraction $k/12$ closest to $\sqrt{2}$:
```
> argmin(map(k -> abs(k/12 - sqrt(2)), range(24)))
17
```

### See also
argmax, min

## differences

`differences(xs)` gives the differences $x_2 - x_1, x_3 - x_2, \ldots$ of consecutive elements.

### Details
- The result has one element fewer than *xs*. `accumulate` undoes it, up to the first element.
- `diffs` is an alias.

### Examples
#### Basic examples
```
> differences([1, 4, 9, 16, 25])
[3, 5, 7, 9]
```
#### Applications
The second differences of a polynomial of degree 2 are constant:
```
> differences(differences(map(n -> 3n^2 + n, range(6))))
[6, 6, 6, 6]
```
Gaps between primes:
```
> differences(primes(60))
[1, 2, 2, 4, 2, 4, 2, 4, 6, 2, 6, 4, 2, 4, 6, 6]
```

### See also
accumulate, diff

## accumulate

`accumulate(xs)` gives the running sums $x_1, x_1 + x_2, x_1 + x_2 + x_3, \ldots$

### Details
- It is `rest(foldlist((a, b) -> a + b, xs, 0))`.
- `cumsum` is an alias.

### Examples
#### Basic examples
```
> accumulate(range(5))
[1, 3, 6, 10, 15]
```
#### Scope
Symbolic elements:
```
> accumulate([a, b, c])
[a, a + b, a + b + c]
```
#### Applications
The partial sums of the harmonic series:
```
> N(accumulate(map(k -> 1/k, range(8))))
[1.0, 1.5, 1.83333333333333, 2.08333333333333, 2.28333333333333, 2.45, 2.59285714285714, 2.71785714285714]
```

### See also
differences, foldlist, total

## rotate

`rotate(xs, k)` moves the first *k* elements of *xs* to the end.

`rotate(xs)` rotates by one place.

### Details
- A negative *k* rotates to the right.

### Examples
#### Basic examples
```
> rotate(range(5), 2)
[3, 4, 5, 1, 2]
> rotate(range(5), -1)
[5, 1, 2, 3, 4]
```
#### Applications
A circulant matrix:
```
> seq(rotate([1, 2, 3], -k), k, 0, 2)
[[1, 2, 3], [3, 1, 2], [2, 3, 1]]
```

### See also
reverse, shuffle

## groupby

`groupby(xs, f)` groups the elements of *xs* by the value of the function *f*: $[[k_1, [\ldots]], [k_2, [\ldots]], \ldots]$.

### Details
- The groups appear in the order of their first element, and keep the order of the elements.
- `gather` is an alias.

### Examples
#### Basic examples
```
> groupby(range(10), t -> mod(t, 3))
[[1, [1, 4, 7, 10]], [2, [2, 5, 8]], [0, [3, 6, 9]]]
```
#### Applications
Primes by their last digit:
```
> groupby(primes(60), p -> mod(p, 10))
[[2, [2]], [3, [3, 13, 23, 43, 53]], [5, [5]], [7, [7, 17, 37, 47]], [1, [11, 31, 41]], [9, [19, 29, 59]]]
```
Integers by their number of divisors:
```
> groupby(range(16), numdivisors)
[[1, [1]], [2, [2, 3, 5, 7, 11, 13]], [3, [4, 9]], [4, [6, 8, 10, 14, 15]], [6, [12]], [5, [16]]]
```

### See also
tally, select, partition
