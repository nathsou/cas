// Reference documentation for every builtin function and constant. It feeds
// completion, signature help, the notebook's help panel and help(name).
//
// Each line is `signature | description | example | aliases`; `# Group`
// starts a group. A parameter ending in `?` is optional and `...` repeats.

///|
let doc_source : String =
  #|# Algebra
  #|expand(e) | Multiply out products and powers. | expand((x + 1)^5) |
  #|factor(e) | Factor a polynomial over the rationals (also multivariate), or an integer. | factor(x^4 - 1) |
  #|simplify(e) | Try several rewritings and keep the simplest result. | simplify(sin(x)^2 + cos(x)^2) |
  #|cancel(e) | Cancel common factors of a rational function. | cancel((x^2 - 1)/(x - 1)) |
  #|together(e) | Combine a sum over a common denominator. | together(1/x + 1/y) |
  #|apart(e, x?) | Partial fraction decomposition in x. | apart(1/(x^2 - 1), x) |
  #|sqf(p) | Square-free factorization. | sqf((x - 1)^2 (x + 2)) |
  #|trigsimp(e) | Simplify trigonometric expressions. | trigsimp(sin(x)^4 - cos(x)^4) |
  #|expand_trig(e) | Expand sums and multiples inside trigonometric functions. | expand_trig(sin(2x)) | trigexpand
  #|expand_log(e) | Split logarithms of products and powers. | expand_log(log(x^2 y)) | logexpand
  #|logcombine(e) | Merge sums of logarithms into one. | logcombine(log(x) + log(y)) |
  #|powsimp(e) | Combine powers with the same base. | powsimp(x^a x^b) |
  #|trig_to_exp(e) | Rewrite trigonometric functions with complex exponentials. | trig_to_exp(cos(x)) | exponentialize
  #|exp_to_trig(e) | Rewrite complex exponentials with sin and cos (symbols taken as real). | exp_to_trig(exp(I x)) |
  #|numer(e) | Numerator of a fraction. | numer((x + 1)/x) |
  #|denom(e) | Denominator of a fraction. | denom((x + 1)/x) |
  #|subs(e, x, value) | Substitute a value for x; also subs(e, x = v) or a list of equations. | subs(x^2 + y, x = 2) | substitute
  #|# Polynomials
  #|gcd(a, b, ...) | Greatest common divisor of numbers or polynomials. | gcd(x^2 - 1, x^2 + 2x + 1) |
  #|lcm(a, b, ...) | Least common multiple of numbers or polynomials. | lcm(4, 6, 10) |
  #|degree(p, x?) | Degree in a variable. | degree(x^3 + x, x) |
  #|coeffs(p, x?) | Coefficients, lowest degree first. | coeffs(3x^2 + 2x + 1, x) |
  #|coeff(p, x, n) | Coefficient of x^n. | coeff((x + 1)^4, x, 2) |
  #|divide(p, q, x?) | Quotient and remainder [q, r] of polynomial division. | divide(x^3 + 1, x + 1, x) |
  #|quo(p, q, x?) | Quotient of polynomial division. | quo(x^3 + 1, x - 1, x) |
  #|rem(p, q, x?) | Remainder of polynomial division. | rem(x^3 + 1, x - 1, x) |
  #|resultant(p, q, x?) | Resultant of two polynomials. | resultant(x^2 - 2, x - y, x) |
  #|discriminant(p, x?) | Discriminant of a polynomial. | discriminant(a x^2 + b x + c, x) | disc
  #|roots(p, x?) | All complex roots of a polynomial, numerically. | roots(x^5 - x - 1) | nroots
  #|# Calculus
  #|diff(f, x, n?) | Derivative; n-th derivative, or with respect to several variables in turn. | diff(sin(x) x^2, x) | D, derivative
  #|integrate(f, x, a?, b?) | Indefinite integral, or definite from a to b. | integrate(x e^x, x) | int, integral
  #|nintegrate(f, x, a, b) | Numerical integral (tanh-sinh quadrature). | nintegrate(sin(x)/x, x, 0, 10) | NIntegrate, quad
  #|limit(f, x, a, dir?) | Limit as x tends to a; dir "+" or "-" for a one-sided limit. | limit(sin(x)/x, x, 0) | lim
  #|series(f, x, a?, n?) | Taylor or Laurent series around a, up to order n. | series(exp(x), x, 0, 6) | taylor
  #|sum(e, k, a, b) | Sum over k from a to b; symbolic bounds and oo allowed. | sum(k^2, k, 1, n) |
  #|product(e, k, a, b) | Product over k from a to b. | product(k, k, 1, 10) |
  #|# Equations
  #|solve(eq, x?) | Exact solutions; a list of equations and variables for systems. | solve(x^2 - 3x + 2 = 0, x) |
  #|nsolve(eq, x, x0?) | Numerical root near x0. | nsolve(cos(x) = x, x, 1) | findroot
  #|lhs(eq) | Left-hand side of an equation. | lhs(x + 1 = 3) |
  #|rhs(eq) | Right-hand side of an equation. | rhs(x + 1 = 3) |
  #|# Linear algebra
  #|det(M) | Determinant. | det([[a, b], [c, d]]) | determinant
  #|inv(M) | Inverse matrix. | inv([[1, 2], [3, 4]]) | inverse
  #|transpose(M) | Transpose (also M'). | transpose([[1, 2], [3, 4]]) |
  #|rref(M) | Reduced row echelon form. | rref([[1, 2, 3], [4, 5, 6]]) |
  #|rank(M) | Rank. | rank([[1, 2], [2, 4]]) |
  #|trace(M) | Sum of the diagonal. | trace([[1, 2], [3, 4]]) | tr
  #|nullspace(M) | Basis of the null space. | nullspace([[1, 2], [2, 4]]) | kernel
  #|columnspace(M) | Basis of the column space. | columnspace([[1, 2], [2, 4]]) | colspace
  #|rowspace(M) | Basis of the row space. | rowspace([[1, 2], [2, 4]]) |
  #|charpoly(M, x?) | Characteristic polynomial det(x I - M). | charpoly([[1, 2], [3, 4]], t) |
  #|minpoly(M, x?) | Minimal polynomial. | minpoly([[2, 0], [0, 2]], x) | minimal_polynomial
  #|eigenvals(M) | Eigenvalues, repeated by multiplicity. | eigenvals([[2, 1], [1, 2]]) | eigenvalues
  #|eigenvects(M) | [value, multiplicity, basis] for each eigenvalue. | eigenvects([[2, 1], [1, 2]]) | eigenvectors
  #|neigenvals(M) | Eigenvalues, numerically. | neigenvals([[1, 2, 3], [4, 5, 6], [7, 8, 10]]) | neigenvalues
  #|singular_values(M) | Singular values, largest first. | singular_values([[3, 0], [0, 4]]) | svals
  #|linsolve(A, b) | Solve A x = b; free parameters t1, t2, … when the solution is not unique. | linsolve([[1, 2], [2, 4]], [3, 6]) |
  #|lstsq(A, b) | Least-squares solution of an overdetermined system. | lstsq([[1, 0], [1, 1], [1, 2]], [1, 2, 4]) | least_squares
  #|pinv(M) | Moore–Penrose pseudo-inverse. | pinv([[1, 2], [2, 4]]) | pseudoinverse
  #|expm(M, t?) | Matrix exponential exp(t M). | expm([[0, -1], [1, 0]], t) | matrix_exp
  #|matfun(M, f) | Apply a function to a matrix, e.g. x -> sqrt(x). | matfun([[4, 0], [0, 9]], x -> sqrt(x)) | matrix_function
  #|identity(n) | n×n identity matrix. | identity(3) | eye
  #|zeros(m, n?) | Matrix of zeros (square if n is omitted). | zeros(2, 3) |
  #|ones(m, n?) | Matrix of ones (square if n is omitted). | ones(2) |
  #|diag(v) | Diagonal matrix from a list, or the diagonal of a square matrix. | diag([1, 2, 3]) |
  #|matrix(m, n, f) | m×n matrix with entries f(i, j). | matrix(3, 3, (i, j) -> 1/(i + j - 1)) |
  #|row(M, i) | Row i (from 1). | row([[1, 2], [3, 4]], 2) |
  #|col(M, j) | Column j (from 1). | col([[1, 2], [3, 4]], 1) | column
  #|hstack(A, B, ...) | Join matrices side by side. | hstack([[1], [2]], [[3], [4]]) |
  #|vstack(A, B, ...) | Stack matrices on top of each other. | vstack([[1, 2]], [[3, 4]]) |
  #|minor(M, i, j) | Determinant without row i and column j. | minor([[1, 2], [3, 4]], 1, 1) |
  #|cofactor(M, i, j) | Signed minor (-1)^(i+j) minor(M, i, j). | cofactor([[1, 2], [3, 4]], 1, 2) |
  #|adjugate(M) | Adjugate (transpose of the cofactor matrix). | adjugate([[1, 2], [3, 4]]) | adj
  #|issymmetric(M) | Whether M equals its transpose. | issymmetric([[1, 2], [2, 1]]) | is_symmetric
  #|dot(u, v) | Dot product. | dot([1, 2, 3], [4, 5, 6]) |
  #|cross(u, v) | Cross product of 3-vectors. | cross([1, 0, 0], [0, 1, 0]) |
  #|outer(u, v) | Outer product u v'. | outer([1, 2], [3, 4]) |
  #|kron(A, B) | Kronecker product. | kron([[1, 2], [3, 4]], [[0, 1], [1, 0]]) | kronecker
  #|norm(v, p?) | Euclidean norm, p-norm, or max norm for p = oo; Frobenius norm of a matrix. | norm([3, 4]) |
  #|projection(u, v) | Projection of u onto v. | projection([1, 1], [1, 0]) | project
  #|angle(u, v) | Angle between two vectors; angle(z) is the argument of a complex number. | angle([1, 0], [1, 1]) |
  #|# Matrix decompositions
  #|lu(M) | LU decomposition with pivoting: [P, L, U] with P M = L U. | lu([[1, 2], [3, 4]]) |
  #|qr(M) | QR decomposition: [Q, R] with orthonormal columns in Q. | qr([[1, 1], [1, 0]]) |
  #|cholesky(M) | Lower-triangular L with L L' = M, for positive definite M. | cholesky([[4, 2], [2, 3]]) |
  #|diagonalize(M) | [P, D] with M = P D P^(-1). | diagonalize([[2, 1], [1, 2]]) |
  #|jordan(M) | Jordan normal form. | jordan([[1, 1], [0, 1]]) | jordan_form
  #|gram_schmidt(vs) | Orthonormalize a list of vectors. | gram_schmidt([[1, 1, 0], [1, 0, 1]]) | orthonormalize, orthogonalize
  #|# Number theory
  #|isprime(n) | Primality test (deterministic below 3.3·10^24). | isprime(2^61 - 1) | is_prime
  #|nextprime(n) | Smallest prime greater than n. | nextprime(1000) |
  #|prevprime(n) | Largest prime less than n. | prevprime(100) |
  #|prime(n) | The n-th prime (n ≤ 2·10^9). | prime(10^6) | nthprime
  #|primepi(n) | Number of primes up to n (n ≤ 10^11). | primepi(10^9) | prime_pi
  #|primes(a, b?) | Primes up to a, or between a and b. | primes(50, 100) |
  #|factorint(n) | Prime factorization as [prime, exponent] pairs. | factorint(360) |
  #|primefactors(n) | Distinct prime factors. | primefactors(360) |
  #|divisors(n) | All positive divisors. | divisors(60) |
  #|numdivisors(n) | Number of divisors. | numdivisors(60) | tau
  #|sigma(n, k?) | Sum of the k-th powers of the divisors (k = 1 by default). | sigma(28) | divisor_sigma
  #|totient(n) | Euler's φ: integers up to n coprime to n. | totient(36) | phi, eulerphi
  #|carmichael(n) | Carmichael's λ: exponent of the multiplicative group mod n. | carmichael(561) |
  #|mobius(n) | Möbius function μ(n). | mobius(30) | moebius
  #|jacobi(a, n) | Jacobi symbol (a/n); the Legendre symbol when n is prime. | jacobi(2, 7) | legendre
  #|mod(a, n) | Remainder of a modulo n, between 0 and n - 1. | mod(-7, 3) |
  #|powmod(b, e, n) | b^e modulo n. | powmod(2, 100, 101) |
  #|modinv(a, n) | Inverse of a modulo n. | modinv(3, 7) | invmod
  #|gcdex(a, b) | [g, s, t] with s a + t b = g = gcd(a, b). | gcdex(240, 46) | xgcd, egcd
  #|crt(residues, moduli) | Chinese remainder theorem (moduli need not be coprime). | crt([2, 3, 2], [3, 5, 7]) | chinese
  #|order(a, n) | Multiplicative order of a modulo n. | order(2, 7) | multiplicative_order, ordermod
  #|primitive_root(n) | Smallest primitive root modulo n. | primitive_root(23) | primroot
  #|discrete_log(a, b, n) | x with a^x ≡ b (mod n). | discrete_log(3, 13, 17) | dlog
  #|sqrtmod(a, n) | Square roots of a modulo n. | sqrtmod(10, 13) | sqrt_mod
  #|fibonacci(n) | n-th Fibonacci number. | fibonacci(100) | fib
  #|lucas(n) | n-th Lucas number. | lucas(10) |
  #|primorial(n) | Product of the primes up to n. | primorial(10) |
  #|digits(n, b?) | Digits of n in base b (10 by default), most significant first. | digits(2^100) |
  #|isqrt(n) | Integer square root ⌊√n⌋. | isqrt(10^20 + 1) |
  #|iroot(n, k) | Integer k-th root ⌊n^(1/k)⌋. | iroot(10^30, 3) |
  #|issquare(n) | Whether n is a perfect square. | issquare(144) |
  #|binomial(n, k) | Binomial coefficient. | binomial(10, 3) |
  #|factorial(n) | n!, also written n!; Γ(n + 1) for non-integers. | factorial(20) |
  #|# Complex analysis
  #|re(z) | Real part of a number. | re((1 + 2I)^2) |
  #|im(z) | Imaginary part of a number. | im((1 + 2I)^2) |
  #|conjugate(z) | Complex conjugate of a number. | conjugate(2 - 3I) | conj
  #|abs(z) | Absolute value or modulus. | abs(3 + 4I) |
  #|arg(z) | Argument (principal value, in (-π, π]). | arg(-1 + I) |
  #|polar(z) | Modulus and argument [r, θ]. | polar(1 + I) |
  #|from_polar(r, θ) | The complex number r e^(iθ) as a + b I. | from_polar(2, pi/3) | cis
  #|expand_complex(e) | Split into real and imaginary parts (symbols taken as real). | expand_complex(exp(x + I y)) | rectform, rect
  #|residue(f, z, z0) | Residue of f at z = z0. | residue(1/(z^2 + 1), z, I) |
  #|poles(f, z, c?, r?) | Poles and their orders, optionally inside |z - c| < r. | poles(1/(z^2 (z - 1)), z) | singularities
  #|residues(f, z, c?, r?) | [pole, residue] pairs, optionally inside |z - c| < r. | residues(tan(z), z, 0, 2) |
  #|contour_integral(f, z, c, r) | ∮ f dz counterclockwise around |z - c| = r, by the residue theorem. | contour_integral(1/sin(z), z, 0, 4) | contour
  #|laurent(f, z, z0, n?) | Laurent series around z0, up to order n. | laurent(exp(z)/z^2, z, 0, 3) |
  #|is_analytic(f, z?) | Whether f satisfies the Cauchy–Riemann equations everywhere. | is_analytic(z^2 + exp(z), z) | analytic, holomorphic
  #|cauchy_riemann(u, v, x, y) | Whether u + i v satisfies the Cauchy–Riemann equations. | cauchy_riemann(x^2 - y^2, 2x y, x, y) |
  #|harmonic_conjugate(u, x, y) | v such that u + i v is analytic. | harmonic_conjugate(x^2 - y^2, x, y) |
  #|# Elementary functions
  #|sqrt(x) | Square root (principal value). | sqrt(8) |
  #|root(x, n) | n-th root x^(1/n). | root(27, 3) |
  #|exp(x) | Exponential e^x. | exp(I pi) |
  #|log(x, b?) | Natural logarithm, or logarithm in base b. | log(8, 2) |
  #|ln(x) | Natural logarithm. | ln(E^2) |
  #|sin(x) | Sine. | sin(pi/6) |
  #|cos(x) | Cosine. | cos(pi/4) |
  #|tan(x) | Tangent. | tan(pi/3) |
  #|cot(x) | Cotangent. | cot(pi/4) |
  #|sec(x) | Secant. | sec(0) |
  #|csc(x) | Cosecant. | csc(pi/2) |
  #|asin(x) | Inverse sine. | asin(1/2) |
  #|acos(x) | Inverse cosine. | acos(0) |
  #|atan(x) | Inverse tangent. | atan(1) |
  #|atan2(y, x) | Angle of the point (x, y). | atan2(1, -1) |
  #|sinh(x) | Hyperbolic sine. | sinh(0) |
  #|cosh(x) | Hyperbolic cosine. | cosh(0) |
  #|tanh(x) | Hyperbolic tangent. | tanh(0) |
  #|asinh(x) | Inverse hyperbolic sine. | asinh(0) |
  #|acosh(x) | Inverse hyperbolic cosine. | acosh(1) |
  #|atanh(x) | Inverse hyperbolic tangent. | atanh(0) |
  #|floor(x) | Largest integer ≤ x. | floor(7/2) |
  #|ceil(x) | Smallest integer ≥ x. | ceil(7/2) |
  #|sign(x) | Sign: -1, 0 or 1. | sign(-5) |
  #|gamma(x) | Gamma function. | gamma(1/2) |
  #|erf(x) | Error function. | N(erf(1)) |
  #|# Numbers
  #|N(e) | Floating-point value (IEEE double). | N(pi) | evalf, float, numeric
  #|max(x, ...) | Largest of numbers, or of a list. | max(3, 7, 5) |
  #|min(x, ...) | Smallest of numbers, or of a list. | min([3, 7, 5]) |
  #|# Lists
  #|seq(e, k, a, b, step?) | List of e for k from a to b. | seq(k^2, k, 1, 10) | table
  #|range(a, b?, step?) | Integers from 1 to a, or from a to b. | range(1, 10, 2) |
  #|map(f, list) | Apply a function to each element. | map(t -> t^2, [1, 2, 3]) |
  #|select(f, list) | Keep the elements where f is true. | select(t -> t > 2, [1, 2, 3, 4]) | filter
  #|length(list) | Number of elements. | length([1, 2, 3]) | len, size
  #|first(list) | First element. | first([1, 2, 3]) |
  #|last(list) | Last element. | last([1, 2, 3]) |
  #|rest(list) | All but the first element. | rest([1, 2, 3]) |
  #|reverse(list) | Elements in reverse order. | reverse([1, 2, 3]) |
  #|sort(list) | Elements in increasing order. | sort([3, 1, 2]) |
  #|flatten(list) | Remove nesting. | flatten([[1, 2], [3, [4]]]) |
  #|join(a, b, ...) | Concatenate lists. | join([1, 2], [3]) | concat
  #|total(list) | Sum of the elements. | total([1, 2, 3]) |
  #|# Plots
  #|plot(f, x, a?, b?) | Plot from a to b; give a list to draw several functions. | plot(sin(x), x, -pi, pi) |
  #|listplot(points) | Plot a list of values, or of [x, y] pairs. | listplot(primes(100)) | scatter
  #|cplot(f, z, re0?, re1?, im0?, im1?) | Domain colouring: hue is the argument, brightness the modulus. | cplot(sin(z), z) | domain_plot, complexplot
  #|# Output and control
  #|latex(e) | LaTeX source of an expression. | latex(x^2/2) | tex
  #|text(e) | Plain-text form of an expression, as a string. | text(x^2/2) | string
  #|if(cond, a, b?) | a when cond is true, otherwise b. | if(3 > 2, "yes", "no") |
  #|clear(x, ...) | Forget variables or functions. | clear(x) | unset
  #|help(name) | Documentation of a function. | help(series) |
  #|# Constants
  #|pi | π = 3.14159… | N(pi) | Pi, π
  #|E | Euler's number e = 2.71828… | N(E) | e
  #|I | Imaginary unit, I^2 = -1. | I^2 | i
  #|oo | Infinity. | limit(1/x, x, oo) | inf, infinity, ∞
  #|true | Boolean true. | 3 > 2 |
  #|false | Boolean false. | 2 > 3 |

