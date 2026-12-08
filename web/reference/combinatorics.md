# Combinatorics

Combinatorics counts arrangements. The functions here come in two kinds. Some **list** the arrangements themselves: `permutations`, `combinations`, `subsets`, `tuples` and `integer_partitions`. Others **count** them with exact integers, however large: `binomial`, `stirling2`, `bell`, `catalan`, `partitions` and the rest. A list may have at most 200 000 elements; the counting functions have no such limit.

```
> combinations([a, b, c, d], 2)
[[a, b], [a, c], [a, d], [b, c], [b, d], [c, d]]
> binomial(4, 2)
6
> length(permutations(range(5)))
120
> partitions(100)
190569292
```

The table below gives the number of ways to put *n* objects into *k* boxes, the "twelvefold way" restricted to its most common cases:

| objects | boxes | any number per box | at most one per box | at least one per box |
| --- | --- | --- | --- | --- |
| distinct | distinct | $k^n$ | $k!/(k - n)!$ | $k!\,S(n, k)$ |
| identical | distinct | $\binom{n + k - 1}{n}$ | $\binom{k}{n}$ | $\binom{n - 1}{k - 1}$ |
| distinct | identical | $\sum_{j \le k} S(n, j)$ | 1 if $n \le k$ | $S(n, k)$ |

Here $S(n, k)$ is `stirling2(n, k)`.

## permutations

`permutations(xs)` gives all the orderings of the elements of *xs*.

`permutations(xs, k)` gives all the ordered selections of *k* elements.

### Details
- The orderings are in lexicographic order of the positions, so a sorted list gives its permutations sorted.
- There are $n!$ permutations of $n$ elements, and $n!/(n - k)!$ of $k$ of them. Repeated elements give repeated permutations: use `unique` to remove them.

### Examples
#### Basic examples
```
> permutations([a, b, c])
[[a, b, c], [a, c, b], [b, a, c], [b, c, a], [c, a, b], [c, b, a]]
> permutations(range(4), 2)
[[1, 2], [1, 3], [1, 4], [2, 1], [2, 3], [2, 4], [3, 1], [3, 2], [3, 4], [4, 1], [4, 2], [4, 3]]
```
#### Applications
The permutations of 4 elements with no fixed point (derangements):
```
> length(select(p -> all(k -> p[k] != k, range(4)), permutations(range(4))))
9
> subfactorial(4)
9
```
The distinct anagrams of a word with a repeated letter:
```
> length(unique(permutations([m, a, m, a])))
6
> multinomial(2, 2)
6
```
#### Properties and relations
```
> [length(permutations(range(6))), 6!]
[720, 720]
```

### See also
combinations, shuffle, subfactorial, factorial

## combinations

`combinations(xs, k)` gives all the ways to choose *k* elements of *xs*, each choice keeping the order of *xs*.

### Details
- There are $\binom{n}{k}$ combinations, in lexicographic order of the positions.
- When *k* is larger than the length of *xs*, there are none.

### Examples
#### Basic examples
```
> combinations(range(5), 3)
[[1, 2, 3], [1, 2, 4], [1, 2, 5], [1, 3, 4], [1, 3, 5], [1, 4, 5], [2, 3, 4], [2, 3, 5], [2, 4, 5], [3, 4, 5]]
```
#### Applications
The hands of 3 cards from 6 whose values add up to 10:
```
> select(c -> total(c) == 10, combinations(range(6), 3))
[[1, 3, 6], [1, 4, 5], [2, 3, 5]]
```
The subsets of size 2 of a set, and their number:
```
> c = combinations([a, b, c, d], 2)
c = [[a, b], [a, c], [a, d], [b, c], [b, d], [c, d]]
> [length(c), binomial(4, 2)]
[6, 6]
```

### See also
permutations, subsets, binomial

## subsets

`subsets(xs)` gives all the subsets of *xs*: its **power set**.

### Details
- The subsets come by size, from the empty set to *xs* itself, and in lexicographic order within a size.
- A set of $n$ elements has $2^n$ subsets. `powerset` is an alias.

