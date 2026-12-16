// End-to-end checks of the compiled kernel (node scripts/e2e.mjs).
// Each case runs in a fresh session; the last output's text must match.
// KERNEL=web/kernel-wasm.js runs the checks against the WebAssembly build.
const K = await import(new URL(process.env.KERNEL ? '../' + process.env.KERNEL : '../web/kernel.js', import.meta.url));
import { readdirSync, readFileSync } from 'node:fs';

const cases = [
  ["expand((x+1)^3)", "x^3 + 3*x^2 + 3*x + 1"],
  ["factor(x^4 - 5x^2 + 4)", "(x - 2)*(x - 1)*(x + 1)*(x + 2)"],
  ["factor(x^2 y - y)", "y*(x - 1)*(x + 1)"],
  ["simplify(sin(x)^2 + cos(x)^2)", "1"],
  ["cancel((x^2-1)/(x-1))", "x + 1"],
  ["together(1/x + 1/y)", "(x + y)/(x*y)"],
  ["apart(1/(x^2-1), x)", "1/(2*(x - 1)) - 1/(2*(x + 1))"],
  ["trigsimp(sin(x)^4 - cos(x)^4)", "2*sin(x)^2 - 1"],
  ["expand_trig(sin(2x))", "2*cos(x)*sin(x)"],
  ["diff(x^x, x)", "x^x*(log(x) + 1)"],
  ["diff(sin(x), x, 3)", "-cos(x)"],
  ["integrate(x^2 e^x, x)", "x^2*exp(x) - 2*x*exp(x) + 2*exp(x)"],
  ["integrate(1/(x^2+4), x)", "atan(x/2)/2"],
  ["integrate(sin(x)^2, x)", "x/2 - sin(2*x)/4"],
  ["integrate(log(x), x, 1, E)", "1"],
  ["integrate(1/x^2, x, 1, oo)", "1"],
  ["nintegrate(exp(-x^2), x, 0, 1)", "0.746824132812427"],
  ["limit(sin(x)/x, x, 0)", "1"],
  ["limit(1/x, x, 0, \"+\")", "oo"],
  ["limit(x log(x), x, 0, \"+\")", "0"],
  ["limit((x^2+1)/(2x^2-3), x, oo)", "1/2"],
  ["series(sin(x), x, 0, 6)", "x - x^3/6 + x^5/120 + O(x^6)"],
  ["series(1/(1-x), x, 0, 4)", "1 + x + x^2 + x^3 + O(x^4)"],
  ["sum(k, k, 1, n)", "n*(n + 1)/2"],
  ["sum(2^k, k, 0, n)", "2^(n + 1) - 1"],
  ["sum(1/2^k, k, 0, oo)", "2"],
  ["solve(x^2 + 1 = 0, x)", "[-I, I]"],
  ["solve(x^2 - 2x - 1, x)", "[1 - sqrt(2), sqrt(2) + 1]"],
  ["solve([2x + y = 5, x - y = 1], [x, y])", "[[x = 2, y = 1]]"],
  ["nsolve(x^3 - 2, x, 1)", "1.25992104989487"],
  ["det([[1,2,3],[4,5,6],[7,8,10]])", "-3"],
  ["inv([[2,0],[0,4]])", "[[1/2, 0], [0, 1/4]]"],
  ["rank([[1,2],[2,4]])", "1"],
  ["nullspace([[1,2],[2,4]])", "[[-2, 1]]"],
  ["eigenvals([[2,0],[0,3]])", "[2, 3]"],
  ["charpoly([[1,2],[3,4]], t)", "t^2 - 5*t - 2"],
  ["[[1,2],[3,4]] * [1, 1]", "[3, 7]"],
  ["dot([1,2,3],[4,5,6])", "32"],
  ["cross([1,0,0],[0,1,0])", "[0, 0, 1]"],
  ["gcd(x^2-1, x^2-2x+1)", "x - 1"],
  ["lcm(4, 6)", "12"],
  ["factorint(360)", "[[2, 3], [3, 2], [5, 1]]"],
  ["isprime(97)", "true"],
  ["nextprime(100)", "101"],
  ["mod(-7, 3)", "2"],
  ["binomial(10, 3)", "120"],
  ["20!", "2432902008176640000"],
  ["N(sqrt(2))", "1.4142135623731"],
  ["N(E)", "2.71828182845905"],
  ["sqrt(8)", "2*sqrt(2)"],
  ["(-8)^(1/3)", "1 + sqrt(3)*I"],
  ["exp(I pi)", "-1"],
  ["re((1+2I)^2)", "-3"],
  ["im((1+2I)^2)", "4"],
  ["abs(-3)", "3"],
  ["seq(k^2, k, 1, 5)", "[1, 4, 9, 16, 25]"],
  ["map(t -> t + 1, [1,2])", "[2, 3]"],
  ["select(t -> t > 2, [1,2,3,4])", "[3, 4]"],
  ["range(5)", "[1, 2, 3, 4, 5]"],
  ["total([1,2,3])", "6"],
  ["length([1,2,3])", "3"],
  ["subs(x^2 + y^2, [x = 1, y = 2])", "5"],
  ["degree(x^5 + x, x)", "5"],
  ["coeffs(3x^2+2x+1, x)", "[1, 2, 3]"],
  ["divide(x^3+1, x+1, x)", "[x^2 - x + 1, 0]"],
  ["discriminant(x^2 + b x + c, x)", "b^2 - 4*c"],
  ["resultant(x^2 - 2, x^2 - 3, x)", "1"],
  ["log(8, 2)", "3"],
  ["sin(pi/6)", "1/2"],
  ["cos(pi/4)", "sqrt(2)/2"],
  ["tan(pi/3)", "sqrt(3)"],
  ["atan(1)", "pi/4"],
  ["1/3 + 1/6", "1/2"],
  ["0.1 + 0.2", "0.3"],
  ["2^100", "1267650600228229401496703205376"],
  ["x = 5; x^2", "25"],
  ["f(t) = t^2; f(f(2))", "16"],
  ["g = (a, b) -> a b", "g = (a, b) -> a*b"],
  ["max(3, 9, 2)", "9"],
  ["if(3 > 2, \"yes\", \"no\")", "yes"],
  ["latex(x^2/y)", "\\frac{{x}^{2}}{y}"],
  ["f(x) = x^2 + 1\nf(3)", "10"],
  ["M = [[1, 2], [3, 4]]\nM^2", "[[7, 10], [15, 22]]"],
  ["M = [[1, 2], [3, 4]]\nM'", "[[1, 3], [2, 4]]"],
  ["fib(n) = if(n < 2, n, fib(n-1) + fib(n-2))\nfib(20)", "6765"],
  ["log(8, 2)", "3"],
  ["solve(x^3 - 6x^2 + 11x - 6 = 0, x)", "[1, 2, 3]"],
  ["integrate(1/(x^3 + 1), x)", "sqrt(3)*atan(sqrt(3)*(2*x - 1)/3)/3 + log(x + 1)/3 - log(x^2 - x + 1)/6"],
  ["integrate(exp(-x^2), x, -oo, oo)", "sqrt(pi)"],
  ["sum(1/k^2, k, 1, oo)", "pi^2/6"],
  ["limit((1 + 1/n)^n, n, oo)", "e"],
  ["eigenvals([[2, 1], [1, 2]])", "[3, 1]"],
  ["pi (x + 1)", "pi*(x + 1)"],
  ["tau (x + 1)", "tau*(x + 1)"],
  ["sin (pi/2)", "1"],
  // number theory
  ["primepi(10^9)", "50847534"],
  ["prime(10^6)", "15485863"],
  ["primes(50, 80)", "[53, 59, 61, 67, 71, 73, 79]"],
  ["prevprime(100)", "97"],
  ["primefactors(360)", "[2, 3, 5]"],
  ["totient(36)", "12"],
  ["carmichael(561)", "80"],
  ["divisors(28)", "[1, 2, 4, 7, 14, 28]"],
  ["sigma(28)", "56"],
  ["mobius(30)", "-1"],
  ["jacobi(1001, 9907)", "-1"],
  ["modinv(3, 7)", "5"],
  ["gcdex(240, 46)", "[2, -9, 47]"],
  ["crt([2, 3, 2], [3, 5, 7])", "23"],
  ["order(2, 7)", "3"],
  ["primitive_root(23)", "5"],
  ["discrete_log(3, 13, 17)", "4"],
  ["sqrtmod(10, 13)", "[6, 7]"],
  ["fibonacci(100)", "354224848179261915075"],
  ["isqrt(10^20 + 1)", "10000000000"],
  // complex analysis
  ["(1 + 2I)/(3 - I)", "1/10 + 7*I/10"],
  ["abs(3 + 4I)", "5"],
  ["arg(-1 + I)", "3*pi/4"],
  ["conjugate(2 - 3I)", "2 + 3*I"],
  ["exp(0.3 + 0.4I)", "1.2433022950695 + 0.525659779196979*I"],
  ["[sin(1.0 I), log(-1.0 + 0.0I), floor(0.5 + 0.5I)]", "[1.1752011936438*I, 3.14159265358979*I, floor(0.5 + 0.5*I)]"],
  ["polar(1 + I)", "[sqrt(2), pi/4]"],
  ["expand_complex(exp(x + I y))", "cos(y)*exp(x) + I*exp(x)*sin(y)"],
  ["residue(1/(z^2 + 1), z, I)", "-I/2"],
  ["poles(1/(z^2 (z - 1)), z)", "[[0, 2], [1, 1]]"],
  ["contour_integral(1/(z^2 + 1), z, I, 1)", "pi"],
  ["contour_integral(1/sin(z), z, 0, 4)", "-2*I*pi"],
  ["contour_integral(tan(z), z, 0, 2)", "-4*I*pi"],
  ["laurent(exp(z)/z^2, z, 0, 2)", "1/z^2 + 1/z + 1/2 + z/6 + O(z^2)"],
  ["is_analytic(z^2 + exp(z), z)", "true"],
  ["laurent(cot(z), z, 0, 4)", "1/z - z/3 - z^3/45 + O(z^4)"],
  ["residue(cot(z), z, 0)", "1"],
  ["limit(x cot(x), x, 0)", "1"],
  ["is_analytic(conjugate(z), z)", "false"],
  ["harmonic_conjugate(x^2 - y^2, x, y)", "2*x*y"],
  // linear algebra
  ["M = [[1, 2], [3, 4]]\nM[1, 2] + M[2][1]", "5"],
  ["lu([[1, 2], [3, 4]])", "[[[1, 0], [0, 1]], [[1, 0], [3, 1]], [[1, 2], [0, -2]]]"],
  ["cholesky([[4, 2], [2, 3]])", "[[2, 0], [1, sqrt(2)]]"],
  ["diagonalize([[2, 1], [1, 2]])", "[[[1, -1], [1, 1]], [[3, 0], [0, 1]]]"],
  ["jordan([[5, 4, 2, 1], [0, 1, -1, -1], [-1, -1, 3, 0], [1, 1, -1, 2]])", "[[2, 0, 0, 0], [0, 1, 0, 0], [0, 0, 4, 1], [0, 0, 0, 4]]"],
  ["minpoly([[1, 1], [0, 1]], x)", "x^2 - 2*x + 1"],
  ["expm([[0, -1], [1, 0]], t)", "[[cos(t), -sin(t)], [sin(t), cos(t)]]"],
  ["matfun([[1, 2], [3, 4]], x -> x^2)", "[[7, 10], [15, 22]]"],
  ["linsolve([[1, 2], [2, 4]], [3, 6])", "[3 - 2*t1, t1]"],
  ["lstsq([[1, 0], [1, 1], [1, 2]], [1, 2, 4])", "[5/6, 3/2]"],
  ["pinv([[1, 2], [2, 4]])", "[[1/25, 2/25], [2/25, 4/25]]"],
  ["singular_values([[3, 0], [0, 4]])", "[4, 3]"],
  ["adjugate([[1, 2], [3, 4]])", "[[4, -2], [-3, 1]]"],
  ["kron([[1, 2]], [[0, 1]])", "[[0, 1, 0, 2]]"],
  ["norm([1, -5, 2], oo)", "5"],
  ["angle([1, 0], [1, 1])", "pi/4"],
  ["gram_schmidt([[1, 1], [1, 0]])", "[[sqrt(2)/2, sqrt(2)/2], [sqrt(2)/2, -sqrt(2)/2]]"],
  // functions, closures and loops
  ["map(t -> mod(t, 3), [4, 5, 6])", "[1, 2, 0]"],
  ["map(t -> if(t > 2, 1, 0), [1, 2, 3])", "[0, 0, 1]"],
  ["select(t -> isprime(t), range(5, 20))", "[5, 7, 11, 13, 17, 19]"],
  ["adder(k) = t -> t + k\nadd5 = adder(5)\nadd5(1)", "6"],
  ["adder(k) = t -> t + k\nadder(5)", "t -> t + 5"],
  ["fact(n) = if(n < 2, 1, n fact(n - 1))\nmap(t -> fact(t), [3, 4])", "[6, 24]"],
  ["fold(max, [3, 9, 2])", "9"],
  ["fold((a, b) -> a + b, [], 0)", "0"],
  ["foldlist((a, b) -> a*b, range(5))", "[1, 2, 6, 24, 120]"],
  ["myfold(f, acc, xs) = if(length(xs) == 0, acc, myfold(f, f(acc, first(xs)), rest(xs)))\nmyfold(max, 0, [3, 9, 2])", "9"],
  ["myfold(f, acc, xs) = if(length(xs) == 0, acc, myfold(f, f(acc, first(xs)), rest(xs)))\nmyfold((a, b) -> a + b, 0, range(5000))", "12502500"],
  ["count(n, acc) = if(n == 0, acc, count(n - 1, acc + 1))\ncount(200000, 0)", "200000"],
  ["even(n) = if(n == 0, true, odd(n - 1))\nodd(n) = if(n == 0, false, even(n - 1))\neven(100001)", "false"],
  ["collatz(n) = if(n == 1, 0, 1 + collatz(if(mod(n, 2) == 0, n/2, 3n + 1)))\ncollatz(27)", "111"],
  ["nest(t -> t^2, x, 3)", "x^8"],
  ["nestlist(t -> 2t, 1, 4)", "[1, 2, 4, 8, 16]"],
  ["while(t -> t > 1, t -> t/2, 100)", "25/32"],
  ["maxsteps(10)\nloop(n) = if(n == 0, 0, loop(n - 1))\nmaxsteps(oo)\nloop(30)", "0"],
  ["g = max\nh(f, a, b) = f(a, b)\nh(g, 2, 7)", "7"],
  // compiled bodies: lambdas made by functions, floats, captured values
  ["scale(k) = t -> k t^2 + 1\ntotal(map(scale(3), range(100)))", "1015150"],
  ["step(x, n, acc) = if(n == 0, acc, step(x, n - 1, acc + sin(x n)))\nstep(0.1, 100, 0.0)", "18.1033765843699"],
  ["f(x) = x^2\ng(x) = f(x) + 1\nf(x) = x^3\ng(2)", "9"],
  ["f(x) = [x, x^2][2] + 3!\nf(4)", "22"],
  ["if(-1 > 0, 1)", "(none)"],
  ["f(y) = sum(y^k, k, 0, 3)\nf(2)", "15"],
  // blocks: local variables, local functions, tail calls
  ["f(x) = { a = x^2; b = a + 1; a*b }\nf(3)", "90"],
  ["f(x) = {\n  a = x^2\n  b = a + 1\n  a*b\n}\nf(t)", "t^2*(t^2 + 1)"],
  ["n = 5\nm = { n = 7; n + 1 }\n[n, m]", "[5, 8]"],
  ["q(x) = { a = x; a = a + 1; a = 2a; a }\nq(1)", "4"],
  ["h(n) = {\n  go(k, acc) = if(k == 0, acc, go(k - 1, acc*k))\n  go(n, 1)\n}\nh(20)", "2432902008176640000"],
  ["{ fib(n) = if(n < 2, n, fib(n - 1) + fib(n - 2)); fib(15) }", "610"],
  ["cb(n, acc) = { m = n - 1; if(n == 0, acc, cb(m, acc + 1)) }\ncb(200000, 0)", "200000"],
  ["k(x) = { c = 3; map(t -> t + c + x, [1, 2]) }\nk(10)", "[14, 15]"],
  ["f(x) = x + 1\ng(t) = { f(y) = 2y; f(t) }\ng(5)", "10"],
  ["sgn(x) = if(x < 0, { y = -x; y^2 }, { x })\n[sgn(-3), sgn(4)]", "[9, 4]"],
  // comprehensions, sets, ranges
  ["[k^2 for k in 1..5]", "[1, 4, 9, 16, 25]"],
  ["[[i, j] for i in 1..3 for j in 1..3 if i < j]", "[[1, 2], [1, 3], [2, 3]]"],
  ["[x for x in [3, 1, 2] if x > 1]", "[3, 2]"],
  ["[k for k in 10..1]", "[]"],
  ["[k for k in range(10, 1, -3)]", "[10, 7, 4, 1]"],
  ["{x^2 for x in -3..3}", "[0, 1, 4, 9]"],
  ["{3, 1, 2, 1}", "[1, 2, 3]"],
  ["{}", "[]"],
  ["{x,}", "[x]"],
  ["[3 in [1, 2, 3], 4 in 1..3, not 2 in {1,}]", "[true, false, true]"],
  ["xs = [5, 6, 7]\nxs[2..3]", "[6, 7]"],
  ["f(n) = [k^2 for k in 1..n if isprime(k)]\nf(10)", "[4, 9, 25, 49]"],
  ["g(n) = { c = 2; [c k for k in 1..n] }\ng(3)", "[2, 4, 6]"],
  ["[[k, x] for [k, x] in enumerate([a, b])]", "[[1, a], [2, b]]"],
  ["[c for c in \"abc\"]", "[a, b, c]"],
  // statements: if, for, while, break, continue, return
  ["s = 0\nfor k in 1..100 { s += k }\ns", "5050"],
  ["for k in 1..3 { t = k }\n[t, k]", "[3, k]"],
  ["x = 5\nif x > 3 { y = 1 } else { y = 2 }\ny", "1"],
  ["x = 1\nif x > 3 {\n  y = 1\n}\nelse {\n  y = 2\n}\ny", "2"],
  ["sign(x) = if x > 0 { 1 } else if x < 0 { -1 } else { 0 }\n[sign(-2), sign(0), sign(5)]", "[-1, 0, 1]"],
  ["sl(n) = { s = 0; for k in 1..n { s += k }; s }\nsl(100000)", "5000050000"],
  ["f(n) = {\n  s = 0\n  for k in 1..n {\n    if mod(k, 2) == 0 { continue }\n    if k > 7 { break }\n    s += k\n  }\n  s\n}\nf(100)", "16"],
  ["collatz(n) = {\n  steps = 0\n  while n != 1 {\n    n = if mod(n, 2) == 0 { n/2 } else { 3n + 1 }\n    steps += 1\n  }\n  steps\n}\ncollatz(27)", "111"],
  ["fp(n) = {\n  for k in n + 1..2n + 2 {\n    if isprime(k) { return k }\n  }\n}\nfp(1000)", "1009"],
  ["r(n) = { if n < 0 { return -1 }; n^2 }\n[r(-5), r(3)]", "[-1, 9]"],
  ["count(n) = { if n == 0 { return 0 }; return count(n - 1) }\ncount(100000)", "0"],
  ["fib(n) = {\n  [a, b] = [0, 1]\n  for k in 1..n { [a, b] = [b, a + b] }\n  a\n}\nfib(90)", "2880067194370816120"],
  ["sw(n) = { i = 0; while i < n { i += 1 }; i }\nsw(1000)", "1000"],
  ["for i in 1..2 { }\ni^2", "-1"],
  ["n = 0\nwhile true { n += 1; if n >= 10 { break } }\nn", "10"],
  ["m = 0\nfor a in 1..3 { for b in 1..3 { if b > a { break }; m += 1 } }\nm", "6"],
  ["v = [1, 2, 3]\nv[2] = 20\nv[-1] *= 2\nv", "[1, 20, 6]"],
  ["m = [[1, 2], [3, 4]]\nm[2, 1] += 10\nm", "[[1, 2], [13, 4]]"],
  ["[a, b] = [1, 2]\n[a, b] = [b, a]\n[a, b]", "[2, 1]"],
  ["h(xs) = { out = []; for x in xs { out = append(out, x^2) }; out }\nh([1, 2, 3])", "[1, 4, 9]"],
  ["h(xs) = { out = []; for x in xs { append(out, x^2) }; out }\nh([1, 2, 3])", "[1, 4, 9]"],
  ["xs = [1, 2]\nappend(xs, 3)\nxs", "[1, 2, 3]"],
  ["xs = [1]; ys = xs\nappend(xs, 2)\n[xs, ys]", "[[1, 2], [1]]"],
  ["xs = []\nfor k in 1..4 { xs.append(k); if k == 2 { ys = xs } }\n[xs, ys]", "[[1, 2, 3, 4], [1, 2]]"],
  ["f(n) = { xs = []; for k in 1..n { append(xs, k); if k == 2 { ys = xs } }; [xs, ys] }\nf(4)", "[[1, 2, 3, 4], [1, 2]]"],
  ["f() = { xs = [1]; gs = []; for k in 1..2 { append(xs, k); append(gs, t -> xs) }; [g(0) for g in gs] }\nf()", "[[1, 1], [1, 1, 2]]"],
  ["f() = { xs = []; for k in 1..3 { prepend(xs, k) }; xs }\nf()", "[3, 2, 1]"],
  ["m = [[1], [2]]\nappend(m[2], 3)\nm", "[[1], [2, 3]]"],
  ["nat() = { n = 1; while true { yield n; n += 1 } }\ntake(nat(), 5)", "[1, 2, 3, 4, 5]"],
  ["nat() = { n = 1; while true { yield n; n += 1 } }\nnat()", "iterator(nat())"],
  ["nat() = { n = 1; while true { yield n; n += 1 } }\nnat() |> select(isprime) |> map(p -> p^2) |> take(4)", "[4, 9, 25, 49]"],
  ["nat() = { n = 1; while true { yield n; n += 1 } }\nfirst(nat() |> drop(10))", "11"],
  ["up(n) = { for k in 1..n { yield k } }\nsum(up(100))", "5050"],
  ["up(n) = { for k in 1..n { yield k } }\n[x^2 for x in up(4) if x > 1]", "[4, 9, 16]"],
  ["up(n) = { for k in 1..n { yield k } }\nlist(enumerate(up(2)))", "[[1, 1], [2, 2]]"],
  ["sq(it) = { for x in it { yield x^2 } }\ntake(sq(sq(1..oo)), 3)", "[1, 16, 81]"],
  ["r(n) = { if n > 0 { for x in r(n - 1) { yield x }; yield n; for x in r(n - 1) { yield x } } }\nlist(r(3))", "[1, 2, 1, 3, 1, 2, 1]"],
  ["c() = { for x in 1..oo { yield x; yield -x } }\ntake(c(), 5)", "[1, -1, 2, -2, 3]"],
  ["f() = { for x in 1..oo { if x == 7 { return x } } }\nf()", "7"],
  ["g(it) = { s = 0; for x in it { s += x; if s > 10 { return x } } }\nup(n) = { for k in 1..n { yield k } }\ng(up(100))", "5"],
  ["for k in 1..oo { if k^2 > 50 { print(k); break } }", "8"],
  ["1..oo |> map(n -> n!) |> takewhile(f -> f < 1000) |> list", "[1, 2, 6, 24, 120, 720]"],
  ["takewhile(x -> x < 3, [1, 2, 3, 1])", "[1, 2]"],
  ["g = n -> { for k in 1..n { yield k^2 } }\nlist(g(3))", "[1, 4, 9]"],
  ["f(n) = { p = 1; for k in 1..n { p *= k }; p }\nf(25)", "15511210043330985984000000"],
  ["f(n) = { s = 0; for k in 1..n { s += 1/k }; s }\nf(4)", "25/12"],
  ["f(n) = { s = 0; for k in 1..n { s += k }; s }\nf(200000)", "20000100000"],
  ["f(x) = { for k in 1..3 { x = x^0 + x }; x }\nf(2.5)", "5.5"],
  ["f(x) = { for k in 1..3 { x = x + 1 }; x }\nf(t)", "t + 3"],
  ["f() = { s = 0.0; for k in 1..4 { s += sqrt(k - 2.0) }; s }\nf()", "2.4142135623731 + 1.0*I"],
  ["f(n) = { c = 0; while n != 1 { n = if mod(n, 2) == 0 { n/2 } else { 3n + 1 }; c += 1 }; c }\nf(27)", "111"],
  ["f() = { s = 0; for k in 1..100 { if k > 10 { break }; if mod(k, 2) == 0 { continue }; s += k }; s }\nf()", "25"],
  ["f(n) = { s = 0; for i in 1..n { for j in 1..i { s += mod(i*j, 7) } }; s }\nf(30)", "1211"],
  ["f(n) = [k^2 + 1 for k in 1..n if mod(k, 3) != 0]\nf(8)", "[2, 5, 17, 26, 50, 65]"],
  ["f(n) = [k^30 for k in 1..n]\nf(3)", "[1, 1073741824, 205891132094649]"],
  ["f(n) = [1/k for k in 1..n]\nf(3)", "[1, 1/2, 1/3]"],
  ["s = 0; for k in 1..100000 { s += k }\ns", "5000050000"],
  ["p = 1; for k in 1..25 { p *= k }\np", "15511210043330985984000000"],
  ["n = 27; c = 0; while n != 1 { n = if mod(n, 2) == 0 { n/2 } else { 3n + 1 }; c += 1 }\n[n, c]", "[1, 111]"],
  ["x = 1.0; for j in 1..10 { x = (x + 2/x)/2 }\nx", "1.4142135623731"],
  ["y = t; for k in 1..3 { y = y^2 }\ny", "t^8"],
  ["for k in 1..3 { z = k }\n[z, k]", "[3, k]"],
  ["sin = 2; for k in 1..2 { sin += 1 }\nsin", "4"],
  ["appended([1, 2], 3)", "[1, 2, 3]"],
  ["xs = [1]\nappended(xs, 2)\nxs", "[1]"],
  ["prepended([1, 2], 0)", "[0, 1, 2]"],
  ["f(n) = { xs = []; for k in 1..n { append(xs, k) }; length(xs) }\nf(50000)", "50000"],
  ["mk(n) = [t -> t + k for k in 1..n]\nmap(f -> f(10), mk(3))", "[11, 12, 13]"],
  ["sq(xs) = { s = 0; for x in xs { s += x^2 }; s }\nsq([a, b])", "a^2 + b^2"],
  ["q(n) = { t = [0, 0]; for k in 1..n { t[mod(k, 2) + 1] += k }; t }\nq(10)", "[30, 25]"],
  ["{ s = 0; for k in 1..4 { s += k }; s }", "10"],
  ["z = 10\n{ z = 1; z }\nz", "10"],
  // pipes and method calls
  ["[1, 2, 3] |> map(t -> t^2) |> sum", "14"],
  ["x^2 - 1 |> factor", "(x - 1)*(x + 1)"],
  ["sin(x) |> diff(x) |> integrate(x, 0, pi)", "0"],
  ["x^2 |> diff(_, x) |> _ + 1", "2*x + 1"],
  ["pi |> N(_, 20)", "3.1415926535897932385"],
  ["5 |> t -> t^2 |> t -> t + 1", "26"],
  ["range(10).select(isprime).sum", "17"],
  ["[3, 1, 2].sort.reverse", "[3, 2, 1]"],
  ["2.5.floor + 1.5.ceil", "4"],
  ["p = range(20)\n  .select(isprime)\n  |> map(t -> t^2)\np", "[4, 9, 25, 49, 121, 169, 289, 361]"],
  ["[1, 2, 3] |> fold((a, b) -> a + b, 10)", "16"],
  ["range(4) |> map(t -> 2t).reverse", "[8, 6, 4, 2]"],
  ["-3 |> _.abs + 1", "4"],
  ["{\n  a = [3, 1, 2]\n  .sort\n  a\n}", "[1, 2, 3]"],
  ["y = { a = 2; a b }\nb = 5\ny", "2*b"],
  ["2 |> nest(t -> t^2, 3)", "256"],
  ["1 |> while(t -> t < 100, t -> 2t)", "128"],
  ["[product([1, 2, 3, 4]), sum([a, b])]", "[24, a + b]"],
  // rounding to exact integers
  ["seq(floor(x^x), x, 4.81, 4.85, 0.01)", "[1910, 1960, 2011, 2063, 2117]"],
  ["[round(2.5), round(-2.5), trunc(-2.7), ceil(-2.5), floor(1e20)]", "[3, -3, -2, -2, 100000000000000000000]"],
  ["[floor(pi), floor(100 sqrt(2)), round(7/2)]", "[3, 141, 4]"],
  ["floor(log(8)/log(2))", "floor(log(8)/log(2))"],
  // nsolve: damped Newton, brackets, iteration limit
  ["s(x) = x^x\nnsolve(s(x) = 1998, x, 2)", "4.82743395909358"],
  ["nsolve(x^3 - x - 1, x, [1, 2])", "1.32471795724474"],
  ["nsolve(exp(x) = 1e6, x, 0)", "13.8155105579643"],
  // Found while writing the reference manual.
  ["tan(pi/12)", "2 - sqrt(3)"],
  ["sin(pi/5)", "sqrt(10 - 2*sqrt(5))/4"],
  ["gamma(-1/2)", "-2*sqrt(pi)"],
  ["(1/2)!", "sqrt(pi)/2"],
  ["erf(-x)", "-erf(x)"],
  ["atanh(1)", "oo"],
  ["total([[1,2],[3,4]])", "[4, 6]"],
  ["sort([[2,1],[1,3],[1,2]])", "[[1, 2], [1, 3], [2, 1]]"],
  ["select(v -> v == [1,2], [[1,2],[2,1]])", "[[1, 2]]"],
  ["sqrt(2) + 1.0", "2.4142135623731"],
  ["sum(1/k!, k, 0, oo)", "e"],
  ["diff(atan2(y, x), x)", "-y/(x^2 + y^2)"],
  ["abs(1 - pi)", "pi - 1"],
  ["sign(1 - sqrt(2))", "-1"],
  ["and(true, 2 > 1)", "true"],
  ["or(false, 1 > 2)", "false"],
  ["not(1 > 2)", "true"],
  ["series(log(x), x, 1, 3)", "(x - 1) - (x - 1)^2/2 + O((x - 1)^3)"],
  ["powmod(3, -1, 7)", "5"],
  ["mod([5, 7], 3)", "[2, 1]"],
  ["v = [1, 2]\nv[2] x", "2*x"],
  ["length(poles(1/(z^3 - z - 1), z))", "3"],
  ["contour_integral(1/(z^3 - z - 1), z, 0, 1)", "-1.47332380278347*I"],
  // A narrow peak in a wide interval, and a kink: adaptive Gauss–Kronrod.
  ["nintegrate(1/(1 + x^2), x, -1000, 1000)", "3.13959265425646"],
  ["nintegrate(1/(x^4 + 1), x, -200, 200)", "2.22144138574585"],
  ["nintegrate(exp(-(x - 300)^2), x, 0, 1000)", "1.77245385090552"],
  ["nintegrate(floor(x), x, 0, 5)", "10.0"],
  ["nintegrate(1/sqrt(x), x, 0, 1)", "2.0"],
  // Random numbers: reproducible after seed, and in range.
  ["seed(1)\nrandom()", "0.782634883023767"],
  ["seed(1)\na = random(0, 1, 3)\nseed(1)\nif(a == [random(), random(), random()], 1, 0)", "1"],
  ["x = random(2, 3, 1000);\n[min(x) >= 2, max(x) < 3]", "[true, true]"],
  ["length(randint(1, 6, [3, 4])[2])", "4"],
  ["if(sort(shuffle(range(20))) == range(20), 1, 0)", "1"],
  ["d = randint(1, 6, 6000);\nmin(map(k -> length(select(r -> r == k, d)), range(6))) > 900", "true"],
  ["length(random(0, 1, 10^5))", "100000"],
  ["r(t) = random(0, t)", "r(t) = (defined)"],
  // Calculus on a parameter: differentiate in it, then put its value in.
  ["df(x) = diff(x^3, x)\ndf(2.0)", "12.0"],
  ["df(x) = diff(x^3, x)\ndf(t^2)", "3*t^4"],
  ["map(v -> diff(x^2 y + y^3, v), [x, y])", "[2*x*y, x^2 + 3*y^2]"],
  ["g(x) = integrate(x^2, x)\ng(3)", "9"],
  // Infinite sums.
  ["sum(4/n^2, n, 1, oo)", "2*pi^2/3"],
  ["sum((-1)^(k + 1)/k^2, k, 1, oo)", "pi^2/12"],
  ["sum((-1)^(k + 1)/k, k, 1, oo)", "log(2)"],
  ["sum(1/(2k - 1)^2, k, 1, oo)", "pi^2/8"],
  ["sum(1/(2k + 1)^4, k, 0, oo)", "pi^4/96"],
  ["sum(4 (-1)^k/(2k + 1), k, 0, oo)", "pi"],
  // Big numbers: roots of large rationals and their values.
  ["sqrt(7/1234567890123456789012345)", "sqrt(8641975230864197523086415)/1234567890123456789012345"],
  ["N(sqrt(6 sum(1/k^2, k, 1, 1000)))", "3.14063805620594"],
  ["N(1000!/999!)", "1000.0"],
  // Syntax: a product after a factorial; infix and, or, not.
  ["3! 2", "12"],
  ["(2 + 1)! (1 + 1)", "12"],
  ["x = 3\nx > 1 and x < 5", "true"],
  ["x = 3\nx < 1 or not x == 3", "false"],
  ["if(1 > 2 or 2 > 1 and 3 > 4, 1, 0)", "0"],
  ["and(true, false)", "false"],
  // Lists and sets.
  ["range(10)[3..5]", "[3, 4, 5]"],
  ["range(10)[-2..-1]", "[9, 10]"],
  ["f(xs) = xs[2..-2]\nf(range(5))", "[2, 3, 4]"],
  ["p -> p[1..2]", "p -> p[1..2]"],
  ["[take(range(5), 2), take(range(5), -2), drop(range(5), 3), drop(range(5), -3)]", "[[1, 2], [4, 5], [4, 5], [1, 2]]"],
  ["zip([1, 2, 3], [a, b])", "[[1, a], [2, b]]"],
  ["[count([1, 2, 1], 1), count(range(100), isprime), count(range(10), t -> t > 7)]", "[2, 25, 3]"],
  ["position([a, b, a], a)", "[1, 3]"],
  ["[unique([3, 1, 3, 2]), tally([a, b, a])]", "[[3, 1, 2], [[a, 2], [b, 1]]]"],
  ["[any(isprime, [4, 6]), all(isprime, [2, 3]), any([]), all([])]", "[false, true, false, true]"],
  ["partition(range(5), 2, 1)", "[[1, 2], [2, 3], [3, 4], [4, 5]]"],
  ["sortby([-3, 1, -2], abs)", "[1, -2, -3]"],
  ["[argmax([3, 9, 2, 9]), argmin([3, 9, 2])]", "[2, 3]"],
  ["[differences([1, 4, 9]), accumulate([1, 2, 3]), rotate([1, 2, 3])]", "[[3, 5], [1, 3, 6], [2, 3, 1]]"],
  ["groupby(range(6), t -> mod(t, 2))", "[[1, [1, 3, 5]], [0, [2, 4, 6]]]"],
  ["[union([3, 1], [2, 1]), intersection([1, 2, 3], [2, 3, 4]), complement(range(5), [2, 4]), symdiff([1, 2], [2, 3])]", "[[1, 2, 3], [2, 3], [1, 3, 5], [1, 3]]"],
  ["[subset([1, 2], [2, 1, 3]), member(4, [1, 2])]", "[true, false]"],
  ["count(n, acc) = if(n == 0, acc, count(n - 1, acc + 1))\ncount(10, 0)", "10"],
  // Combinatorics.
  ["permutations([a, b, c])", "[[a, b, c], [a, c, b], [b, a, c], [b, c, a], [c, a, b], [c, b, a]]"],
  ["length(permutations(range(5), 3))", "60"],
  ["combinations(range(4), 2)", "[[1, 2], [1, 3], [1, 4], [2, 3], [2, 4], [3, 4]]"],
  ["subsets([a, b])", "[[], [a], [b], [a, b]]"],
  ["[length(tuples([0, 1], 4)), tuples([[a], [1, 2]]), cartesian([a], [1, 2])]", "[16, [[a, 1], [a, 2]], [[a, 1], [a, 2]]]"],
  ["[stirling1(5, 2), stirling2(10, 3), bell(10), catalan(10)]", "[-50, 9330, 115975, 16796]"],
  ["partitions(1000)", "24061467864032622473692149727991"],
  ["integer_partitions(6, 2)", "[[6], [5, 1], [4, 2], [3, 3]]"],
  ["[multinomial(1, 4, 4, 2), subfactorial(10), factorial2(9), factorial2(10)]", "[34650, 1334961, 945, 3840]"],
  ["[pochhammer(x, 3), falling_factorial(10, 3)]", "[x*(x + 1)*(x + 2), 720]"],
  ["[harmonic(10), harmonic(4, 2), harmonic(n)]", "[7381/2520, 205/144, harmonic(n)]"],
  ["continued_fraction(415/93)", "[4, 2, 6, 7]"],
  ["continued_fraction(pi, 6)", "[3, 7, 15, 1, 292, 1]"],
  ["continued_fraction(sqrt(7), 9)", "[2, 1, 1, 1, 4, 1, 1, 1, 4]"],
  ["continued_fraction(0.1)", "[0, 10]"],
  ["convergents(pi, 4)", "[3, 22/7, 333/106, 355/113]"],
  ["from_continued_fraction([4, 2, 6, 7])", "415/93"],
  ["[rationalize(0.333333333333333), rationalize(pi, 1/100), rationalize(N(pi))]", "[1/3, 22/7, 3.14159265358979]"],
  ["[from_digits([1, 0, 1], 2), to_base(255, 16), from_base(\"FF\", 16)]", "[5, ff, 255]"],
  ["[mean([1, 2, 3, 4]), median([3, 1, 4, 1]), mode([1, 2, 2, 3, 3])]", "[5/2, 2, [2, 3]]"],
  ["[variance([1, 2, 3, 4]), stdev([2, 4, 4, 4, 5, 5, 7, 9])]", "[5/3, 4*sqrt(14)/7]"],
  ["[quantile(range(10), [0.1, 0.9]), quartiles(range(10))]", "[[1.9, 9.1], [13/4, 11/2, 31/4]]"],
  ["[covariance([1, 2, 3], [2, 4, 7]), correlation([1, 2, 3, 4], [1, 3, 2, 4])]", "[5/2, 4/5]"],
  ["[geometric_mean([1, 2, 4]), harmonic_mean([1, 2, 4]), standardize([1, 2, 3])]", "[2, 12/7, [-1, 0, 1]]"],
  ["fit([[1, 2], [2, 4], [3, 5], [4, 4], [5, 5]], 1, x)", "3*x/5 + 11/5"],
  ["fit([[0, 1.0], [1, 2.7], [2, 7.4], [3, 20.1]], 2, x)", "2.75*x^2 - 2.05*x + 1.25"],
  ["bin_counts([0.1, 0.5, 0.9, 1.2], [0, 2, 0.5])", "[1, 2, 1, 0]"],
  ["pdf(normal(0, 1), x)", "sqrt(2)/(2*sqrt(pi)*exp(x^2/2))"],
  ["[cdf(poisson(2), 3), pdf(binomial_distribution(10, 1/2), 5), cdf(uniform(0, 4), 1)]", "[19/(3*exp(2)), 63/256, 1/4]"],
  ["[quantile(normal(0, 1), 0.975), quantile(exponential(2), 1/2)]", "[1.95996398454005, log(2)/2]"],
  ["[mean(poisson(l)), variance(uniform(a, b)), stdev(normal(m, s))]", "[l, (b - a)^2/12, s]"],
  ["seed(3); length(select(t -> t >= 0 and t <= 20, random(poisson(5), 100)))", "100"],
  ["[zeta(2), zeta(-3), zeta(0), zeta(3)]", "[pi^2/6, 1/120, -1/2, zeta(3)]"],
  ["N(zeta(3), 20)", "1.2020569031595942854"],
  ["[digamma(1), digamma(1/2), polygamma(1, 1), polygamma(2, 1)]", "[-euler_gamma, -2*log(2) - euler_gamma, pi^2/6, -2*zeta(3)]"],
  ["[beta(2, 3), beta(1/2, 1/2), lambertw(2 exp(2)), lambertw(-1/E)]", "[1/12, pi, 2, -1]"],
  ["N(lambertw(1), 20)", "0.56714329040978387300"],
  ["N([Si(1), Ci(1), Ei(1), li(2)], 15)", "[0.946083070367183, 0.337403922900968, 1.89511781635594, 1.04516378011749]"],
  ["N([elliptic_k(1/2), elliptic_e(1/2)], 15)", "[1.85407467730137, 1.35064388104768]"],
  ["N([besselj(0, 1), bessely(0, 1), besseli(0, 1), besselk(0, 1)], 15)", "[0.765197686557967, 0.0882569642156770, 1.26606587775201, 0.421024438240708]"],
  ["N([bessely(2, 3), besselk(3, 1)], 15)", "[-0.160400393484924, 7.10126282473794]"],
  ["N(erfc(10), 10)", "2.088487584e-45"],
  ["N(euler_gamma, 30)", "0.577215664901532860606512090082"],
  ["besselj(1/2, x)", "sqrt(2)*sin(x)*sqrt(1/(pi*x))"],
  ["[diff(lambertw(x), x), diff(besselj(0, x), x), diff(Si(x), x)]", "[lambertw(x)/(x*(lambertw(x) + 1)), -besselj(1, x), sin(x)/x]"],
  ["[integrate(sin(x)/x, x), integrate(exp(x)/x, x), integrate(1/log(x), x)]", "[Si(x), Ei(x), li(x)]"],
  ["[integrate(sin(x)/x, x, 0, oo), sum(1/k^3, k, 1, oo), harmonic(oo, 5)]", "[pi/2, zeta(3), zeta(5)]"],
  ["[bernoulli(10), zeta(0.5)]", "[5/66, -1.46035450880959]"],
  ["N(pi, 50)", "3.1415926535897932384626433832795028841971693993751"],
  ["N([E, sqrt(2), log(2)], 20)", "[2.7182818284590452354, 1.4142135623730950488, 0.69314718055994530942]"],
  ["N(exp(pi sqrt(163)) - 262537412640768744, 6)", "-7.49927e-13"],
  ["N(exp(I pi/3), 10)", "0.5000000000 + 0.8660254038*I"],
  ["N(x + 1/3, 8)", "x + 0.33333333"],
  ["N(pi, 20)^2", "9.8696044010893586191"],
  ["N(pi, 20) + 0.5", "3.64159265358979"],
  ["[N(pi, 20) > 3, N(pi, 20) < 3]", "[true, false]"],
  ["floor(N(pi, 30)*10^20)", "314159265358979323846"],
  ["round(-N(E, 25)*10^20)", "-271828182845904523536"],
  ["N(sin(10^30), 20)", "-0.090116901912138058030"],
  ["N(atan(1)*4 - pi, 20)", "0"],
  // An index into an unknown list prints as an index.
  ["p -> p[1] + p[2]", "p -> p[1] + p[2]"],
];

