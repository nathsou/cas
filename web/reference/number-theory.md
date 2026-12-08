# Number theory

Integers are unbounded: machine integers while they fit in 32 bits, and arbitrary-precision integers beyond (the JavaScript engine's `BigInt`, also used by the WebAssembly build). Every function here is exact.

Primality is tested by trial division by small primes, then the Miller–Rabin test with the first 13 primes as bases, which is proved correct below $3.3 \cdot 10^{24}$. Factoring uses trial division, detection of perfect powers and Pollard's rho method. Counting primes uses the Lucy Hedgehog algorithm, in about $n^{3/4}$ operations. Modular algorithms (Tonelli–Shanks square roots, baby-step giant-step logarithms, the Chinese remainder theorem) work for moduli of any size where their running time allows.

```
> factorint(2^64 - 1)
[[3, 1], [5, 1], [17, 1], [257, 1], [641, 1], [65537, 1], [6700417, 1]]
> isprime(2^89 - 1)
true
> primepi(10^10)
455052511
> powmod(3, 10^100, 10^9 + 7)
9102203
```

## isprime

`isprime(n)` gives `true` if the integer *n* is prime, `false` otherwise.

### Details
- Trial division by the primes below 1000 settles small *n* and removes most composites. Then the strong probable-prime test of Miller and Rabin runs with the bases 2, 3, 5, …, 41: it never rejects a prime, and with these 13 bases no composite below $3.3 \cdot 10^{24}$ passes, so the answer is a proof there. Beyond, a composite passing all 13 bases is possible in principle but none is known.
- Negative numbers, 0 and 1 are not prime.

### Examples
#### Basic examples
```
> isprime(97)
true
> isprime(2^61 - 1)
true
```
#### Scope
Large numbers:
```
> isprime(2^127 - 1)
true
> isprime(10^30 + 57)
true
```
#### Applications
Mersenne exponents below 130:
```
> select(p -> isprime(2^p - 1), primes(130))
[2, 3, 5, 7, 13, 17, 19, 31, 61, 89, 107, 127]
```
Twin primes below 100:
```
> select(p -> isprime(p + 2), primes(100))
[3, 5, 11, 17, 29, 41, 59, 71]
```
#### Properties and relations
Carmichael numbers fool Fermat's test but not this one:
```
> powmod(2, 560, 561)
1
> isprime(561)
false
```

### See also
nextprime, prevprime, factorint, primes

## nextprime

`nextprime(n)` gives the smallest prime greater than *n*.

### Details
- Tests $n + 1, n + 2, \dots$ with `isprime`. By the prime number theorem the gap near $n$ is about $\log n$ on average.

### Examples
#### Basic examples
```
> nextprime(1000)
1009
> nextprime(10^40)
10000000000000000000000000000000000000121
```
#### Applications
A large prime gap:
```
> nextprime(1327) - 1327
34
```

### See also
prevprime, isprime, prime

## prevprime

`prevprime(n)` gives the largest prime less than *n*.

### Examples
#### Basic examples
```
> prevprime(100)
97
> prevprime(2^64)
18446744073709551557
```
#### Possible issues
There is no prime below 2:
```
> prevprime(2)
Error: prevprime: there is no prime below 2
```

### See also
nextprime, isprime

## prime

`prime(n)` gives the *n*-th prime number, for $n \le 2 \cdot 10^9$.

### Details
- An estimate from the inverse of the logarithmic integral is corrected with exact prime counts (`primepi`), then the remaining gap is crossed with a segmented sieve.

### Examples
#### Basic examples
```
> prime(10)
29
> prime(10^6)
15485863
```
#### Applications
```
> map(prime, range(10))
[2, 3, 5, 7, 11, 13, 17, 19, 23, 29]
```
#### Properties and relations
`primepi` is the inverse:
```
> primepi(prime(12345))
12345
```

### See also
primepi, primes, nextprime

## primepi

`primepi(n)` gives $\pi(n)$, the number of primes up to *n*, for $n \le 10^{11}$.

### Details
- Uses the Lucy Hedgehog algorithm (a variant of Legendre's and Meissel's methods): it counts primes up to each value $\lfloor n/k \rfloor$ by sieving out the multiples of each prime $p \le \sqrt n$, in about $n^{3/4}$ operations and $O(\sqrt n)$ memory.

### Examples
#### Basic examples
```
> primepi(100)
25
> primepi(10^9)
50847534
```
#### Applications
Compare with the prime number theorem, $\pi(n) \approx n/\log n$:
```
> N(primepi(10^8)/(10^8/log(10^8)))
1.06129923175648
```

### See also
prime, primes, isprime

## primes

`primes(n)` gives the list of primes up to *n*.

`primes(a, b)` gives the primes between *a* and *b*.

### Details
- A sieve of Eratosthenes, segmented for ranges far from 0. The range may hold at most 20 million numbers, up to $10^{15}$.

### Examples
#### Basic examples
```
> primes(50)
[2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47]
> primes(50, 100)
[53, 59, 61, 67, 71, 73, 79, 83, 89, 97]
```
#### Scope
A window far out:
```
> primes(10^12, 10^12 + 100)
[1000000000039, 1000000000061, 1000000000063, 1000000000091]
```
#### Applications
Prime gaps:
```
> ps = primes(100)
ps = [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89, 97]
> seq(ps[k + 1] - ps[k], k, 1, length(ps) - 1)
[1, 2, 2, 4, 2, 4, 2, 4, 6, 2, 6, 4, 2, 4, 6, 6, 2, 6, 4, 2, 6, 4, 6, 8]
```
The primes $p$ for which 2 is a primitive root:
```
> select(p -> order(2, p) == p - 1, primes(3, 60))
[3, 5, 11, 13, 19, 29, 37, 53, 59]
```

### See also
isprime, primepi, listplot

## factorint

`factorint(n)` gives the prime factorization of the integer *n* as a list of `[prime, exponent]` pairs, primes in increasing order.

### Details
- Trial division by the primes below 1000, then for the remaining cofactor: a primality test, a check for perfect squares, cubes, fifth and seventh powers, and Pollard's rho method (with Floyd's cycle detection) to split it.
- Pollard's rho finds a factor $p$ in about $\sqrt p$ steps, so numbers whose two smallest prime factors both exceed about $10^{12}$ may not be split within the step budget. The unsplit cofactor is then listed as if it were prime.
- The sign of a negative *n* is ignored. `factorint(1)` is `[]`.