### Examples
#### Basic examples
```
> subsets([a, b, c])
[[], [a], [b], [c], [a, b], [a, c], [b, c], [a, b, c]]
```
#### Applications
The subsets of $\{1, \ldots, 10\}$ with sum 10:
```
> select(s -> total(s) == 10, subsets(range(10)))
[[10], [1, 9], [2, 8], [3, 7], [4, 6], [1, 2, 7], [1, 3, 6], [1, 4, 5], [2, 3, 5], [1, 2, 3, 4]]
```
#### Properties and relations
Counting the subsets by size gives a row of Pascal's triangle:
```
> map(t -> t[2], tally(map(length, subsets(range(6)))))
[1, 6, 15, 20, 15, 6, 1]
> seq(binomial(6, k), k, 0, 6)
[1, 6, 15, 20, 15, 6, 1]
```

### See also
combinations, tuples

## tuples

`tuples(xs, k)` gives all the lists of *k* elements of *xs*, repetitions allowed.

`tuples([l1, l2, …])` gives all the lists whose first element is taken from *l1*, the second from *l2*, and so on.

### Details
- There are $n^k$ tuples, in lexicographic order: `tuples([0, 1], k)` counts in binary.

### Examples
#### Basic examples
```
> tuples([0, 1], 3)
[[0, 0, 0], [0, 0, 1], [0, 1, 0], [0, 1, 1], [1, 0, 0], [1, 0, 1], [1, 1, 0], [1, 1, 1]]
> tuples([[a, b], [1, 2, 3]])
[[a, 1], [a, 2], [a, 3], [b, 1], [b, 2], [b, 3]]
```
#### Applications
The outcomes of three dice whose sum is 10, among $6^3 = 216$:
```
> length(select(t -> total(t) == 10, tuples(range(6), 3)))
27
```
Truth tables:
```
> map(t -> [t[1], t[2], t[1] and not t[2]], tuples([true, false], 2))
[[true, true, false], [true, false, true], [false, true, false], [false, false, false]]
```

### See also
cartesian, permutations, subsets

## cartesian

`cartesian(a, b, …)` gives the **cartesian product** $A \times B \times \cdots$: all lists $[x, y, \ldots]$ with $x$ in *a*, $y$ in *b*, and so on.

### Details
- `cartesian(a, b)` is the same as `tuples([a, b])`.

### Examples
#### Basic examples
```
> cartesian([a, b], [1, 2])
[[a, 1], [a, 2], [b, 1], [b, 2]]
```
#### Applications
The points of a small grid:
```
> cartesian(range(0, 2), range(0, 1))
[[0, 0], [0, 1], [1, 0], [1, 1], [2, 0], [2, 1]]
```

### See also
tuples, zip

## stirling1

`stirling1(n, k)` gives the signed Stirling number of the first kind $s(n, k)$.

### Details
- $s(n, k)$ is the coefficient of $x^k$ in the falling factorial $x(x - 1)\cdots(x - n + 1)$.
- Its absolute value $|s(n, k)|$ counts the permutations of $n$ elements with exactly $k$ cycles.
- The recurrence is $s(n, k) = s(n - 1, k - 1) - (n - 1)\,s(n - 1, k)$.

### Examples
#### Basic examples
```
> stirling1(5, 2)
-50
> map(k -> stirling1(4, k), range(0, 4))
[0, -6, 11, -6, 1]
```
#### Properties and relations
The coefficients of the falling factorial:
```
> coeffs(expand(falling_factorial(x, 4)), x)
[0, -6, 11, -6, 1]
```
The unsigned numbers add up to $n!$:
```
> total(map(k -> abs(stirling1(6, k)), range(0, 6)))
720
```

### See also
stirling2, falling_factorial

## stirling2

`stirling2(n, k)` gives the Stirling number of the second kind $S(n, k)$: the number of ways to partition a set of $n$ elements into $k$ non-empty blocks.

### Details
- $S(n, k) = k\,S(n - 1, k) + S(n - 1, k - 1)$, with $S(0, 0) = 1$.
- $x^n = \sum_k S(n, k)\,x(x - 1)\cdots(x - k + 1)$.

### Examples
#### Basic examples
```
> stirling2(10, 3)
9330
> map(k -> stirling2(5, k), range(0, 5))
[0, 1, 15, 25, 10, 1]
```
#### Applications
The number of surjections from 6 elements onto 3:
```
> 3! stirling2(6, 3)
540
```
#### Properties and relations
A row adds up to a Bell number:
```
> [total(map(k -> stirling2(7, k), range(0, 7))), bell(7)]
[877, 877]
```

