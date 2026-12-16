// Reference documentation for every builtin function and constant. It feeds
// completion, signature help, the notebook's help panel and help(name).
//
// Each line is `signature | description | example | aliases`; `# Group`
// starts a group. Parameters are `name: type`; a name ending in `?` is
// optional and `...` repeats the parameter before it. The types are
// explained in `type_source` below.

///|
let doc_source : String =
  #|# Algebra
  #|expand(e: expr) | Multiply out products and powers. | expand((x + 1)^5) |
  #|factor(e: expr) | Factor a polynomial or rational function over the rationals (also multivariate). | factor(x^4 - 1) |
  #|simplify(e: expr) | Try several rewritings and keep the simplest result. | simplify(sin(x)^2 + cos(x)^2) |
  #|cancel(e: expr) | Cancel common factors of a rational function. | cancel((x^2 - 1)/(x - 1)) |
  #|together(e: expr) | Combine a sum over a common denominator. | together(1/x + 1/y) |
  #|apart(e: expr, x?: symbol) | Partial fraction decomposition in x. | apart(1/(x^2 - 1), x) |
  #|sqf(p: poly) | Square-free factorization. | sqf((x - 1)^2 (x + 2)) |
  #|trigsimp(e: expr) | Simplify trigonometric expressions. | trigsimp(sin(x)^4 - cos(x)^4) |
  #|expand_trig(e: expr) | Expand sums and multiples inside trigonometric functions. | expand_trig(sin(2x)) | trigexpand
  #|expand_log(e: expr) | Split logarithms of products and powers. | expand_log(log(x^2 y)) | logexpand
  #|logcombine(e: expr) | Merge sums of logarithms into one. | logcombine(log(x) + log(y)) |
  #|powsimp(e: expr) | Combine powers with the same base. | powsimp(x^a x^b) |
  #|trig_to_exp(e: expr) | Rewrite trigonometric functions with complex exponentials. | trig_to_exp(cos(x)) | exponentialize
  #|exp_to_trig(e: expr) | Rewrite complex exponentials with sin and cos (symbols taken as real). | exp_to_trig(exp(I x)) |
  #|numer(e: expr) | Numerator of a fraction. | numer((x + 1)/x) |
  #|denom(e: expr) | Denominator of a fraction. | denom((x + 1)/x) |
  #|subs(e: expr, x: symbol | equation | list, value?: expr) | Substitute a value for x; also subs(e, x = v) or a list of equations. | subs(x^2 + y, x = 2) | substitute
  #|# Polynomials
  #|gcd(a: poly, b: poly, ...) | Greatest common divisor of numbers or polynomials. | gcd(x^2 - 1, x^2 + 2x + 1) |
  #|lcm(a: poly, b: poly, ...) | Least common multiple of numbers or polynomials. | lcm(4, 6, 10) |
  #|degree(p: poly, x?: symbol) | Degree in a variable. | degree(x^3 + x, x) |
  #|coeffs(p: poly, x?: symbol) | Coefficients, lowest degree first. | coeffs(3x^2 + 2x + 1, x) |
  #|coeff(p: poly, x: symbol, n: integer) | Coefficient of x^n. | coeff((x + 1)^4, x, 2) |
  #|divide(p: poly, q: poly, x?: symbol) | Quotient and remainder [q, r] of polynomial division. | divide(x^3 + 1, x + 1, x) |
  #|quo(p: poly, q: poly, x?: symbol) | Quotient of polynomial division. | quo(x^3 + 1, x - 1, x) |
  #|rem(p: poly, q: poly, x?: symbol) | Remainder of polynomial division. | rem(x^3 + 1, x - 1, x) |
  #|resultant(p: poly, q: poly, x?: symbol) | Resultant of two polynomials. | resultant(x^2 - 2, x - y, x) |
  #|discriminant(p: poly, x?: symbol) | Discriminant of a polynomial. | discriminant(a x^2 + b x + c, x) | disc
  #|roots(p: poly, x?: symbol) | All complex roots of a polynomial, numerically. | roots(x^5 - x - 1) | nroots
  #|# Calculus
  #|diff(f: expr, x: symbol, n?: integer | symbol) | Derivative; n-th derivative, or with respect to several variables in turn. | diff(sin(x) x^2, x) | D, derivative
  #|integrate(f: expr, x: symbol, a?: expr, b?: expr) | Indefinite integral, or definite from a to b. | integrate(x e^x, x) | int, integral
  #|nintegrate(f: expr, x: symbol, a: number, b: number) | Numerical integral (tanh-sinh and adaptive Gauss–Kronrod quadrature). | nintegrate(sin(x)/x, x, 0, 10) | NIntegrate, quad
  #|limit(f: expr, x: symbol, a: expr, dir?: "+" | "-") | Limit as x tends to a; dir "+" or "-" for a one-sided limit. | limit(sin(x)/x, x, 0) | lim
  #|series(f: expr, x: symbol, a?: expr, n?: integer) | Taylor or Laurent series around a, up to order n. | series(exp(x), x, 0, 6) | taylor
  #|sum(e: expr, k: symbol, a: expr, b: expr) | Sum over k from a to b; symbolic bounds and oo allowed. sum(xs) adds the elements of a list. | sum(k^2, k, 1, n) |
  #|product(e: expr, k: symbol, a: expr, b: expr) | Product over k from a to b; product(xs) multiplies the elements of a list. | product(k, k, 1, 10) |
  #|# Equations
  #|solve(eq: equation | list, x?: symbol | list) | Exact solutions; a list of equations and variables for systems. | solve(x^2 - 3x + 2 = 0, x) |
  #|nsolve(eq: equation, x: symbol, x0?: number | list, maxiter?: integer) | Numerical root: damped Newton from x0 (default 1), or in a bracket [a, b] where the sign changes; at most maxiter steps (default 100). | nsolve(x^x = 1998, x, 2) | findroot
  #|lhs(eq: equation) | Left-hand side of an equation. | lhs(x + 1 = 3) |
  #|rhs(eq: equation) | Right-hand side of an equation. | rhs(x + 1 = 3) |
  #|# Linear algebra
  #|det(M: matrix) | Determinant. | det([[a, b], [c, d]]) | determinant
  #|inv(M: matrix) | Inverse matrix. | inv([[1, 2], [3, 4]]) | inverse
  #|transpose(M: matrix) | Transpose (also M'). | transpose([[1, 2], [3, 4]]) |
  #|rref(M: matrix) | Reduced row echelon form. | rref([[1, 2, 3], [4, 5, 6]]) |
  #|rank(M: matrix) | Rank. | rank([[1, 2], [2, 4]]) |
  #|trace(M: matrix) | Sum of the diagonal. | trace([[1, 2], [3, 4]]) | tr
  #|nullspace(M: matrix) | Basis of the null space. | nullspace([[1, 2], [2, 4]]) | kernel
  #|columnspace(M: matrix) | Basis of the column space. | columnspace([[1, 2], [2, 4]]) | colspace
  #|rowspace(M: matrix) | Basis of the row space. | rowspace([[1, 2], [2, 4]]) |
  #|charpoly(M: matrix, x?: symbol) | Characteristic polynomial det(x I - M). | charpoly([[1, 2], [3, 4]], t) |
  #|minpoly(M: matrix, x?: symbol) | Minimal polynomial. | minpoly([[2, 0], [0, 2]], x) | minimal_polynomial
  #|eigenvals(M: matrix) | Eigenvalues, repeated by multiplicity. | eigenvals([[2, 1], [1, 2]]) | eigenvalues
  #|eigenvects(M: matrix) | [value, multiplicity, basis] for each eigenvalue. | eigenvects([[2, 1], [1, 2]]) | eigenvectors
  #|neigenvals(M: matrix) | Eigenvalues, numerically. | neigenvals([[1, 2, 3], [4, 5, 6], [7, 8, 10]]) | neigenvalues
  #|singular_values(M: matrix) | Singular values, largest first. | singular_values([[3, 0], [0, 4]]) | svals
  #|linsolve(A: matrix, b: vector) | Solve A x = b; free parameters t1, t2, … when the solution is not unique. | linsolve([[1, 2], [2, 4]], [3, 6]) |
  #|lstsq(A: matrix, b: vector) | Least-squares solution of an overdetermined system. | lstsq([[1, 0], [1, 1], [1, 2]], [1, 2, 4]) | least_squares
  #|pinv(M: matrix) | Moore–Penrose pseudo-inverse. | pinv([[1, 2], [2, 4]]) | pseudoinverse
  #|expm(M: matrix, t?: expr) | Matrix exponential exp(t M). | expm([[0, -1], [1, 0]], t) | matrix_exp
  #|matfun(M: matrix, f: function) | Apply a function to a matrix, e.g. x -> sqrt(x). | matfun([[4, 0], [0, 9]], x -> sqrt(x)) | matrix_function
  #|identity(n: integer) | n×n identity matrix. | identity(3) | eye
  #|zeros(m: integer, n?: integer) | Matrix of zeros (square if n is omitted). | zeros(2, 3) |
  #|ones(m: integer, n?: integer) | Matrix of ones (square if n is omitted). | ones(2) |
  #|diag(v: vector | matrix) | Diagonal matrix from a list, or the diagonal of a square matrix. | diag([1, 2, 3]) |
  #|matrix(m: integer, n: integer, f: function) | m×n matrix with entries f(i, j). | matrix(3, 3, (i, j) -> 1/(i + j - 1)) |
  #|row(M: matrix, i: integer) | Row i (from 1). | row([[1, 2], [3, 4]], 2) |
  #|col(M: matrix, j: integer) | Column j (from 1). | col([[1, 2], [3, 4]], 1) | column
  #|hstack(A: matrix, B: matrix, ...) | Join matrices side by side. | hstack([[1], [2]], [[3], [4]]) |
  #|vstack(A: matrix, B: matrix, ...) | Stack matrices on top of each other. | vstack([[1, 2]], [[3, 4]]) |
  #|minor(M: matrix, i: integer, j: integer) | Determinant without row i and column j. | minor([[1, 2], [3, 4]], 1, 1) |
  #|cofactor(M: matrix, i: integer, j: integer) | Signed minor (-1)^(i+j) minor(M, i, j). | cofactor([[1, 2], [3, 4]], 1, 2) |
  #|adjugate(M: matrix) | Adjugate (transpose of the cofactor matrix). | adjugate([[1, 2], [3, 4]]) | adj
  #|issymmetric(M: matrix) | Whether M equals its transpose. | issymmetric([[1, 2], [2, 1]]) | is_symmetric
  #|dot(u: vector, v: vector) | Dot product. | dot([1, 2, 3], [4, 5, 6]) |
  #|cross(u: vector, v: vector) | Cross product of 3-vectors. | cross([1, 0, 0], [0, 1, 0]) |
  #|outer(u: vector, v: vector) | Outer product u v'. | outer([1, 2], [3, 4]) |
  #|kron(A: matrix, B: matrix) | Kronecker product. | kron([[1, 2], [3, 4]], [[0, 1], [1, 0]]) | kronecker
  #|norm(v: vector | matrix, p?: number) | Euclidean norm, p-norm, or max norm for p = oo; Frobenius norm of a matrix. | norm([3, 4]) |
  #|projection(u: vector, v: vector) | Projection of u onto v. | projection([1, 1], [1, 0]) | project
  #|angle(u: vector, v: vector) | Angle between two vectors; angle(z) is the argument of a complex number. | angle([1, 0], [1, 1]) |
  #|# Matrix decompositions
  #|lu(M: matrix) | LU decomposition with pivoting: [P, L, U] with P M = L U. | lu([[1, 2], [3, 4]]) |
  #|qr(M: matrix) | QR decomposition: [Q, R] with orthonormal columns in Q. | qr([[1, 1], [1, 0]]) |
  #|cholesky(M: matrix) | Lower-triangular L with L L' = M, for positive definite M. | cholesky([[4, 2], [2, 3]]) |
  #|diagonalize(M: matrix) | [P, D] with M = P D P^(-1). | diagonalize([[2, 1], [1, 2]]) |
  #|jordan(M: matrix) | Jordan normal form. | jordan([[1, 1], [0, 1]]) | jordan_form
  #|gram_schmidt(vs: list of vectors) | Orthonormalize a list of vectors. | gram_schmidt([[1, 1, 0], [1, 0, 1]]) | orthonormalize, orthogonalize
  #|# Number theory
  #|isprime(n: integer) | Primality test (deterministic below 3.3·10^24). | isprime(2^61 - 1) | is_prime
  #|nextprime(n: integer) | Smallest prime greater than n. | nextprime(1000) |
  #|prevprime(n: integer) | Largest prime less than n. | prevprime(100) |
  #|prime(n: integer) | The n-th prime (n ≤ 2·10^9). | prime(10^6) | nthprime
  #|primepi(n: integer) | Number of primes up to n (n ≤ 10^11). | primepi(10^9) | prime_pi
  #|primes(a: integer, b?: integer) | Primes up to a, or between a and b. | primes(50, 100) |
  #|factorint(n: integer) | Prime factorization as [prime, exponent] pairs. | factorint(360) |
  #|primefactors(n: integer) | Distinct prime factors. | primefactors(360) |
  #|divisors(n: integer) | All positive divisors. | divisors(60) |
  #|numdivisors(n: integer) | Number of divisors. | numdivisors(60) | tau
  #|sigma(n: integer, k?: integer) | Sum of the k-th powers of the divisors (k = 1 by default). | sigma(28) | divisor_sigma
  #|totient(n: integer) | Euler's φ: integers up to n coprime to n. | totient(36) | phi, eulerphi
  #|carmichael(n: integer) | Carmichael's λ: exponent of the multiplicative group mod n. | carmichael(561) |
  #|mobius(n: integer) | Möbius function μ(n). | mobius(30) | moebius
  #|jacobi(a: integer, n: integer) | Jacobi symbol (a/n); the Legendre symbol when n is prime. | jacobi(2, 7) | legendre
  #|mod(a: integer, n: integer) | Remainder of a modulo n, between 0 and n - 1. | mod(-7, 3) |
  #|powmod(b: integer, e: integer, n: integer) | b^e modulo n. | powmod(2, 100, 101) |
  #|modinv(a: integer, n: integer) | Inverse of a modulo n. | modinv(3, 7) | invmod
  #|gcdex(a: integer, b: integer) | [g, s, t] with s a + t b = g = gcd(a, b). | gcdex(240, 46) | xgcd, egcd
  #|crt(residues: list of integers, moduli: list of integers) | Chinese remainder theorem (moduli need not be coprime). | crt([2, 3, 2], [3, 5, 7]) | chinese
  #|order(a: integer, n: integer) | Multiplicative order of a modulo n. | order(2, 7) | multiplicative_order, ordermod
  #|primitive_root(n: integer) | Smallest primitive root modulo n. | primitive_root(23) | primroot
  #|discrete_log(a: integer, b: integer, n: integer) | x with a^x ≡ b (mod n). | discrete_log(3, 13, 17) | dlog
  #|sqrtmod(a: integer, n: integer) | Square roots of a modulo n. | sqrtmod(10, 13) | sqrt_mod
  #|fibonacci(n: integer) | n-th Fibonacci number. | fibonacci(100) | fib
  #|lucas(n: integer) | n-th Lucas number. | lucas(10) |
  #|primorial(n: integer) | Product of the primes up to n. | primorial(10) |
  #|digits(n: integer, b?: integer) | Digits of n in base b (10 by default), most significant first. | digits(2^100) |
  #|from_digits(ds: list, b?: expr) | The number with digits ds in base b (10 by default). | from_digits([1, 0, 1], 2) |
  #|to_base(n: integer, b: integer) | The digits of n in base b (2 to 36), as a string. | to_base(255, 16) |
  #|from_base(s: string, b: integer) | The integer written s in base b (2 to 36). | from_base("ff", 16) |
  #|continued_fraction(x: number, n?: integer) | Continued fraction of x: all terms for a rational, n (20 by default) for an irrational. | continued_fraction(sqrt(7), 12) | contfrac
  #|convergents(x: number or list, n?: integer) | The convergents of x, or of the continued fraction with the given terms. | convergents(pi, 5) |
  #|from_continued_fraction(terms: list) | The value of a continued fraction. | from_continued_fraction([4, 2, 6, 7]) | from_contfrac
  #|rationalize(x: number, dx?: number) | The simplest rational within dx of x; without dx, the fraction a float stands for. | rationalize(pi, 1/100) |
  #|isqrt(n: integer) | Integer square root ⌊√n⌋. | isqrt(10^20 + 1) |
  #|iroot(n: integer, k: integer) | Integer k-th root ⌊n^(1/k)⌋. | iroot(10^30, 3) |
  #|issquare(n: integer) | Whether n is a perfect square. | issquare(144) |
  #|binomial(n: integer, k: integer) | Binomial coefficient. | binomial(10, 3) |
  #|factorial(n: number) | n!, also written n!; Γ(n + 1) for non-integers. | factorial(20) |
  #|# Complex analysis
  #|re(z: complex) | Real part of a number. | re((1 + 2I)^2) |
  #|im(z: complex) | Imaginary part of a number. | im((1 + 2I)^2) |
  #|conjugate(z: complex) | Complex conjugate of a number. | conjugate(2 - 3I) | conj
  #|abs(z: complex) | Absolute value or modulus. | abs(3 + 4I) |
  #|arg(z: complex) | Argument (principal value, in (-π, π]). | arg(-1 + I) |
  #|polar(z: complex) | Modulus and argument [r, θ]. | polar(1 + I) |
  #|from_polar(r: number, θ: number) | The complex number r e^(iθ) as a + b I. | from_polar(2, pi/3) | cis
  #|expand_complex(e: expr) | Split into real and imaginary parts (symbols taken as real). | expand_complex(exp(x + I y)) | rectform, rect
  #|residue(f: expr, z: symbol, z0: complex) | Residue of f at z = z0. | residue(1/(z^2 + 1), z, I) |
  #|poles(f: expr, z: symbol, c?: complex, r?: number) | Poles and their orders, optionally inside |z - c| < r. | poles(1/(z^2 (z - 1)), z) | singularities
  #|residues(f: expr, z: symbol, c?: complex, r?: number) | [pole, residue] pairs, optionally inside |z - c| < r. | residues(tan(z), z, 0, 2) |
  #|contour_integral(f: expr, z: symbol, c: complex, r: number) | ∮ f dz counterclockwise around |z - c| = r, by the residue theorem. | contour_integral(1/sin(z), z, 0, 4) | contour
  #|laurent(f: expr, z: symbol, z0: complex, n?: integer) | Laurent series around z0, up to order n. | laurent(exp(z)/z^2, z, 0, 3) |
  #|is_analytic(f: expr, z?: symbol) | Whether f satisfies the Cauchy–Riemann equations everywhere. | is_analytic(z^2 + exp(z), z) | analytic, holomorphic
  #|cauchy_riemann(u: expr, v: expr, x: symbol, y: symbol) | Whether u + i v satisfies the Cauchy–Riemann equations. | cauchy_riemann(x^2 - y^2, 2x y, x, y) |
  #|harmonic_conjugate(u: expr, x: symbol, y: symbol) | v such that u + i v is analytic. | harmonic_conjugate(x^2 - y^2, x, y) |
  #|# Elementary functions
  #|sqrt(x: expr) | Square root (principal value). | sqrt(8) |
  #|root(x: expr, n: integer) | n-th root x^(1/n). | root(27, 3) |
  #|exp(x: expr) | Exponential e^x. | exp(I pi) |
  #|log(x: expr, b?: expr) | Natural logarithm, or logarithm in base b. | log(8, 2) |
  #|ln(x: expr) | Natural logarithm. | ln(E^2) |
  #|sin(x: expr) | Sine. | sin(pi/6) |
  #|cos(x: expr) | Cosine. | cos(pi/4) |
  #|tan(x: expr) | Tangent. | tan(pi/3) |
  #|cot(x: expr) | Cotangent. | cot(pi/4) |
  #|sec(x: expr) | Secant. | sec(0) |
  #|csc(x: expr) | Cosecant. | csc(pi/2) |
  #|asin(x: expr) | Inverse sine. | asin(1/2) |
  #|acos(x: expr) | Inverse cosine. | acos(0) |
  #|atan(x: expr) | Inverse tangent. | atan(1) |
  #|atan2(y: expr, x: expr) | Angle of the point (x, y). | atan2(1, -1) |
  #|sinh(x: expr) | Hyperbolic sine. | sinh(0) |
  #|cosh(x: expr) | Hyperbolic cosine. | cosh(0) |
  #|tanh(x: expr) | Hyperbolic tangent. | tanh(0) |
  #|asinh(x: expr) | Inverse hyperbolic sine. | asinh(0) |
  #|acosh(x: expr) | Inverse hyperbolic cosine. | acosh(1) |
  #|atanh(x: expr) | Inverse hyperbolic tangent. | atanh(0) |
  #|floor(x: expr) | Largest integer ≤ x, as an exact integer (also for floats). | floor(2.7) |
  #|ceil(x: expr) | Smallest integer ≥ x, as an exact integer. | ceil(7/2) |
  #|round(x: expr) | Nearest integer, halves away from zero, as an exact integer. | round(2.5) |
  #|trunc(x: expr) | Integer part, toward zero, as an exact integer. | trunc(-2.7) |
  #|sign(x: expr) | Sign: -1, 0 or 1. | sign(-5) |
  #|gamma(x: expr) | Gamma function. | gamma(1/2) |
  #|erf(x: expr) | Error function. | N(erf(1)) |
  #|# Numbers
  #|N(e: expr, digits?: integer) | Numeric value: an IEEE double, or with digits, that many correct significant digits. | N(pi, 30) | evalf, float, numeric
  #|max(x: number | list, ...) | Largest of numbers, or of a list. | max(3, 7, 5) |
  #|min(x: number | list, ...) | Smallest of numbers, or of a list. | min([3, 7, 5]) |
  #|# Random numbers
  #|random(a?: number, b?: number, n?: integer | list) | A pseudo-random float uniform in [0, 1), or in [a, b); n of them, or an array of the given dimensions. random(d, n) draws from a distribution. | random(0, 1, 5) |
  #|randint(a: integer, b: integer, n?: integer | list) | A pseudo-random integer from a to b inclusive; n of them, or an array of the given dimensions. | randint(1, 6, 10) | random_integer
  #|seed(n: integer) | Restart the random numbers from the seed n, to make them reproducible. | seed(42) | seed_random
  #|shuffle(xs: list) | The elements of xs in a random order. | shuffle(range(10)) |
  #|# Lists
  #|seq(e: expr, k: symbol, a: number, b: number, step?: number) | List of e for k from a to b. | seq(k^2, k, 1, 10) | table
  #|range(a: number, b?: number, step?: number) | Integers from 1 to a, or from a to b. | range(1, 10, 2) |
  #|map(f: function, xs: list) | Apply a function to each element. | map(t -> t^2, [1, 2, 3]) |
  #|select(f: function, xs: list) | Keep the elements where f is true. | select(t -> t > 2, [1, 2, 3, 4]) | filter
  #|fold(f: function, xs: list, init?: expr) | Combine the elements from the left: f(f(init, x1), x2)… Without init, start from the first element. | fold((a, b) -> a*b, range(1, 10)) | reduce
  #|foldlist(f: function, xs: list, init?: expr) | The successive results of fold, starting with init. | foldlist((a, b) -> a + b, [1, 2, 3, 4]) | scan
  #|length(xs: list) | Number of elements. | length([1, 2, 3]) | len, size
  #|first(xs: list) | First element. | first([1, 2, 3]) |
  #|last(xs: list) | Last element. | last([1, 2, 3]) |
  #|rest(xs: list) | All but the first element. | rest([1, 2, 3]) |
  #|reverse(xs: list) | Elements in reverse order. | reverse([1, 2, 3]) |
  #|sort(xs: list) | Elements in increasing order. | sort([3, 1, 2]) |
  #|flatten(xs: list) | Remove nesting. | flatten([[1, 2], [3, [4]]]) |
  #|join(a: list, b: list, ...) | Concatenate lists. | join([1, 2], [3]) | concat
  #|total(xs: list) | Sum of the elements. | total([1, 2, 3]) |
  #|take(xs: list, n: integer) | The first n elements; the last -n when n is negative. Also xs[a..b] for a slice. | take(range(10), 3) |
  #|drop(xs: list, n: integer) | All but the first n elements; all but the last -n when n is negative. | drop(range(10), 3) |
  #|zip(a: list, b: list, ...) | Lists of corresponding elements [[a1, b1], [a2, b2], …], as long as the shortest list. | zip([1, 2, 3], [x, y, z]) |
  #|count(xs: list, x: expr | function) | Number of elements equal to x, or for which the function x is true. | count(range(100), isprime) |
  #|position(xs: list, x: expr | function) | Positions of the elements equal to x, or for which the function x is true. | position([a, b, a], a) | positions
  #|unique(xs: list) | The elements without repetitions, in the order they first appear. | unique([3, 1, 3, 2, 1]) | deduplicate
  #|tally(xs: list) | Each distinct element with the number of times it occurs. | tally([a, b, a, c, a]) | counts
  #|any(f?: function, xs: list) | True when f is true for some element; any(xs) when some element is true. | any(isprime, [4, 6, 7]) |
  #|all(f?: function, xs: list) | True when f is true for every element; all(xs) when every element is true. | all(t -> t > 0, [1, 2, 3]) |
  #|append(xs: list, x: expr) | Add x at the end of the list in the variable xs, and give the new list. | xs = [1, 2]; append(xs, 3) |
  #|appended(xs: list, x: expr) | A new list: xs with x added at the end; xs itself is unchanged. | appended([1, 2], 3) |
  #|replace_at(xs: list, k: integer, x: expr) | xs with its k-th element replaced by x; xs[k] = x in a program. | replace_at([1, 2, 3], 2, x) |
  #|enumerate(xs: list) | The elements with their positions: [[1, x1], [2, x2], …]. | enumerate([a, b, c]) |
  #|takewhile(p: function, xs: list) | The elements from the start for which p is true, up to the first for which it is false; lazy on an iterator. | takewhile(x -> x < 3, [1, 2, 3, 1]) |
  #|list(it: iterator) | The list of the values an iterator gives. | list(1..5) |
  #|prepend(xs: list, x: expr) | Add x at the start of the list in the variable xs, and give the new list. | xs = [1, 2]; prepend(xs, 0) |
  #|prepended(xs: list, x: expr) | A new list: xs with x added at the start; xs itself is unchanged. | prepended([1, 2], 0) |
  #|partition(xs: list, n: integer, step?: integer) | Consecutive pieces of n elements; with a step, overlapping windows. | partition(range(7), 3) | chunks
  #|sortby(xs: list, f: function) | The elements sorted by the values of f. | sortby([-3, 1, -2], abs) | sort_by
  #|argmax(xs: list) | Position of the largest element. | argmax([3, 9, 2]) |
  #|argmin(xs: list) | Position of the smallest element. | argmin([3, 9, 2]) |
  #|differences(xs: list) | Differences of consecutive elements. | differences([1, 4, 9, 16]) | diffs
  #|accumulate(xs: list) | Running sums. | accumulate(range(5)) | cumsum
  #|rotate(xs: list, k?: integer) | Rotate the elements k places to the left (1 by default). | rotate(range(5), 2) |
  #|groupby(xs: list, f: function) | Group the elements by the value of f: [[key, elements], …]. | groupby(range(10), t -> mod(t, 3)) | gather
  #|# Combinatorics
  #|permutations(xs: list, k?: integer) | All orderings of the elements of xs; with k, of k of them. | permutations([a, b, c]) |
  #|combinations(xs: list, k: integer) | All choices of k elements of xs, keeping their order. | combinations(range(5), 3) |
  #|subsets(xs: list) | All subsets of xs, by size: the power set. | subsets([a, b, c]) | powerset
  #|tuples(xs: list, k?: integer) | All k-tuples of elements of xs; tuples([l1, l2, …]) takes one element from each list. | tuples([0, 1], 3) |
  #|cartesian(a: list, b: list, ...) | Cartesian product: all lists [x, y, …] with x from a, y from b, … | cartesian([a, b], [1, 2]) |
  #|stirling1(n: integer, k: integer) | Signed Stirling number of the first kind s(n, k); |s(n, k)| counts permutations of n with k cycles. | stirling1(5, 2) |
  #|stirling2(n: integer, k: integer) | Stirling number of the second kind S(n, k): partitions of n elements into k blocks. | stirling2(10, 3) |
  #|bell(n: integer) | Bell number: partitions of a set of n elements. | bell(10) |
  #|catalan(n: integer) | Catalan number C(n) = binomial(2n, n)/(n + 1). | catalan(10) |
  #|partitions(n: integer) | Number of partitions p(n) of the integer n. | partitions(100) |
  #|integer_partitions(n: integer, k?: integer) | The partitions of n as lists of parts, largest first; with k, into at most k parts. | integer_partitions(5) |
  #|multinomial(k1: integer, ...) | Multinomial coefficient (k1 + k2 + …)!/(k1! k2! …). | multinomial(2, 3, 4) |
  #|subfactorial(n: integer) | Number of derangements !n: permutations of n with no fixed point. | subfactorial(10) | derangements
  #|factorial2(n: integer) | Double factorial n!! = n (n - 2) (n - 4) … | factorial2(9) | doublefactorial
  #|pochhammer(x: expr, n: integer) | Rising factorial x (x + 1) … (x + n - 1). | pochhammer(x, 3) | rising_factorial
  #|falling_factorial(x: expr, n: integer) | Falling factorial x (x - 1) … (x - n + 1). | falling_factorial(10, 3) |
  #|harmonic(n: integer, r?: integer) | Harmonic number H(n) = 1 + 1/2 + … + 1/n; with r, the sum of 1/k^r. | harmonic(10) |
  #|# Sets
  #|union(a: list, ...) | Elements of any of the lists, sorted, each once. | union([3, 1], [2, 1]) |
  #|intersection(a: list, b: list, ...) | Elements of every list, sorted. | intersection([1, 2, 3], [2, 3, 4]) | intersect
  #|complement(a: list, b: list, ...) | Elements of a that are in none of the other lists. | complement(range(10), primes(10)) | setdiff
  #|symdiff(a: list, b: list) | Elements of exactly one of the two lists. | symdiff([1, 2], [2, 3]) | symmetric_difference
  #|subset(a: list, b: list) | True when every element of a is an element of b. | subset([1, 2], [1, 2, 3]) | issubset
  #|member(x: expr, xs: list) | True when x is an element of xs. | member(2, [1, 2, 3]) | elem
  #|# Statistics
  #|mean(xs: list | distribution) | The mean of the values, or of a distribution. | mean([1, 2, 3, 4]) | average
  #|median(xs: list) | The middle value, or the mean of the two middle ones. | median([3, 1, 4, 1, 5]) |
  #|mode(xs: list) | The most frequent values, in order of first appearance. | mode([1, 2, 2, 3, 3]) | commonest
  #|variance(xs: list | distribution) | The sample variance (n - 1 in the denominator), or the variance of a distribution. | variance([1, 2, 3, 4]) | var
  #|stdev(xs: list | distribution) | The sample standard deviation, or that of a distribution. | stdev([2, 4, 4, 4, 5, 5, 7, 9]) | std, standard_deviation
  #|quantile(xs: list | distribution, q: number | list) | The q-quantile, interpolating between values. | quantile(range(10), 0.9) |
  #|quartiles(xs: list) | The quantiles 1/4, 1/2 and 3/4. | quartiles(range(10)) |
  #|covariance(xs: list, ys: list) | The sample covariance of two lists. | covariance([1, 2, 3], [2, 4, 7]) | cov
  #|correlation(xs: list, ys: list) | Pearson's correlation coefficient. | correlation([1, 2, 3, 4], [1, 3, 2, 4]) | corr
  #|geometric_mean(xs: list) | The n-th root of the product. | geometric_mean([1, 2, 4]) |
  #|harmonic_mean(xs: list) | n over the sum of the reciprocals. | harmonic_mean([1, 2, 4]) |
  #|standardize(xs: list) | The z-scores (x - mean)/stdev. | standardize([1, 2, 3]) | zscore
  #|fit(data: list, fs: list | integer, x: symbol) | Least-squares fit by a combination of the functions fs, or a polynomial of the given degree. | fit([[0, 1], [1, 3], [2, 5]], [1, x], x) |
  #|bin_counts(xs: list, bins?: integer | list) | Counts in bins: automatic, k equal bins, or [a, b, width]. | bin_counts([1, 2, 2, 3, 3, 3]) |
  #|histogram(xs: list, bins?: integer | list) | Plot of the counts in bins: automatic, k equal bins, or [a, b, width]. | histogram(random(normal(0, 1), 1000)) |
  #|normal(mu?: expr, sigma?: expr) | The normal distribution with mean mu (0) and standard deviation sigma (1). | pdf(normal(0, 1), x) |
  #|uniform(a?: expr, b?: expr) | The continuous uniform distribution on [a, b] ([0, 1] by default). | cdf(uniform(0, 4), 1) |
  #|exponential(lambda: expr) | The exponential distribution with rate lambda. | mean(exponential(3)) |
  #|poisson(lambda: expr) | The Poisson distribution with mean lambda. | pdf(poisson(2), 3) |
  #|binomial_distribution(n: integer, p: expr) | The number of successes in n trials of probability p. | pdf(binomial_distribution(10, 1/2), 5) |
  #|pdf(d: distribution, x: expr) | The probability density, or for a discrete distribution the probability of x. | pdf(normal(0, 1), x) | pmf
  #|cdf(d: distribution, x: expr) | The probability of a value at most x. | cdf(poisson(2), 3) |
  #|# Special functions
  #|erfc(x: expr) | Complementary error function 1 - erf(x). | erfc(x) |
  #|zeta(s: expr) | Riemann zeta function. | zeta(4) |
  #|digamma(x: expr) | Digamma function ψ(x) = Γ'(x)/Γ(x). | digamma(1) | psi
  #|polygamma(n: integer, x: expr) | The n-th derivative of the digamma function. | polygamma(1, 1) |
  #|beta(a: expr, b: expr) | Beta function Γ(a)Γ(b)/Γ(a + b). | beta(1/2, 1/2) |
  #|lambertw(x: expr) | Lambert W function: the w >= -1 with w e^w = x. | lambertw(2 exp(2)) | productlog
  #|Si(x: expr) | Sine integral, the integral of sin(t)/t from 0 to x. | Si(oo) | sin_integral
  #|Ci(x: expr) | Cosine integral. | N(Ci(1)) | cos_integral
  #|Ei(x: expr) | Exponential integral, the principal value of the integral of e^t/t up to x. | integrate(exp(x)/x, x) | exp_integral, expint
  #|li(x: expr) | Logarithmic integral, the principal value of the integral of 1/log(t) from 0 to x. | N(li(10^6)) | log_integral, logint
  #|elliptic_k(m: expr) | Complete elliptic integral of the first kind K(m). | N(elliptic_k(1/2)) | ellipk
  #|elliptic_e(m: expr) | Complete elliptic integral of the second kind E(m). | N(elliptic_e(1/2)) | ellipe
  #|besselj(nu: expr, x: expr) | Bessel function of the first kind J_ν(x). | besselj(1/2, x) |
  #|bessely(nu: expr, x: expr) | Bessel function of the second kind Y_ν(x). | N(bessely(0, 1)) |
  #|besseli(nu: expr, x: expr) | Modified Bessel function of the first kind I_ν(x). | N(besseli(0, 1)) |
  #|besselk(nu: expr, x: expr) | Modified Bessel function of the second kind K_ν(x). | N(besselk(0, 1)) |
  #|bernoulli(n: integer) | Bernoulli number B_n, with B_1 = -1/2. | bernoulli(10) |
  #|# Derivations
  #|hold(e: expr) | Keep a call unevaluated: hold(integrate(x^2, x)) is the integral itself. Inside derive, integrate, diff, sum, product and limit are held already. | hold(integrate(x e^x, x)) |
  #|release(e: expr) | Evaluate the held calls in e: Integral, Derivative, Sum, Product and Limit, and calls kept by hold. | release(hold(integrate(x e^x, x))) |
  #|# Plots
  #|plot(f: expr | list, x: symbol, a?: number, b?: number) | Plot from a to b; give a list to draw several functions. | plot(sin(x), x, -pi, pi) |
  #|listplot(points: list) | Plot a list of values, of [x, y] pairs, or of complex numbers as points of the plane. | listplot(primes(100)) | scatter
  #|cplot(f: expr, z: symbol, re0?: number, re1?: number, im0?: number, im1?: number) | Domain colouring: hue is the argument, brightness the modulus. | cplot(sin(z), z) | domain_plot, complexplot
  #|# Output and control
  #|latex(e: expr) | LaTeX source of an expression. | latex(x^2/2) | tex
  #|text(e: expr) | Plain-text form of an expression, as a string. | text(x^2/2) | string
  #|print(e: expr, ...) | Show values as outputs of the cell, from inside a loop or function; several are joined by spaces. | print("x =", 3) |
  #|if(cond: condition, a: expr, b?: expr) | a when cond is true, otherwise b. | if(3 > 2, "yes", "no") |
  #|and(c: condition, ...) | True when every condition is true. | and(3 > 2, 2 > 1) |
  #|or(c: condition, ...) | True when some condition is true. | or(1 > 2, 2 > 1) |
  #|not(c: condition) | True when c is false. | not(2 > 3) |
  #|nest(f: function, x: expr, n: integer) | Apply f to x n times. | nest(t -> t^2 + 1, x, 2) |
  #|nestlist(f: function, x: expr, n: integer) | x and the results of applying f to it 1 to n times. | nestlist(t -> (t + 2/t)/2, 1, 3) |
  #|while(test: function, f: function, x: expr, max?: integer) | Apply f to x as long as test is true, at most max times (maxsteps() unless given; oo for no limit). | while(t -> t > 1, t -> t/2, 100) | nestwhile
  #|maxsteps(n?: integer) | Set the most steps a loop may take, oo for no limit, and return it. Loops are while (the statement and the function) and recursion through tail calls; the default is a million. | maxsteps() |
  #|clear(x: name, ...) | Forget variables or functions. | clear(x) | unset
  #|help(name?: name) | Documentation of a function. | help(series) |
  #|# Constants
  #|pi | π = 3.14159… | N(pi) | Pi, π
  #|E | Euler's number e = 2.71828… | N(E) | e
  #|euler_gamma | Euler's constant γ = 0.57721… | N(euler_gamma) | EulerGamma
  #|I | Imaginary unit, I^2 = -1. | I^2 | i
  #|oo | Infinity. | limit(1/x, x, oo) | inf, infinity, ∞
  #|true | Boolean true. | 3 > 2 |
  #|false | Boolean false. | 2 > 3 |