### Examples
#### Basic examples
```
> factorint(360)
[[2, 3], [3, 2], [5, 1]]
```
#### Scope
Large numbers:
```
> factorint(2^64 - 1)
[[3, 1], [5, 1], [17, 1], [257, 1], [641, 1], [65537, 1], [6700417, 1]]
> factorint(10^20 + 1)
[[73, 1], [137, 1], [1676321, 1], [5964848081, 1]]
```
Perfect powers:
```
> factorint(3^40)
[[3, 40]]
```
#### Applications
The radical, the product of the distinct primes:
```
> fold((a, b) -> a b, primefactors(720))
30
```
#### Properties and relations
Multiply the factors back:
```
> f = factorint(123456789)
f = [[3, 2], [3607, 1], [3803, 1]]
> fold((a, p) -> a p[1]^p[2], f, 1)
123456789
```

### See also
primefactors, divisors, isprime, factor

## primefactors

`primefactors(n)` gives the distinct prime factors of *n*, in increasing order.

### Examples
#### Basic examples
```
> primefactors(360)
[2, 3, 5]
```
#### Applications
Euler's product formula for the totient:
```
> n = 360
n = 360
> n fold((a, p) -> a (1 - 1/p), primefactors(n), 1)
96
> totient(n)
96
```

### See also
factorint, totient

## divisors

`divisors(n)` gives the positive divisors of *n* in increasing order.

### Details
- Built from the factorization $n = \prod p_i^{e_i}$: there are $\prod (e_i + 1)$ divisors.

### Examples
#### Basic examples
```
> divisors(60)
[1, 2, 3, 4, 5, 6, 10, 12, 15, 20, 30, 60]
```
#### Applications
Perfect numbers equal the sum of their proper divisors:
```
> select(n -> total(divisors(n)) == 2n, range(2, 10000))
[6, 28, 496, 8128]
```

### See also
numdivisors, sigma, factorint

## numdivisors

`numdivisors(n)` gives $\tau(n)$, the number of positive divisors of *n*.