const errors = [
  ['1 +', /unexpected end of input/],
  ['{ pi = 3; 1 }', /cannot assign to the constant 'pi'/],
  ['{ a = 1', /expected '}'/],
  ['x |> 3', /right side of \|>/],
  ['2 |> (a, b) -> a + b', /one argument/],
  ['x.', /function name after '.'/],
  ['break', /break outside a loop/],
  ['continue', /continue outside a loop/],
  ['return 1', /return outside a function/],
  ['g(x) = { break }\ng(1)', /break outside a loop/],
  ['for x in 3 { }', /not a list, a range or an iterator/],
  ['f() = { yield 1; yield [1, 2][5] }\nlist(f())', /out of range/],
  ['yield 3', /yield is only possible in the body of a function/],
  ['length(1..oo)', /length: the iterator gives more than 1000000 values; take/],
  ['f() = { i = 0; while true { i += 1 }; i }\nf()', /while: still running after 1000000 steps/],
  ['w = 0; while true { w += 1 }', /while: still running after 1000000 steps/],
  ['for [a, b] in [1, 2] { }', /cannot split 1 into 2 values/],
  ['[a, b] = [1, 2, 3]', /cannot split/],
  ['while x { }', /neither true nor false/],
  ['maxsteps(10)\nn = 0\nwhile true { n += 1 }', /still running after 10 steps/],
  ['i = 3', /constant 'i'/],
  ['{ pi = 3 }', /constant 'pi'/],
  ['for in xs { }', /variable name after 'for'/],
  ['for x xs { }', /expected 'in'/],
  ['if x > 1 y', /expected '\{' to start the body/],
  ['solve(x, 1)', /must be a symbol/],
  ['det([[1, 2]])', /square matrix/],
  ['f(n) = f(n + 1)\nf(1)', /made 1000000 tail calls/],
  ['f(n) = 1 + f(n + 1)\nf(1)', /recursion too deep/],
  ['maxsteps(10)\nloop(n) = if(n == 0, 0, loop(n - 1))\nloop(30)', /made 10 tail calls/],
  ['while(t -> t > 0, t -> t + 1, 1, 50)', /still running after 50 steps/],
  ['fold(max, [])', /needs an initial value/],
  ['[1, 2][5]', /out of range/],
  ['cholesky([[1, 2], [2, 1]])', /not positive definite/],
  ['diagonalize([[1, 1], [0, 1]])', /not diagonalizable/],
  ['linsolve([[1, 1], [1, 1]], [1, 2])', /no solution/],
  ['poles(1/sin(z), z)', /infinitely many zeros/],
  ['modinv(2, 4)', /./],
  ['nsolve(x^x = 1998, x, 2, 3)', /did not converge in 3 iterations/],
  ['nsolve(x^2 + 1, x, 1)', /stuck near x = 0/],
  ['nsolve(x^2 - 2, x, [5, 10])', /needs a sign change/],
  ['root(8, 0)', /0-th root is undefined/],
  ['normal(0, -1)', /must be positive/],
  ['variance([1])', /at least 2 values/],
  ['median([x, 1])', /real numbers/],
  ['fit([[0, 1], [1, 2]], 2, x)', /at least 3 points/],
  ['pdf(3, x)', /expects a distribution/],
  ['random(normal(m, 1))', /must be numbers/],
  ['to_base(10, 1)', /between 2 and 36/],
  ['from_base("12", 2)', /not a digit in base 2/],
  ['continued_fraction(I)', /not a real number/],
  ['N(gamma(1 + I), 20)', /only elementary functions take complex values/],
  ['zeta(x, 2)', /expects/],
  ['N(lambertw(-1), 10)', /below -1\/e/],
  ['polygamma(1/2, x)', /integer n >= 0/],
  ['N(pi, 0)', /digits/],
  ['floor(N(pi, 10)*10^20)', /only 10 are known/],
  ['nintegrate(a x, x, 0, 1)', /depends on a besides x/],
  ['randint(5, 1)', /range 5..1 is empty/],
  ['random(0, 1, -1)', /non-negative integer/],
  ['range(5)[2..9]', /out of range/],
  ['take(x, 2)', /expects a list/],
  ['permutations(range(10))', /at most 200000/],
  ['stirling2(-1, 2)', /negative/],
  ['catalan(1.5)', /not an integer/],
  ['partition(range(5), 0)', /positive/],
  ['all(t -> t, [x])', /neither true nor false/],
  ['seed(1.5)', /seed expects an integer/],
];