### See also
stirling1, bell

## bell

`bell(n)` gives the Bell number $B_n$: the number of partitions of a set of $n$ elements.

### Details
- Computed with the Bell triangle. $B_n = \sum_k S(n, k)$.

### Examples
#### Basic examples
```
> seq(bell(n), n, 0, 10)
[1, 1, 2, 5, 15, 52, 203, 877, 4140, 21147, 115975]
```
#### Applications
The number of ways to group 5 people into teams of any sizes:
```
> bell(5)
52
```

### See also
stirling2, partitions

## catalan

`catalan(n)` gives the Catalan number $C_n = \frac{1}{n + 1}\binom{2n}{n}$.

### Details
- $C_n$ counts, among many other things, the ways to match $n$ pairs of parentheses, the binary trees with $n$ internal nodes, and the triangulations of a polygon with $n + 2$ sides.

### Examples
#### Basic examples
```
> seq(catalan(n), n, 0, 10)
[1, 1, 2, 5, 14, 42, 132, 429, 1430, 4862, 16796]
```
#### Applications
The well-matched strings of 4 pairs of parentheses, as $\pm 1$ steps whose running sums never go below 0:
```
> paths = select(t -> total(t) == 0 and min(accumulate(t)) >= 0, tuples([1, -1], 8));
> [length(paths), catalan(4)]
[14, 14]
```
#### Properties and relations
```
> [catalan(10), binomial(20, 10)/11]
[16796, 16796]
```

### See also
binomial

## partitions

`partitions(n)` gives the number $p(n)$ of partitions of the integer *n*: the ways to write *n* as a sum of positive integers, without regard to order.

### Details
- Computed with Euler's pentagonal number theorem, $p(n) = \sum_{k \ne 0} (-1)^{k + 1} p\!\left(n - \tfrac{k(3k - 1)}{2}\right)$, for $n \le 20000$.
- Hardy and Ramanujan found $p(n) \sim \frac{1}{4n\sqrt3} e^{\pi\sqrt{2n/3}}$.

### Examples
#### Basic examples
```
> seq(partitions(n), n, 0, 10)
[1, 1, 2, 3, 5, 7, 11, 15, 22, 30, 42]
> partitions(1000)
24061467864032622473692149727991
```
#### Applications
Ramanujan's congruence $p(5k + 4) \equiv 0 \pmod 5$:
```
> map(k -> mod(partitions(5k + 4), 5), range(0, 8))
[0, 0, 0, 0, 0, 0, 0, 0, 0]
```
The Hardy–Ramanujan estimate:
```
> N(partitions(1000)/(exp(pi sqrt(2000/3))/(4000 sqrt(3))))
0.986045057611323
```

### See also
integer_partitions, bell

## integer_partitions

`integer_partitions(n)` gives the partitions of *n* as lists of parts, largest part first.

`integer_partitions(n, k)` gives the partitions into at most *k* parts.

### Details
- The partitions are in reverse lexicographic order.
- At most $n = 200$.

### Examples
#### Basic examples
```
> integer_partitions(5)
[[5], [4, 1], [3, 2], [3, 1, 1], [2, 2, 1], [2, 1, 1, 1], [1, 1, 1, 1, 1]]
> integer_partitions(6, 2)
[[6], [5, 1], [4, 2], [3, 3]]
```
#### Applications
Partitions into distinct parts are as many as partitions into odd parts (Euler):
```
> ps = integer_partitions(12);
> [count(ps, p -> length(unique(p)) == length(p)), count(ps, p -> all(t -> mod(t, 2) == 1, p))]
[15, 15]
```

### See also
partitions

## multinomial

`multinomial(k1, k2, …)` gives the multinomial coefficient $\frac{(k_1 + k_2 + \cdots)!}{k_1!\,k_2!\cdots}$.

### Details
- It counts the ways to split $k_1 + k_2 + \cdots$ objects into groups of sizes $k_1, k_2, \ldots$, and is the coefficient of $x^{k_1} y^{k_2}\cdots$ in $(x + y + \cdots)^{k_1 + k_2 + \cdots}$.
- `multinomial(k, n - k)` is `binomial(n, k)`.

