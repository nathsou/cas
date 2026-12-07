// End-to-end checks of the compiled kernel (node scripts/e2e.mjs).
// Each case runs in a fresh session; the last output's text must match.
import * as K from '../web/kernel.js';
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
];

const errors = [
  ['1 +', /unexpected end of input/],
  ['solve(x, 1)', /must be a symbol/],
  ['det([[1, 2]])', /square matrix/],
  ['f(n) = f(n + 1)\nf(1)', /recursion depth/],
  ['[1, 2][5]', /out of range/],
  ['cholesky([[1, 2], [2, 1]])', /not positive definite/],
  ['diagonalize([[1, 1], [0, 1]])', /not diagonalizable/],
  ['linsolve([[1, 1], [1, 1]], [1, 2])', /no solution/],
  ['poles(1/sin(z), z)', /infinitely many zeros/],
  ['modinv(2, 4)', /./],
];

let failed = 0;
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

const total = cases.length + errors.length + 5;
console.log(`${total - failed}/${total} passed in ${Math.round(performance.now() - t0)} ms`);
process.exit(failed ? 1 : 0);
