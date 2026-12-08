# Primes and cryptography

Integers have arbitrary size here, which makes the notebook a good place for number theory: primes, modular arithmetic, and the public-key cryptography that is built on them.

## Primes

```cas
primes(100)
factorint(2^32 + 1)
```

Fermat conjectured that $2^{2^n} + 1$ is always prime; Euler found the factor 641 of $2^{32} + 1$ in 1732.

**Mersenne primes** $2^p - 1$ are the largest primes known. $p$ must be prime, but that is not enough: $2^{11} - 1 = 2047 = 23 \cdot 89$.

```cas
select(p -> isprime(2^p - 1), primes(130))
factorint(2^11 - 1)
```

### How many primes?

There are infinitely many primes (Euclid). The **prime number theorem** says that the number of primes up to $x$, $\pi(x)$, is about $\frac{x}{\log x}$, and better, about the logarithmic integral $\operatorname{li}(x) = \int_2^x \frac{dt}{\log t}$:

```cas
table = map(n -> [n, primepi(n), N(n/log(n)), nintegrate(1/log(t), t, 2, n)], [10^3, 10^6, 10^9])
```

The relative error of $\operatorname{li}(x)$ is tiny: $\pi(10^9) = 50847534$ against $50849234$. The difference $\pi(x) - \frac{x}{\log x}$ grows, though slowly:

```cas
listplot(seq([n, primepi(n) - n/log(n)], n, 100, 20000, 100))
```

### Gaps and twins

The gaps between consecutive primes grow on average like $\log p$, but irregularly:

```cas
gaps = map(k -> prime(k + 1) - prime(k), range(2000));
listplot(gaps)
max(gaps)
```

**Twin primes** differ by 2. Whether there are infinitely many is one of the oldest open problems.

```cas
select(p -> isprime(p + 2), primes(300))
```

**Goldbach's conjecture**: every even number greater than 2 is a sum of two primes. The number of ways grows with $n$:

```cas
goldbach(n) = length(select(p -> isprime(n - p), primes(n/2)))
listplot(seq([n, goldbach(n)], n, 4, 2000, 2))
```

## Modular arithmetic

`mod(a, n)` is the remainder of $a$ divided by $n$. Arithmetic modulo $n$ wraps around, like a clock.

```cas
mod(17 * 23, 12)
powmod(3, 1000, 7)
modinv(3, 7)
```

The **Chinese remainder theorem**: a number is determined, modulo $3 \cdot 5 \cdot 7 = 105$, by its remainders modulo 3, 5 and 7. Which number leaves remainders 2, 3 and 2? (Sunzi, 3rd century)

```cas
crt([2, 3, 2], [3, 5, 7])
```

### Fermat's little theorem

If $p$ is prime and $p \nmid a$, then $a^{p-1} \equiv 1 \pmod p$. So if $a^{n-1} \not\equiv 1 \pmod n$, $n$ is certainly not prime, without finding any factor:

```cas
M = 2^67 - 1
powmod(3, M - 1, M)
```

Cole showed in 1903 that this number factors, after "three years of Sundays":

```cas
factorint(M)
```

The converse fails. Composite numbers that pass the test for the base 2 are rare, but exist:

```cas
select(n -> powmod(2, n - 1, n) == 1 and not isprime(n), range(3, 3000))
```

561 is a **Carmichael number**: it passes the test for every base coprime to it. `isprime` uses stronger tests (Miller–Rabin and Lucas), which no known composite passes.

```cas
select(a -> gcd(a, 561) == 1 and powmod(a, 560, 561) != 1, range(2, 560))
```

### Euler's theorem

More generally $a^{\varphi(n)} \equiv 1 \pmod n$ when $\gcd(a, n) = 1$, where $\varphi(n)$, Euler's totient, counts the integers from 1 to $n$ coprime to $n$:

```cas
totient(36)
length(select(k -> gcd(k, 36) == 1, range(36)))
powmod(5, totient(36), 36)
```

## RSA

RSA (Rivest, Shamir and Adleman, 1977) rests on Euler's theorem and on the difficulty of factoring. Alice picks two large primes $p$ and $q$ and publishes $n = pq$ and an exponent $e$ (`pub` below, as `e` is the constant $e$). Only she can compute $d = e^{-1} \bmod \varphi(n)$, because that needs $\varphi(n) = (p - 1)(q - 1)$, that is, the factors of $n$.

```cas
p = nextprime(10^30)
q = nextprime(3 * 10^31)
n = p q
pub = 65537
d = modinv(pub, (p - 1)(q - 1))
```

A message is a number smaller than $n$: here the letters of HELLO, numbered from A = 1, as the digits of a number in base 100.

```cas
message = fold((acc, c) -> 100 acc + c, [8, 5, 12, 12, 15], 0)
```

Bob encrypts with the public key $(n, e)$: $c = m^e \bmod n$.

```cas
cipher = powmod(message, pub, n)
```

Alice decrypts with her private key $d$: $c^d \equiv m^{ed} \equiv m \pmod n$, by Euler's theorem, since $ed \equiv 1 \pmod{\varphi(n)}$.

```cas
decrypted = powmod(cipher, d, n)
digits(decrypted, 100)
```

Real keys use primes of about 300 digits each, too large for any known factoring method. A small key, however, is broken at once:

```cas
factorint(nextprime(10^9) * nextprime(2 * 10^9))
```

## Diffie–Hellman key exchange

Alice and Bob agree on a prime $p$ and a **primitive root** $g$: its powers run through every nonzero residue modulo $p$.

```cas
pr = 1000003
g = primitive_root(pr)
```

Alice keeps a secret $a$ and sends $g^a$; Bob keeps $b$ and sends $g^b$. Each can compute $g^{ab}$, but someone who sees only $g^a$ and $g^b$ cannot, unless they can compute discrete logarithms.

```cas
a = 271828
b = 314159
A = powmod(g, a, pr)
B = powmod(g, b, pr)
[powmod(B, a, pr), powmod(A, b, pr)]
```

For a modulus this small the discrete logarithm is easy, which recovers Alice's secret (up to a multiple of $p - 1$):

```cas
discrete_log(g, A, pr)
```
