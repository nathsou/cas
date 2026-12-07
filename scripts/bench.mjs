// Benchmarks of the kernel (node scripts/bench.mjs [filter] [--kernel path]).
// Each case runs in a fresh session; the time is the median of several runs.
const args = process.argv.slice(2);
const ki = args.indexOf('--kernel');
const kernelPath = ki >= 0 ? args.splice(ki, 2)[1] : '../web/kernel.js';
const filter = args[0] ? new RegExp(args[0]) : null;
const K = await import(new URL(kernelPath, import.meta.url));

export const cases = [
  ['expand', 'expand((x + y + z + 1)^12)'],
  ['factor', 'factor(expand((x^3 + 2x + 1)(x^4 - x + 3)(x^5 + x^2 - 7)(x^2 + 1)))'],
  ['factor-multi', 'factor(expand((x + y)^3 (x - 2y + 1)^2 (x y + 3)))'],
  ['factor-kronecker', 'factor(expand((x^2 + y^2 + 1)^3 + x^2 y^2 + 2))'],
  ['factor-3vars', 'factor((a^2 + b^2)^3 + c^2 + 1)'],
  ['factor-deg60', 'factor(x^60 - 1)'],
  ['factor-swinnerton', 'factor(expand((x - sqrt(2) - sqrt(3) - sqrt(5))(x - sqrt(2) - sqrt(3) + sqrt(5))(x - sqrt(2) + sqrt(3) - sqrt(5))(x - sqrt(2) + sqrt(3) + sqrt(5))(x + sqrt(2) - sqrt(3) - sqrt(5))(x + sqrt(2) - sqrt(3) + sqrt(5))(x + sqrt(2) + sqrt(3) - sqrt(5))(x + sqrt(2) + sqrt(3) + sqrt(5))))'],
  ['gcd', 'gcd(expand((x + 1)^8 (x - 3)^5 (x^2 + 2)), expand((x + 1)^5 (x - 3)^7 (x^2 - 2)))'],
  ['integrate', 'integrate(x^3 exp(x) sin(x), x)'],
  ['integrate-rational', 'integrate((x^4 + 3x + 1)/((x - 1)^2 (x^2 + 1)(x + 2)), x)'],
  ['series', 'series(tan(x), x, 0, 14)'],
  ['limit', 'limit((sin(x) - x + x^3/6)/x^5, x, 0)'],
  ['solve', 'solve(x^4 - 10x^2 + 1 = 0, x)'],
  ['det-symbolic', 'det(matrix(5, 5, (i, j) -> (x + i)^(j - 1)))'],
  ['inverse', 'inv(matrix(6, 6, (i, j) -> 1/(i + j - 1)))'],
  ['eigenvects', 'eigenvects([[2, 1, 0], [1, 3, 1], [0, 1, 4]])'],
  ['factorial', 'length(digits(3000!))'],
  ['fibonacci', 'length(digits(fibonacci(50000)))'],
  ['factorint', 'factorint(2^67 - 1)'],
  ['primes', 'length(primes(1, 200000))'],
  ['nextprime', 'nextprime(10^40)'],
  ['simplify', 'simplify((sin(x)^2 + cos(x)^2)^3 + (x^2 - 1)/(x - 1))'],
  ['sum', 'sum(k^4 + 2k, k, 1, n)'],
  ['tail-loop', 'count(n, acc) = if(n == 0, acc, count(n - 1, acc + 1))\ncount(100000, 0)'],
  ['recursion', 'fib(n) = if(n < 2, n, fib(n - 1) + fib(n - 2))\nfib(18)'],
  ['fib-22', 'fib(n) = if(n < 2, n, fib(n - 1) + fib(n - 2))\nfib(22)'],
  ['float-loop', 'step(x, n, acc) = if(n == 0, acc, step(x, n - 1, acc + sin(x n)))\nstep(0.1, 20000, 0.0)'],
  ['closure-map', 'scale(k) = t -> k t^2 + 1\ntotal(map(scale(3), range(20000)))'],
  ['fold', 'fold((a, b) -> a + b^2, range(20000), 0)'],
  ['map', 'total(map(t -> t^2 + 1, range(20000)))'],
  ['seq', 'total(seq(k^2, k, 1, 20000))'],
  ['parse', 'N(' + Array.from({ length: 300 }, (_, i) => `${i}*x^${i % 7}`).join(' + ').replace(/x/g, '2') + ')'],
];

const runs = Number(process.env.RUNS ?? 5);
let total = 0;
const results = {};
for (const [name, src] of cases) {
  if (filter && !filter.test(name)) continue;
  const times = [];
  let out;
  for (let r = 0; r < runs; r++) {
    K.kernel_reset();
    const t0 = performance.now();
    out = JSON.parse(K.kernel_eval(src));
    times.push(performance.now() - t0);
  }
  times.sort((a, b) => a - b);
  const med = times[times.length >> 1];
  total += med;
  results[name] = med;
  const last = out.error ? 'ERROR ' + out.error.message : out.outputs.at(-1)?.text ?? '';
  console.log(`${name.padEnd(20)} ${med.toFixed(1).padStart(9)} ms   ${last.slice(0, 50)}`);
}
console.log(`${'total'.padEnd(20)} ${total.toFixed(1).padStart(9)} ms`);
if (process.env.BENCH_JSON) (await import('node:fs')).writeFileSync(process.env.BENCH_JSON, JSON.stringify(results));