### Details
- $\tau(n) = \prod (e_i + 1)$ for $n = \prod p_i^{e_i}$; it equals `sigma(n, 0)`.

### Examples
#### Basic examples
```
> numdivisors(60)
12
```
#### Applications
Highly composite numbers have more divisors than every smaller number:
```
> numdivisors(720720)
240
```

### See also
divisors, sigma

## sigma

`sigma(n)` gives the sum of the divisors of *n*.

`sigma(n, k)` gives $\sigma_k(n) = \sum_{d \mid n} d^k$.

### Details
- Multiplicative: $\sigma_k(p^e) = 1 + p^k + \dots + p^{ek}$.

### Examples
#### Basic examples
```
> sigma(28)
56
> sigma(12, 2)
210
```
#### Applications
Abundant numbers have $\sigma(n) > 2n$:
```
> select(n -> sigma(n) > 2n, range(100))
[12, 18, 20, 24, 30, 36, 40, 42, 48, 54, 56, 60, 66, 70, 72, 78, 80, 84, 88, 90, 96, 100]
```

### See also
divisors, numdivisors, totient

## totient

`totient(n)` gives Euler's $\varphi(n)$: the number of integers in $1, \dots, n$ coprime to *n*.

### Details
- $\varphi(n) = n \prod_{p \mid n} (1 - 1/p)$, from the factorization.
- It is the order of the multiplicative group modulo *n*: $a^{\varphi(n)} \equiv 1 \pmod n$ for $a$ coprime to *n* (Euler's theorem).

### Examples
#### Basic examples
```
> totient(36)
12
> totient(97)
96
```
#### Properties and relations
Euler's theorem:
```
> powmod(5, totient(36), 36)
1
```
The totients of the divisors add up to *n*:
```
> total(map(totient, divisors(36)))
36
```

### See also
carmichael, order, primefactors

## carmichael

`carmichael(n)` gives Carmichael's $\lambda(n)$: the smallest $m > 0$ with $a^m \equiv 1 \pmod n$ for every $a$ coprime to *n*.

### Details
- $\lambda(n)$ is the exponent of the multiplicative group modulo *n*, the least common multiple of the orders of its elements. It divides $\varphi(n)$.
- From the factorization: $\lambda(p^e) = \varphi(p^e)$ for odd primes, $\lambda(2) = 1$, $\lambda(4) = 2$, $\lambda(2^e) = 2^{e-2}$ for $e \ge 3$, and $\lambda$ of a product of coprime factors is the lcm.

### Examples
#### Basic examples
```
> carmichael(561)
80
> totient(561)
320
```
#### Applications
Carmichael numbers are the composites $n$ with $\lambda(n) \mid n - 1$:
```
> select(n -> and(not(isprime(n)), mod(n - 1, carmichael(n)) == 0), range(3, 3000, 2))
[561, 1105, 1729, 2465, 2821]
```

### See also
totient, order, primitive_root

## mobius

`mobius(n)` gives the Möbius function $\mu(n)$: 0 if *n* has a square factor, otherwise $(-1)^k$ for $k$ prime factors.

### Examples
#### Basic examples
```
> mobius(30)
-1
> mobius(12)
0
> map(mobius, range(10))
[1, -1, -1, 0, -1, 1, -1, 0, 0, 1]
```
#### Properties and relations
The sum of $\mu(d)$ over the divisors of $n > 1$ is 0:
```
> total(map(mobius, divisors(360)))
0
```

### See also
factorint, totient

## jacobi

`jacobi(a, n)` gives the Jacobi symbol $\left(\frac{a}{n}\right)$ for odd positive *n*.

`legendre(a, p)` gives the Legendre symbol for an odd prime *p*.

### Details
- For a prime $p$, $\left(\frac{a}{p}\right)$ is 1 if $a$ is a nonzero square modulo $p$, $-1$ if it is not, and 0 if $p \mid a$. The Jacobi symbol is its multiplicative extension to odd moduli.
- Computed with quadratic reciprocity, like a gcd, without factoring.
- For composite *n*, $\left(\frac{a}{n}\right) = 1$ does not imply that $a$ is a square modulo *n*.

### Examples
#### Basic examples
```
> jacobi(2, 7)
1
> jacobi(3, 7)
-1
```
#### Applications
The quadratic residues modulo 11:
```
> select(a -> jacobi(a, 11) == 1, range(10))
[1, 3, 4, 5, 9]
```
#### Properties and relations
Euler's criterion: $a^{(p-1)/2} \equiv \left(\frac{a}{p}\right) \pmod p$:
```
> powmod(3, 5, 11)
1
> jacobi(3, 11)
1
```

### See also
sqrtmod, powmod

## mod

`mod(a, n)` gives the remainder of *a* modulo *n*, between 0 and $n - 1$ for positive *n*.

### Details
- The result has the sign of *n*: `mod(-7, 3)` is 2, unlike the remainder of truncated division.
- Exact for rational numbers: `mod(7/2, 1)` is 1/2. Floats give a float.
- Threads over lists, in either argument or both.

### Examples
#### Basic examples
```
> mod(17, 5)
2
> mod(-7, 3)
2
```
#### Scope
Rational numbers and lists:
```
> mod(7/2, 1)
1/2
> mod(range(10), 3)
[1, 2, 0, 1, 2, 0, 1, 2, 0, 1]
```
#### Applications
The day of the week 1000 days after a Monday (0):
```
> mod(1000, 7)
6
```

### See also
powmod, divide, crt

## powmod

`powmod(b, e, n)` gives $b^e \bmod n$.

### Details
- Square-and-multiply: about $2\log_2 e$ multiplications of numbers below *n*, so exponents of any size are fast.
- A negative exponent uses the modular inverse of *b*.

### Examples
#### Basic examples
```
> powmod(2, 100, 101)
1
```
#### Scope
Huge exponents:
```
> powmod(3, 10^100, 10^9 + 7)
9102203
```
Negative exponents:
```
> powmod(3, -1, 7)
5
```
#### Applications
A Fermat probable-prime test:
```
> powmod(2, 1000002, 1000003)
1
```
RSA with tiny primes: encrypt 42, then decrypt it:
```
> n = 61*53
n = 3233
> d = modinv(17, lcm(60, 52))
d = 413
> c = powmod(42, 17, n)
c = 2557
> powmod(c, d, n)
42
```

### See also
modinv, mod, order, discrete_log

## modinv

`modinv(a, n)` gives the inverse of *a* modulo *n*: the $x$ in $0, \dots, n - 1$ with $ax \equiv 1 \pmod n$.

### Details
- Found with the extended Euclidean algorithm. It exists exactly when $\gcd(a, n) = 1$.

### Examples
#### Basic examples
```
> modinv(3, 7)
5
> mod(3 modinv(3, 7), 7)
1
```
#### Possible issues
No inverse when *a* and *n* have a common factor:
```
> modinv(2, 4)
Error: modinv: 2 has no inverse modulo 4
```

### See also
gcdex, powmod, crt

## gcdex

`gcdex(a, b)` gives `[g, s, t]` where $g = \gcd(a, b)$ and $sa + tb = g$ (Bézout's identity).

### Details
- The extended Euclidean algorithm.

### Examples
#### Basic examples
```
> gcdex(240, 46)
[2, -9, 47]
```
#### Properties and relations
```
> r = gcdex(240, 46)
r = [2, -9, 47]
> 240 r[2] + 46 r[3]
2
```
#### Applications
Solve the Diophantine equation $12x + 42y = 6$:
```
> gcdex(12, 42)
[6, -3, 1]
```

### See also
gcd, modinv, crt

## crt

`crt(residues, moduli)` gives the smallest non-negative $x$ with $x \equiv r_i \pmod{m_i}$ for each pair.

### Details
- The moduli need not be coprime: the congruences are combined pairwise, and an error says when they are inconsistent. The solution is unique modulo the lcm of the moduli.

### Examples
#### Basic examples
```
> crt([2, 3, 2], [3, 5, 7])
23
```
#### Scope
Moduli that are not coprime:
```
> crt([1, 3], [4, 6])
9
```
#### Possible issues
Inconsistent congruences:
```
> crt([1, 2], [4, 6])
Error: crt: the congruences have no common solution
```
#### Applications
Sun Tzu's problem asks for a number leaving the remainders 2, 3, 2 when divided by 3, 5 and 7: it is 23, as `crt([2, 3, 2], [3, 5, 7])` gives. Check:
```
> mod(23, [3, 5, 7])
[2, 3, 2]
```

### See also
mod, modinv, gcdex

## order

`order(a, n)` gives the multiplicative order of *a* modulo *n*: the smallest $k > 0$ with $a^k \equiv 1 \pmod n$.

### Details
- *a* and *n* must be coprime. The order divides $\lambda(n)$ (see `carmichael`): it is found by removing prime factors from $\lambda(n)$ while the power stays 1.

### Examples
#### Basic examples
```
> order(2, 7)
3
> order(10, 7)
6
```
#### Applications
The period of the decimal expansion of $1/p$ is the order of 10 modulo $p$:
```
> order(10, 97)
96
```

### See also
primitive_root, carmichael, discrete_log

## primitive_root

`primitive_root(n)` gives the smallest primitive root modulo *n*: a generator of the multiplicative group, whose order is $\varphi(n)$.

### Details
- Primitive roots exist exactly for $n = 1, 2, 4, p^k, 2p^k$ with $p$ an odd prime.
- A candidate $g$ is a primitive root when $g^{\varphi(n)/q} \not\equiv 1$ for every prime $q$ dividing $\varphi(n)$.

### Examples
#### Basic examples
```
> primitive_root(23)
5
> primitive_root(2 * 3^5)
5
```
#### Properties and relations
Its powers run through every unit:
```
> sort(seq(powmod(5, k, 23), k, 1, 22))
[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22]
```
#### Possible issues
```
> primitive_root(8)
Error: primitive_root: 8 has no primitive root
```

### See also
order, discrete_log, totient

## discrete_log

`discrete_log(a, b, n)` gives the smallest $x \ge 0$ with $a^x \equiv b \pmod n$.

### Details
- Uses the baby-step giant-step algorithm, in about $\sqrt n$ time and memory. There is a size limit on *n*, beyond which the search would be too long.
- An error says when no solution exists.

### Examples
#### Basic examples
```
> discrete_log(3, 13, 17)
4
> powmod(3, 4, 17)
13
```
#### Scope
```
> discrete_log(5, 2, 10^9 + 7)
381838282
```

### See also
powmod, primitive_root, order

## sqrtmod

`sqrtmod(a, p)` gives the square roots of *a* modulo the prime *p*, in increasing order.

### Details
- The Tonelli–Shanks algorithm. There are two roots $\pm r$ when *a* is a nonzero quadratic residue, one for $a \equiv 0$, and none otherwise (an empty list).

### Examples
#### Basic examples
```
> sqrtmod(10, 13)
[6, 7]
> mod(6^2, 13)
10
```
#### Scope
Non-residues have no square root:
```
> sqrtmod(5, 13)
[]
```
Large primes:
```
> sqrtmod(2, 10^9 + 7)
[59713600, 940286407]
```

### See also
jacobi, powmod

## fibonacci

`fibonacci(n)` gives the Fibonacci number $F_n$, with $F_0 = 0$, $F_1 = 1$, $F_{n+1} = F_n + F_{n-1}$.

### Details
- Fast doubling: $F_{2k} = F_k(2F_{k+1} - F_k)$ and $F_{2k+1} = F_k^2 + F_{k+1}^2$, in $O(\log n)$ big-integer multiplications.
- Negative *n* follow $F_{-n} = (-1)^{n+1} F_n$.

### Examples
#### Basic examples
```
> fibonacci(100)
354224848179261915075
> map(fibonacci, range(0, 12))
[0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144]
```
#### Scope
Large indices:
```
> length(digits(fibonacci(10^5)))
20899
```
#### Properties and relations
Ratios of consecutive terms tend to the golden ratio:
```
> N(fibonacci(41)/fibonacci(40))
1.6180339887499
> N((1 + sqrt(5))/2)
1.6180339887499
```
Cassini's identity $F_{n-1}F_{n+1} - F_n^2 = (-1)^n$:
```
> fibonacci(29) fibonacci(31) - fibonacci(30)^2
1
```

### See also
lucas, nestlist

## lucas

`lucas(n)` gives the Lucas number $L_n$, with $L_0 = 2$, $L_1 = 1$ and the Fibonacci recurrence.

### Details
- $L_n = F_{n-1} + F_{n+1}$; computed with the Fibonacci numbers.

### Examples
#### Basic examples
```
> lucas(10)
123
> map(lucas, range(0, 10))
[2, 1, 3, 4, 7, 11, 18, 29, 47, 76, 123]
```
#### Properties and relations
$F_{2n} = F_n L_n$:
```
> fibonacci(40) - fibonacci(20) lucas(20)
0
```

### See also
fibonacci

## primorial

`primorial(n)` gives $n\#$, the product of the primes up to *n*.

### Examples
#### Basic examples
```
> primorial(10)
210
> primorial(30)
6469693230
```
#### Applications
Euclid's argument: $p\# + 1$ has a prime factor larger than $p$:
```
> factorint(primorial(13) + 1)
[[59, 1], [509, 1]]
```

### See also
primes, factorial

## digits

`digits(n)` gives the decimal digits of *n*, most significant first.

`digits(n, b)` gives the digits in base *b*.

### Details
- The sign of *n* is ignored; `digits(0)` is `[0]`.
- Large numbers are converted in chunks of several digits at a time.

### Examples
#### Basic examples
```
> digits(2^100)
[1, 2, 6, 7, 6, 5, 0, 6, 0, 0, 2, 2, 8, 2, 2, 9, 4, 0, 1, 4, 9, 6, 7, 0, 3, 2, 0, 5, 3, 7, 6]
```
#### Scope
Other bases:
```
> digits(255, 2)
[1, 1, 1, 1, 1, 1, 1, 1]
> digits(255, 16)
[15, 15]
```
#### Applications
The digit sum of $100!$:
```
> total(digits(100!))
648
```
The number of digits of a large number:
```
> length(digits(3^1000))
478
```

### See also
from_digits, to_base, fibonacci, factorial

## from_digits

`from_digits(ds)` gives the integer whose decimal digits are *ds*, most significant first.

`from_digits(ds, b)` uses base *b*.

### Details
- The value is $\sum_i d_i\, b^{k-1-i}$ for $k$ digits. The digits need not be less than *b*, and *b* may be symbolic: the result is then a polynomial in *b*.
- `from_digits(digits(n, b), b)` is $|n|$.

### Examples
#### Basic examples
```
> from_digits([1, 2, 3])
123
> from_digits([1, 0, 1, 1], 2)
11
```
#### Scope
A symbolic base gives a polynomial:
```
> from_digits([1, 2, 3], x)
x^2 + 2*x + 3
```
#### Applications
Reversing the digits of a number:
```
> from_digits(reverse(digits(2^20)))
6758401
```
The palindromes among the squares below 1000:
```
> select(n -> digits(n) == reverse(digits(n)), seq(k^2, k, 1, 31))
[1, 4, 9, 121, 484, 676]
```

### See also
digits, to_base, from_base

## to_base

`to_base(n, b)` gives the digits of the integer *n* in base *b*, as a string.

### Details
- The base is from 2 to 36; the digits beyond 9 are the letters a to z.
- A negative number starts with `-`.
- For the digits as a list of integers, in any base, use `digits`.

### Examples
#### Basic examples
```
> to_base(255, 16)
ff
> to_base(10, 2)
1010
```
#### Scope
```
> to_base(-35, 36)
-z
> to_base(2^64, 16)
10000000000000000
```
#### Properties and relations
`from_base` is the inverse:
```
> from_base(to_base(123456789, 7), 7)
123456789
```

### See also
from_base, digits

## from_base

`from_base(s, b)` gives the integer written as the string *s* in base *b*.

### Details
- The base is from 2 to 36. Letters stand for the digits beyond 9, in upper or lower case.
- A leading `-` makes the number negative. Underscores are ignored, so long numbers can be grouped.

### Examples
#### Basic examples
```
> from_base("ff", 16)
255
> from_base("1010", 2)
10
```
#### Scope
```
> from_base("DEAD_BEEF", 16)
3735928559
> from_base("-z", 36)
-35
```
#### Possible issues
Each character must be a digit of the base:
```
> from_base("129", 8)
Error: from_base: '9' is not a digit in base 8
```

### See also
to_base, from_digits

## continued_fraction

`continued_fraction(x)` gives the terms $[a_0, a_1, a_2, \ldots]$ of the continued fraction $x = a_0 + \cfrac{1}{a_1 + \cfrac{1}{a_2 + \cdots}}$.

`continued_fraction(x, n)` gives the first *n* terms.

### Details
- A rational number has a finite continued fraction, given in full. A float is taken as the decimal it shows, so `0.1` is $1/10$.
- For an irrational number such as $\sqrt 7$ or $\pi$, the first 20 terms are given by default, and at most 2000. They are computed from high-precision values at two precisions, so every term is correct.
- $a_0 = \lfloor x \rfloor$ may be negative or 0; the other terms are positive.
- `contfrac` is an alias.

### Examples
#### Basic examples
```
> continued_fraction(415/93)
[4, 2, 6, 7]
> continued_fraction(pi, 10)
[3, 7, 15, 1, 292, 1, 1, 1, 2, 1]
```
#### Scope
Quadratic irrationals have periodic continued fractions:
```
> continued_fraction(sqrt(7), 12)
[2, 1, 1, 1, 4, 1, 1, 1, 4, 1, 1, 1]
> continued_fraction((1 + sqrt(5))/2, 8)
[1, 1, 1, 1, 1, 1, 1, 1]
```
The continued fraction of $e$ has a pattern:
```
> continued_fraction(E, 15)
[2, 1, 2, 1, 1, 4, 1, 1, 6, 1, 1, 8, 1, 1, 10]
```
Negative numbers and floats:
```
> continued_fraction(-7/3)
[-3, 1, 2]
> continued_fraction(0.75)
[0, 1, 3]
```
#### Applications
The large term 292 in the continued fraction of $\pi$ is why $355/113$ is such a good approximation:
```
> N(355/113 - pi)
2.66764189404967e-7
```
#### Properties and relations
`from_continued_fraction` is the inverse for rationals:
```
> from_continued_fraction(continued_fraction(415/93))
415/93
```
The Euclidean algorithm computes the same quotients:
```
> [floor(415/93), floor(93/43), floor(43/7), floor(7/1)]
[4, 2, 6, 7]
```

### See also
convergents, from_continued_fraction, rationalize

## convergents

`convergents(x, n)` gives the first *n* convergents of *x*: the fractions obtained by cutting its continued fraction after each term.

`convergents([a0, a1, …])` gives the convergents of the continued fraction with those terms.

### Details
- The convergents $p_k/q_k$ come from $p_k = a_k p_{k-1} + p_{k-2}$ and $q_k = a_k q_{k-1} + q_{k-2}$.
- They are the best rational approximations of *x*: no fraction with a smaller denominator is closer.
- Without *n*, a rational has all its convergents and an irrational its first 20. The terms of the list may be symbolic.

### Examples
#### Basic examples
```
> convergents(pi, 5)
[3, 22/7, 333/106, 355/113, 103993/33102]
> convergents([1, 2, 2, 2])
[1, 3/2, 7/5, 17/12]
```
#### Scope
Symbolic terms:
```
> convergents([a, b, c])
[a, (a*b + 1)/b, (c*(a*b + 1) + a)/(b*c + 1)]
```
#### Applications
The convergents of $\sqrt 2$ give solutions of Pell's equation $p^2 - 2q^2 = \pm 1$:
```
> map(r -> numer(r)^2 - 2 denom(r)^2, convergents(sqrt(2), 8))
[-1, 1, -1, 1, -1, 1, -1, 1]
```
Ratios of consecutive Fibonacci numbers are the convergents of the golden ratio:
```
> convergents((1 + sqrt(5))/2, 8)
[1, 2, 3/2, 5/3, 8/5, 13/8, 21/13, 34/21]
```
#### Properties and relations
The error of each convergent is less than $1/q^2$:
```
> map(r -> N(abs(r - pi) denom(r)^2), convergents(pi, 5))
[0.141592653589793, 0.061959974100148, 0.935055734917114, 0.00340631193103036, 0.633219261856677]
```

### See also
continued_fraction, from_continued_fraction, rationalize

## from_continued_fraction

`from_continued_fraction([a0, a1, …, an])` gives the value $a_0 + \cfrac{1}{a_1 + \cfrac{1}{\ddots + \cfrac{1}{a_n}}}$.

### Details
- The terms may be any expressions. `from_contfrac` is an alias.

### Examples
#### Basic examples
```
> from_continued_fraction([4, 2, 6, 7])
415/93
> from_continued_fraction([1, 1, 1, 1, 1])
8/5
```
#### Scope
```
> from_continued_fraction([1, x])
1/x + 1
```
#### Applications
A periodic continued fraction converges to a quadratic irrational:
```
> N(from_continued_fraction(join([1], seq(2, k, 1, 30))) - sqrt(2))
0.0
```

### See also
continued_fraction, convergents

## rationalize

`rationalize(x)` gives the fraction that the float *x* stands for, such as $1/3$ for `0.333333333333333`.

`rationalize(x, dx)` gives the simplest rational number within *dx* of *x*.

### Details
- Without *dx*, a float becomes the simplest fraction that agrees with it to about 14 digits, if that fraction has a denominator of at most $10^6$; otherwise the float is left as it is. Exact numbers are unchanged.
- With *dx*, *x* can be any real number, exact or not. The simplest rational is the one with the smallest denominator; it is a convergent or a semiconvergent of *x*.
- Threads over lists.

### Examples
#### Basic examples
```
> rationalize(0.333333333333333)
1/3
> rationalize(pi, 1/100)
22/7
```
#### Scope
```
> rationalize([0.5, 0.125, 1.75])
[1/2, 1/8, 7/4]
> rationalize(sqrt(2), 10^-6)
1393/985
```
#### Applications
Recovering exact results from floating-point ones:
```
> rationalize(0.1 + 0.2)
3/10
> rationalize(nintegrate(x^2, x, 0, 1))
1/3
```
#### Possible issues
A float with no simple fraction stays a float:
```
> rationalize(N(pi))
3.14159265358979
```

### See also
continued_fraction, convergents, N

## isqrt

`isqrt(n)` gives the integer square root $\lfloor\sqrt n\rfloor$ of the non-negative integer *n*.

### Details
- Newton's method on integers, exact for any size.

### Examples
#### Basic examples
```
> isqrt(10^20 + 1)
10000000000
> isqrt(99)
9
```
#### Applications
The integer part of $\sqrt 2$ to 30 digits:
```
> isqrt(2 * 10^60)
1414213562373095048801688724209
```

### See also
iroot, issquare, sqrt

## iroot

`iroot(n, k)` gives the integer $k$-th root $\lfloor n^{1/k}\rfloor$.

### Examples
#### Basic examples
```
> iroot(10^30, 3)
10000000000
> iroot(1000, 4)
5
```

### See also
isqrt, root

## issquare

`issquare(n)` gives `true` if the integer *n* is a perfect square.

### Examples
#### Basic examples
```
> issquare(144)
true
> issquare(145)
false
```
#### Applications
The right triangles with integer sides and a leg of 20, with the other leg below 100:
```
> select(b -> issquare(b^2 + 20^2), range(100))
[15, 21, 48, 99]
```

### See also
isqrt, sqrtmod

## binomial

`binomial(n, k)` gives the binomial coefficient $\binom{n}{k} = \frac{n!}{k!\,(n-k)!}$.

### Details
- For integers; 0 when $k < 0$ or $k > n \ge 0$. The coefficient of $x^k$ in $(1 + x)^n$.

### Examples
#### Basic examples
```
> binomial(10, 3)
120
> binomial(100, 50)
100891344545564193334812497256
```
#### Applications
A row of Pascal's triangle:
```
> seq(binomial(8, k), k, 0, 8)
[1, 8, 28, 56, 70, 56, 28, 8, 1]
```
#### Properties and relations
```
> coeff((1 + x)^8, x, 3)
56
```

### See also
factorial, coeff, expand

## factorial

`factorial(n)` gives $n!$, also written `n!`. For a non-integer, it gives $\Gamma(n + 1)$.

### Details
- Exact for integers up to 5000; `(-1)!` is complex infinity. Half-integers give exact values through $\Gamma(n + 1)$, such as $(1/2)! = \sqrt{\pi}/2$; floats give the gamma function numerically; other values stay unevaluated.

### Examples
#### Basic examples
```
> factorial(20)
2432902008176640000
> 5!
120
```
#### Scope
Non-integers:
```
> factorial(1/2)
sqrt(pi)/2
> factorial(2.5)
3.32335097044784
```
#### Applications
Trailing zeros of $1000!$ (Legendre's formula):
```
> sum(floor(1000/5^k), k, 1, 5)
249
```

### See also
binomial, gamma, primorial