///|
/// What each argument type in the signatures means.
let type_source : String =
  #|expr | Any expression, such as x^2 + sin(x).
  #|poly | A polynomial; integers count too.
  #|symbol | A variable name, such as x.
  #|integer | A whole number, such as 12 or -3.
  #|number | A real number, such as 2, 1/3, pi or 0.5.
  #|complex | A number such as 1 + 2I; real numbers count too.
  #|equation | An equation lhs = rhs, or an expression taken to equal 0.
  #|condition | A comparison such as x > 0, or true or false.
  #|vector | A list of entries, such as [1, 2, 3].
  #|matrix | A list of rows of equal length, such as [[1, 2], [3, 4]].
  #|list | A list, such as [a, b, c].
  #|list of vectors | A list of vectors, such as [[1, 0], [1, 1]].
  #|list of integers | A list of whole numbers, such as [2, 3, 5].
  #|function | A lambda such as t -> t^2, or the name of a function.
  #|name | The name of a function or variable.
  #|"+" | "-" | One of these strings.

///|
/// Argument types and what they mean, in the order above.
pub let type_docs : Array[(String, String)] = {
  let out : Array[(String, String)] = []
  for line in type_source.split("\n") {
    let line = line.trim().to_owned()
    // The description follows the last " | ": types may contain one.
    match line.rev_find(" | ") {
      Some(i) =>
        out.push(
          (
            line.view(end_offset=i).to_owned(),
            line.view(start_offset=i + 3).to_owned(),
          ),
        )
      None => ()
    }
  }
  out
}

