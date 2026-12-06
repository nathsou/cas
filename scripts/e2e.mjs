// End-to-end checks of the compiled kernel (node scripts/e2e.mjs).
// Each case runs in a fresh session; the last output's text must match.
import * as K from '../web/kernel.js';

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
];

const errors = [
  ['1 +', /unexpected end of input/],
  ['solve(x, 1)', /must be a symbol/],
  ['det([[1, 2]])', /square matrix/],
  ['f(n) = f(n + 1)\nf(1)', /recursion depth/],
  ['[1, 2][5]', /out of range/],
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

const total = cases.length + errors.length + 4;
console.log(`${total - failed}/${total} passed in ${Math.round(performance.now() - t0)} ms`);
process.exit(failed ? 1 : 0);
