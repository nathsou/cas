# Sets

A finite set is written as a list. The set functions treat a list as the set of its elements: order and repetitions do not matter, and the results are **sorted, with each element once**. Numbers are sorted by value, other expressions in the canonical order.

Elements are compared as expressions in canonical form: `1 + x` and `x + 1` are the same element, but `1` and `1.0` are different ones, as are `(x + 1)^2` and `x^2 + 2x + 1`.

```
> A = [1, 2, 3, 4]
A = [1, 2, 3, 4]
> B = [3, 4, 5]
B = [3, 4, 5]
> union(A, B)
[1, 2, 3, 4, 5]
> intersection(A, B)
[3, 4]
> complement(A, B)
[1, 2]
> subset([1, 2], A)
true
```

## union

`union(a, b, …)` gives the elements that belong to at least one of the lists, sorted and without repetitions.

`union(xs)` gives the elements of *xs* sorted and without repetitions.

### Details
- `{a, b, c}` is `union([a, b, c])`, and `{e for x in xs}` the set of the values of *e*.
- $A \cup B$. For a list without repetitions in its own order, use `unique`.

### Examples
#### Basic examples
```
> union([3, 1], [2, 1])
[1, 2, 3]
> union([b, a, b])
[a, b]
```
#### Applications
The integers below 30 that are squares or cubes:
```
> union(seq(k^2, k, 1, 5), seq(k^3, k, 1, 3))
[1, 4, 8, 9, 16, 25, 27]
```
#### Properties and relations
The size of a union, by inclusion–exclusion:
```
> A = range(2, 100, 2);
> B = range(3, 100, 3);
> [length(union(A, B)), length(A) + length(B) - length(intersection(A, B))]
[67, 67]
```

### See also
intersection, complement, unique, join

## intersection

`intersection(a, b, …)` gives the elements common to all the lists, sorted and without repetitions.

### Details
- $A \cap B$. `intersect` is an alias.

### Examples
#### Basic examples
```
> intersection([1, 2, 3], [2, 3, 4])
[2, 3]
```
#### Applications
Common divisors, and the greatest of them:
```
> intersection(divisors(84), divisors(126))
[1, 2, 3, 6, 7, 14, 21, 42]
> gcd(84, 126)
42
```
Numbers that are both triangular and square, below 2000:
```
> intersection(seq(k (k + 1)/2, k, 1, 70), seq(k^2, k, 1, 45))
[1, 36, 1225]
```

### See also
union, complement, gcd

## complement

`complement(a, b, …)` gives the elements of *a* that are in none of the other lists, sorted and without repetitions.

### Details
- $A \setminus B$. `setdiff` is an alias.

### Examples
#### Basic examples
```
> complement(range(10), primes(10))
[1, 4, 6, 8, 9, 10]
```
#### Applications
The integers below 50 that are not a sum of two squares:
```
> sums = flatten(seq(seq(i^2 + j^2, j, 0, 7), i, 0, 7));
> complement(range(50), sums)
[3, 6, 7, 11, 12, 14, 15, 19, 21, 22, 23, 24, 27, 28, 30, 31, 33, 35, 38, 39, 42, 43, 44, 46, 47, 48]
```

### See also
union, intersection, symdiff, select

## symdiff

`symdiff(a, b)` gives the elements that belong to exactly one of the lists *a* and *b*.

### Details
- $A \mathbin{\triangle} B = (A \setminus B) \cup (B \setminus A)$. `symmetric_difference` is an alias.

### Examples
#### Basic examples
```
> symdiff([1, 2], [2, 3])
[1, 3]
```
#### Properties and relations
```
> A = [1, 2, 3];
> B = [2, 3, 4];
> [symdiff(A, B), complement(union(A, B), intersection(A, B))]
[[1, 4], [1, 4]]
```

### See also
complement, union

## subset

`subset(a, b)` is true when every element of *a* is an element of *b*: $A \subseteq B$.

### Details
- `issubset` is an alias. Two lists are equal as sets when each is a subset of the other.

### Examples
#### Basic examples
```
> subset([1, 2], [1, 2, 3])
true
> subset([1, 4], [1, 2, 3])
false
```
#### Applications
The primes below 30 are among the numbers $6k \pm 1$, except 2 and 3:
```
> subset(complement(primes(30), [2, 3]), union(range(5, 30, 6), range(7, 30, 6)))
true
```

### See also
member, intersection

## member

`member(x, xs)` is true when *x* is an element of *xs*: $x \in X$.

### Details
- `x in xs` is `member(x, xs)`.
- `elem` is an alias.

### Examples
#### Basic examples
```
> member(2, [1, 2, 3])
true
> member(x, [x^2, y])
false
```
#### Applications
The Fibonacci numbers below 30:
```
> F = seq(fibonacci(k), k, 1, 10);
> select(n -> member(n, F), range(30))
[1, 2, 3, 5, 8, 13, 21]
```

### See also
subset, position, count