///|
/// Documentation of one function or constant.
pub(all) struct FnDoc {
  name : String
  aliases : Array[String]
  group : String
  /// With types, e.g. `limit(f: expr, x: symbol, a: expr, dir?: "+" | "-")`;
  /// just the name for constants.
  sig : String
  /// Without types, e.g. `limit(f, x, a, dir?)`.
  short : String
  /// Parameter names, `?` marking optional ones, and `...`.
  params : Array[String]
  /// The type of each parameter ("" for `...`).
  types : Array[String]
  desc : String
  example : String
}

///|
fn parse_docs() -> Array[FnDoc] {
  let out : Array[FnDoc] = []
  let mut group = ""
  for line in doc_source.split("\n") {
    let line = line.trim().to_owned()
    if line.is_empty() {
      continue
    }
    if line.has_prefix("# ") {
      group = line.view(start_offset=2).to_owned()
      continue
    }
    // A signature with parameters ends at its closing parenthesis (types
    // such as `symbol | list` contain the field separator); a constant's at
    // the first separator.
    let first_sep = line.find(" | ").unwrap_or(line.length())
    let sig_end = match (line.find("("), line.find(") | ")) {
      (Some(p), Some(i)) if p < first_sep => i + 1
      _ => first_sep
    }
    let sig = line.view(end_offset=sig_end).to_owned()
    let rest = if sig_end + 3 <= line.length() {
      line.view(start_offset=sig_end + 3).to_owned()
    } else {
      ""
    }
    // The trailing space lets an empty last field split off.
    let parts = [sig, ..(rest + " ").split(" | ").map(p => p.trim().to_owned())]
    let (name, params, types) = match sig.find("(") {
      Some(i) => {
        let inner = sig.view(start_offset=i + 1, end_offset=sig.length() - 1)
        let ps : Array[String] = []
        let ts : Array[String] = []
        for p in inner.split(", ") {
          match p.find(": ") {
            Some(k) => {
              ps.push(p.view(end_offset=k).to_owned())
              ts.push(p.view(start_offset=k + 2).to_owned())
            }
            None => {
              ps.push(p.to_owned())
              ts.push("")
            }
          }
        }
        (sig.view(end_offset=i).to_owned(), ps, ts)
      }
      None => (sig, [], [])
    }
    let short = if sig.contains("(") {
      name + "(" + params.join(", ") + ")"
    } else {
      sig
    }
    let aliases = if parts.length() > 3 && !parts[3].is_empty() {
      parts[3].split(", ").map(a => a.trim().to_owned()).collect()
    } else {
      []
    }
    out.push({
      name,
      aliases,
      group,
      sig,
      short,
      params,
      types,
      desc: parts[1],
      example: if parts.length() > 2 {
        parts[2]
      } else {
        ""
      },
    })
  }
  out
}