let failed = 0;
// Long lists are shown shortened; the value stays whole.
{
  K.kernel_reset();
  const out = JSON.parse(K.kernel_eval('x = range(10^4)\nlength(x)')).outputs;
  if (!/⋯ 9910 more ⋯/.test(out[0].text) || out[0].mathml.length > 20000 || out[1].text !== '10000') {
    failed++;
    console.log('FAIL long lists are not shortened in outputs');
  }
}
const t0 = performance.now();
for (const [src, want] of cases) {
  K.kernel_reset();
  const res = JSON.parse(K.kernel_eval(src));
  const last = res.outputs[res.outputs.length - 1];
  const got = res.error ? 'ERROR ' + res.error.message : last ? last.text : '(none)';
  if (got !== want) { failed++; console.log(`FAIL ${JSON.stringify(src)}\n  want ${want}\n  got  ${got}`); }
  if (last && !res.error && !last.mathml?.startsWith('<math') && last.kind !== 'string') {
    failed++; console.log(`FAIL ${JSON.stringify(src)}: no MathML`);
  }
}
for (const [src, re] of errors) {
  K.kernel_reset();
  const res = JSON.parse(K.kernel_eval(src));
  if (res.ok || !re.test(res.error?.message ?? '')) { failed++; console.log(`FAIL ${JSON.stringify(src)}: expected error ${re}, got ${JSON.stringify(res.error)}`); }
}
// Plot data and the protocol helpers.
K.kernel_reset();
const plot = JSON.parse(K.kernel_eval('plot([sin(x), 1/x], x, -1, 1)')).outputs[0];
if (plot?.kind !== 'plot' || plot.plot.series.length !== 2 || plot.plot.series[0].ys.length !== 601) { failed++; console.log('FAIL plot output'); }
const re = JSON.parse(K.kernel_plot('sin(x)', 'x', 0, Math.PI));
if (Math.abs(re.series[0].ys[300] - 1) > 1e-9) { failed++; console.log('FAIL kernel_plot resampling'); }
const an = JSON.parse(K.kernel_analyze('a = b + c\ng(t) = t + a\nseq(k, k, 1, n)'));
if (JSON.stringify(an) !== JSON.stringify({ defs: ['a', 'g'], uses: ['b', 'c', 'a', 'seq', 'n'] })) { failed++; console.log('FAIL analyze', JSON.stringify(an)); }
if (!JSON.parse(K.kernel_complete('fact')).includes('factor')) { failed++; console.log('FAIL complete'); }