### Examples
#### Basic examples
```
> multinomial(2, 3, 4)
1260
```
#### Applications
The anagrams of MISSISSIPPI (1 M, 4 I, 4 S, 2 P):
```
> multinomial(1, 4, 4, 2)
34650
```
#### Properties and relations
```
> coeff(coeff(expand((x + y + z)^9), x, 2), y, 3)
1260*z^4
```

### See also
binomial, permutations

## subfactorial

`subfactorial(n)` gives the number of **derangements** $!n$: permutations of $n$ elements that leave no element in place.

### Details
- $!n = (n - 1)\,(!(n - 1) + !(n - 2))$, and $!n$ is the integer nearest to $n!/e$.
- `derangements` is an alias.

### Examples
#### Basic examples
```
> seq(subfactorial(n), n, 0, 8)
[1, 0, 1, 2, 9, 44, 265, 1854, 14833]
```
#### Applications
The probability that nobody gets their own hat back tends to $1/e$:
```
> N([subfactorial(10)/10!, exp(-1)])
[0.367879464285714, 0.367879441171442]
```

### See also
permutations, factorial

## factorial2

`factorial2(n)` gives the double factorial $n!! = n(n - 2)(n - 4)\cdots$, down to 1 or 2.

### Details
- $0!! = (-1)!! = 1$. `doublefactorial` is an alias.
- Writing `n!!` applies the factorial twice: it is $(n!)!$, not the double factorial.

### Examples
#### Basic examples
```
> factorial2(9)
945
> factorial2(10)
3840
```
#### Properties and relations
$(2n)!! = 2^n n!$:
```
> [factorial2(12), 2^6*6!]
[46080, 46080]
```
Wallis' integral $\int_0^{\pi/2} \sin^{8} x\,dx = \frac{7!!}{8!!}\frac{\pi}{2}$:
```
> integrate(sin(x)^8, x, 0, pi/2)
35*pi/256
> factorial2(7)/factorial2(8) pi/2
35*pi/256
```

### See also
factorial, gamma

## pochhammer

`pochhammer(x, n)` gives the rising factorial $x^{\overline{n}} = x(x + 1)\cdots(x + n - 1)$.

### Details
- *n* must be a non-negative integer; *x* may be any expression. `pochhammer(x, 0)` is 1.
- $x^{\overline{n}} = \Gamma(x + n)/\Gamma(x)$. `rising_factorial` is an alias.

### Examples
#### Basic examples
```
> pochhammer(x, 3)
x*(x + 1)*(x + 2)
> pochhammer(1/2, 3)
15/8
```
#### Properties and relations
```
> [pochhammer(1, 5), 5!]
[120, 120]
```

### See also
falling_factorial, factorial, gamma

## falling_factorial

`falling_factorial(x, n)` gives $x^{\underline{n}} = x(x - 1)\cdots(x - n + 1)$.

### Details
- For integers, it counts the ordered selections of *n* objects among *x*.

### Examples
#### Basic examples
```
> falling_factorial(10, 3)
720
> expand(falling_factorial(x, 3))
x^3 - 3*x^2 + 2*x
```
#### Properties and relations
Finite differences of falling factorials behave like derivatives of powers: $\Delta x^{\underline{3}} = 3x^{\underline{2}}$.
```
> expand(falling_factorial(x + 1, 3) - falling_factorial(x, 3) - 3 falling_factorial(x, 2))
0
```

### See also
pochhammer, stirling1, binomial

## harmonic

`harmonic(n)` gives the harmonic number $H_n = 1 + \frac12 + \cdots + \frac1n$, exactly.

`harmonic(n, r)` gives $\sum_{k=1}^{n} 1/k^r$.

### Details
- $H_n = \ln n + \gamma + \frac{1}{2n} + O(n^{-2})$, where $\gamma \approx 0.5772$ is the Euler–Mascheroni constant.
- `harmonic(oo)` is $\infty$.

### Examples
#### Basic examples
```
> harmonic(10)
7381/2520
> harmonic(4, 2)
205/144
```
#### Applications
The coupon collector: the expected number of draws to collect all of 50 coupons is $50 H_{50}$:
```
> N(50 harmonic(50))
224.960266916471
```
The Euler–Mascheroni constant as a limit:
```
> N(harmonic(1000) - log(1000))
0.577715581568208
```

### See also
sum, accumulate