///|
pub let docs : Array[FnDoc] = parse_docs()

///|
/// Documentation by name or alias.
pub fn find_doc(name : String) -> FnDoc? {
  for d in docs {
    if d.name == name || d.aliases.contains(name) {
      return Some(d)
    }
  }
  None
}

///|
/// Every builtin name and alias: completion and highlighting.
pub let builtin_names : Array[String] = {
  let out : Array[String] = []
  for d in docs {
    out.push(d.name)
    for a in d.aliases {
      out.push(a)
    }
  }
  out
}

///|
/// Names that read as variables as often as functions: `tau (x + 1)` stays a
/// product unless written `tau(x + 1)`.
let variable_like : Array[String] = [
  "tau", "phi", "sigma", "row", "col", "column", "order", "prime", "matrix", "digits",
  "angle", "outer", "rect", "polar", "contour", "conj", "adj", "fib", "disc", "kernel",
  "size", "string", "text", "float", "int", "quad", "tr", "len", "lim", "integral",
  "derivative", "D", "N", "project", "analytic", "cis", "numeric", "table", "filter",
  "chinese", "eye", "root", "count", "counts", "position", "elem", "member",
  "mean", "average", "median", "mode", "var", "std", "cov", "corr", "fit", "normal",
  "uniform", "beta", "zeta", "psi", "li",
]