// Checked derivations: the structure of derive, goal and assume outputs.
let deriveChecks = 0;
const expectD = (name, ok) => { deriveChecks++; if (!ok) { failed++; console.log(`FAIL derivation: ${name}`); } };
{
  K.kernel_reset();
  const res = JSON.parse(K.kernel_eval('goal (x+1)^2 - (x-1)^2 = 4x\nderive (x+1)^2 - (x-1)^2\n  = x^2 + 2x + 1 - (x^2 - 2x + 1)   by expand\n  = 4x'));
  const d = res.outputs.find((o) => o.kind === 'derive');
  expectD('verdicts of a correct chain', d && d.steps.map((s) => s.verdict).join() === 'proved,proved');
  expectD('steps keep their lines and hints', d && d.steps[0].line === 3 && d.steps[0].hint === 'expand' && d.steps[1].line === 4);
  expectD('steps are shown as written', d && d.steps[0].expr.text === 'x^2 + 2*x + 1 - (x^2 - 2*x + 1)' && d.start.mathml.startsWith('<math'));
  expectD('goal reached', res.goals?.[0]?.status === 'reached' && res.outputs[0].kind === 'goal' && res.outputs[0].status === 'reached');

  K.kernel_reset();
  const w = JSON.parse(K.kernel_eval('derive sqrt(x^2) = x')).outputs[0].steps[0];
  expectD('wrong step with a counterexample', w.verdict === 'wrong' && w.at[0].name === 'x' && w.left.mathml.startsWith('<math') && w.right.text === '-1');
  expectD('suggested fact', w.suggest.map((f) => f.source).join() === 'x >= 0');

  K.kernel_reset();
  const a = JSON.parse(K.kernel_eval('assume x >= 0\nderive sqrt(x^2) = x'));
  expectD('assume output', a.outputs[0].kind === 'assume' && a.outputs[0].facts[0].source === 'x >= 0');
  expectD('step proved with the assumption', a.outputs[1].steps[0].verdict === 'proved' && a.outputs[1].steps[0].used[0].text === 'x >= 0');

  K.kernel_reset();
  const c = JSON.parse(K.kernel_eval('goal sin(x)^2 = 1 - cos(x)^2\nderive sin(x)^2\n  = sin(x)^2 + cos(x)^2 - cos(x)^2'));
  expectD('goal open with gap 0 and a closing step', c.goals[0].status === 'open' && c.goals[0].gap.text === '0' && c.goals[0].close_text === '1 - cos(x)^2');

  K.kernel_reset();
  const k = JSON.parse(K.kernel_check('x = 3\nr = derive (a+b)^2 = a^2 + 2a b + b^2'));
  expectD('kernel_check checks the derivation', k.outputs.length === 1 && k.outputs[0].kind === 'derive' && k.outputs[0].steps[0].verdict === 'proved');
  expectD('kernel_check assigns nothing', JSON.parse(K.kernel_eval('x')).outputs[0].text === 'x' && JSON.parse(K.kernel_eval('r')).outputs[0].text === 'r');

  K.kernel_reset();
  const r = JSON.parse(K.kernel_eval('r = derive (a+b)^2 = a^2 + 2a b + b^2'));
  const by = JSON.parse(K.kernel_eval('derive (a+b)^2 (a-b)^2 = (a^2-b^2)^2 by r')).outputs[0].steps[0];
  expectD('named result stored and cited', r.outputs[0].stored === true && by.verdict === 'proved');

  K.kernel_reset();
  const h = JSON.parse(K.kernel_eval('h = hold(integrate(x e^x, x))\nrelease(h)'));
  expectD('hold and release', h.outputs[1].text === 'x*exp(x) - exp(x)');

  for (const [src, re] of [
    ['goal x + 1', /goal expects a relation/],
    ['{ derive x = x }', /derive/],
    ['derive x^2 = 4 <=> x = 2 = 3', /<=>/],
  ]) {
    K.kernel_reset();
    const e = JSON.parse(K.kernel_eval(src));
    expectD(`error for ${src}`, !e.ok && re.test(e.error?.message ?? ''));
  }
}