///|
/// Documentation of one function or constant.
pub(all) struct FnDoc {
  name : String
  aliases : Array[String]
  group : String
  /// e.g. "limit(f, x, a, dir?)"; just the name for constants.
  sig : String
  params : Array[String]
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
    // The trailing space lets an empty last field split off.
    let parts = (line + " ").split(" | ").map(p => p.trim().to_owned()).collect()
    let sig = parts[0]
    let (name, params) = match sig.find("(") {
      Some(i) => {
        let inner = sig.view(start_offset=i + 1, end_offset=sig.length() - 1)
        (
          sig.view(end_offset=i).to_owned(),
          inner.split(", ").map(p => p.to_owned()).collect(),
        )
      }
      None => (sig, [])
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
      params,
      desc: parts[1],
      example: if parts.length() > 2 { parts[2] } else { "" },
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
  "chinese", "eye", "root",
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
/// The text shown by help(name).
pub fn help_text(d : FnDoc) -> String {
  let sb = StringBuilder::new()
  sb.write_string(d.sig + "\n" + d.desc)
  if d.aliases.length() > 0 {
    sb.write_string("\nAlso: " + d.aliases.join(", "))
  }
  if !d.example.is_empty() {
    sb.write_string("\nExample: " + d.example)
  }
  sb.to_string()
}