///|
/// Whether `name (args)`, with a space, is a call rather than a product.
pub fn is_call_name(name : String) -> Bool {
  match find_doc(name) {
    Some(d) => d.group != "Constants" && !variable_like.contains(name)
    None => false
  }
}

///|
/// The types a parameter type is made of: `symbol | list` is two, while
/// `"+" | "-"` is a single documented type.
pub fn base_types(t : String) -> Array[String] {
  if type_docs.iter().any(td => td.0 == t) {
    return [t]
  }
  t.split(" | ").map(p => p.to_owned()).collect()
}

///|
fn type_meaning(t : String) -> String {
  match type_docs.search_by(td => td.0 == t) {
    Some(k) => type_docs[k].1
    None => ""
  }
}

///|
/// The text shown by help(name).
pub fn help_text(d : FnDoc) -> String {
  let sb = StringBuilder::new()
  sb.write_string(d.sig + "\n" + d.desc)
  // The parameters with their types, then what each type means.
  let lines : Array[String] = []
  let used : Array[String] = []
  for i, p in d.params {
    let t = d.types[i]
    if t.is_empty() {
      continue
    }
    lines.push("  " + p + ": " + t)
    for b in base_types(t) {
      if !used.contains(b) {
        used.push(b)
      }
    }
  }
  if lines.length() > 0 {
    sb.write_string("\nArguments:\n" + lines.join("\n"))
    sb.write_string("\nTypes:")
    for b in used {
      sb.write_string("\n  " + b + " — " + type_meaning(b))
    }
  }
  if d.aliases.length() > 0 {
    sb.write_string("\nAlso: " + d.aliases.join(", "))
  }
  if !d.example.is_empty() {
    sb.write_string("\nExample: " + d.example)
  }
  sb.to_string()
}