// Documentation coverage: every name the evaluator dispatches on is documented
// and completable, every documented name exists, and every example runs.
const docs = JSON.parse(K.kernel_docs());
const documented = new Map();
for (const d of docs) for (const n of [d.name, ...d.aliases]) documented.set(n, d);
const srcNames = new Set();
const srcDir = new URL('../src/lang/', import.meta.url);
for (const f of readdirSync(srcDir)) {
  if (!/^(builtins.*|eval)\.mbt$/.test(f)) continue;
  for (const line of readFileSync(new URL(f, srcDir), 'utf8').split('\n')) {
    // Heads of match arms: "a" | "b" =>, possibly spread over several lines.
    if (/^\s{4,8}(\| )?"[^"\s]+"( \| "[^"\s]+")*( \|)?( if .*)?( =>.*)?$/.test(line)) {
      for (const m of line.matchAll(/"([^"\s]+)"/g)) if (/^[\p{L}_∞]/u.test(m[1])) srcNames.add(m[1]);
    }
  }
}
const internal = new Set(['x']); // not a builtin: a symbol in a helper's match
const viaExpr = new Set(['binomial', 'atan2']); // evaluated by the expr package
srcNames.add('if'); // handled by the evaluator itself (lazy, and in tail position)
let docFails = 0;
for (const n of srcNames) {
  if (internal.has(n)) continue;
  if (!documented.has(n)) { docFails++; console.log(`FAIL undocumented builtin ${n}`); }
}
const completions = new Set(JSON.parse(K.kernel_complete('')));
for (const n of documented.keys()) {
  if (!srcNames.has(n) && !viaExpr.has(n)) { docFails++; console.log(`FAIL documented but unknown: ${n}`); }
  if (!completions.has(n)) { docFails++; console.log(`FAIL not completable: ${n}`); }
}
for (const d of docs) {
  K.kernel_reset();
  const res = JSON.parse(K.kernel_eval(d.example));
  if (!res.ok) { docFails++; console.log(`FAIL example of ${d.name}: ${d.example}: ${res.error.message}`); }
  const help = JSON.parse(K.kernel_eval(`help(${d.name})`));
  if (!help.ok || !help.outputs[0].text.startsWith(d.sig)) { docFails++; console.log(`FAIL help(${d.name})`); }
}
if (docFails) failed++;
console.log(`documentation: ${docs.length} entries, ${documented.size} names, ${srcNames.size - internal.size} builtins in the evaluator`);

const total = cases.length + errors.length + 5 + deriveChecks;
console.log(`${total - failed}/${total} passed in ${Math.round(performance.now() - t0)} ms`);
process.exit(failed ? 1 : 0);
