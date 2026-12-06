# cas

A computer algebra system written in [MoonBit](https://www.moonbitlang.com/), with a browser notebook and a terminal REPL.

- **No runtime dependencies.** The kernel uses only the MoonBit core library. The notebook is plain HTML, CSS and JavaScript: math is rendered with native MathML, plots with a canvas, and the kernel runs in a Web Worker.
- **Small.** The compiled kernel is about 1.4 MB of JavaScript, or 150 KB gzipped.
- **Exact.** Integers have arbitrary precision, fractions stay exact, and radicals and constants like π stay symbolic until you ask for `N(...)`.

```
› factor(x^6 - 1)
(x - 1)*(x + 1)*(x^2 + x + 1)*(x^2 - x + 1)
› integrate(1/(x^3 + 1), x)
sqrt(3)*atan(sqrt(3)*(2*x - 1)/3)/3 + log(x + 1)/3 - log(x^2 - x + 1)/6
› sum(1/k^2, k, 1, oo)
pi^2/6
› eigenvals([[2, 1], [1, 2]])
[3, 1]
```

## Getting started

You need the MoonBit toolchain ([install guide](https://www.moonbitlang.com/download)) and Node.js 18 or later.

```bash
./scripts/build.sh          # compile the kernel to web/kernel.js
```

```bash
node scripts/serve.mjs      # notebook at http://localhost:8080/
```

```bash
node scripts/repl.mjs       # interactive terminal REPL
```

The REPL also runs files (`node scripts/repl.mjs file.cas`) and piped input. The `web/` folder is a static site: after building, you can host it anywhere, for example on GitHub Pages. It needs to be served over HTTP, because browsers do not start module workers from `file://` pages.

## The notebook

- **Shift+Enter** runs a cell and moves to the next one. **Ctrl+Enter** runs it and stays. **Alt+Enter** runs it and inserts a new cell below.
- **Tab** or **Ctrl+Space** completes function and variable names.
- **Reactive updates.** When you re-run a cell that assigns a variable, the cells that use that variable re-run too. You can turn this off with *Auto-update*.
- **Stop** ends a long computation by restarting the worker. The cells that ran before it are then replayed to restore your variables.
- Click a result to see it as plain text. Hover over a result to copy it as text or LaTeX.
- Drag a plot to pan, scroll to zoom, and double-click to reset. Plots are resampled when you zoom.
- Text cells support simple Markdown, with math between `$...$`.
- The notebook is saved in your browser as you type. **Share link** puts the whole notebook, compressed, into a URL. **Save** and **Open…** use `.json` files.

## The language

```
x = 3                    # assignment (also x := 3)
f(x) = x^2 + 1           # function definition
g = t -> sin(t)^2        # lambda; (a, b) -> a*b for several parameters
solve(x^2 = 4, x)        # inside an expression, = builds an equation (== also works)
[1, 2, 3][1]             # lists are indexed from 1
M = [[1, 2], [3, 4]]     # matrices are lists of rows: M*M, M^-1, M'
2x + 3(x + 1)            # implicit multiplication
expand((a + b)^3);       # a trailing ; hides the result
```

At the start of a statement, `name = ...` and `f(x) = ...` assign. Anywhere else, `=` builds an equation. Use `clear(x)` to make a name symbolic again. The constants are `pi`, `e` (also `E`), `I` and `oo`.

### Functions

| Area | Functions |
| --- | --- |
| Algebra | `expand` `factor` `simplify` `cancel` `together` `apart` `sqf` `trigsimp` `expand_trig` `expand_log` `logcombine` `powsimp` `numer` `denom` `subs` |
| Polynomials | `gcd` `lcm` `degree` `coeffs` `coeff` `quo` `rem` `divide` `resultant` `discriminant` `roots` |
| Calculus | `diff` `integrate` `nintegrate` `limit` `series` `sum` `product` |
| Equations | `solve` (equations and systems) `nsolve` |
| Linear algebra | `det` `inv` `transpose` `rref` `rank` `nullspace` `trace` `charpoly` `eigenvals` `eigenvects` `identity` `zeros` `ones` `dot` `cross` `norm` |
| Numbers | `N` `factorint` `isprime` `nextprime` `mod` `powmod` `binomial` `n!` `re` `im` `conjugate` `arg` |
| Lists | `seq` `range` `map` `select` `length` `first` `last` `rest` `reverse` `sort` `flatten` `join` `total` `max` `min` |
| Other | `if` `plot` `latex` `clear` |

The notebook's **Help** panel describes each function with an example you can run.

## How it works

```
src/
  num/      Integer (machine int or BigInt), Rational, primes, factoring
  expr/     expression trees in canonical form; text, LaTeX and MathML output
  poly/     recursive dense polynomials, gcd, square-free and full factoring, partial fractions
  calc/     derivatives, series, limits, integrals, sums, simplification
  solve/    equations and systems, numerical roots, linear algebra
  lang/     parser and evaluator for the notebook language
  kernel/   JSON protocol exported to JavaScript
web/        notebook (app.js), plots (plot.js), worker (worker.js)
scripts/    build, static server, REPL, tests
```

- **Canonical forms.** Building an expression puts it in a canonical form: sums and products are flattened and sorted, like terms are collected, and numbers are folded. Expressions that differ only in the order of their terms are therefore structurally equal, which makes comparison cheap. Deeper rewriting, such as expanding products, happens only when you ask for it.
- **Polynomials** use a recursive dense representation, like Maxima's CRE. The gcd uses primitive polynomial remainder sequences. Factoring over the rationals uses Yun's square-free decomposition, then Cantor–Zassenhaus modulo a prime, Hensel lifting and recombination of factors. Multivariate polynomials go through Kronecker substitution. Modular arithmetic uses primes below 2^26, so that products stay exact in JavaScript doubles.
- **Integration** tries, in order: a table of integrals, linearity, rational functions (partial fractions, giving logarithms and arctangents), substitution, trigonometric rewriting through complex exponentials, and integration by parts in LIATE order. Definite integrals evaluate the antiderivative with limits at the endpoints. Every result in the test suite is verified by differentiating it.
- **Limits** use series expansion at the point, rules for growth at infinity and L'Hôpital's rule. They then check the answer numerically on each side.
- **Numerics** use tanh-sinh quadrature, Aberth's method for all polynomial roots, and Newton's method with a secant fallback.

## Tests

```bash
moon test                         # unit tests of each MoonBit package
```

```bash
node scripts/e2e.mjs              # 100+ end-to-end checks of the compiled kernel
```

```bash
node scripts/browser-check.cjs    # drives the notebook in Chromium (needs Playwright)
```

## Limitations

- Symbols are treated as complex in general, but `re`, `im` and `exp_to_trig` assume that symbols are real. There is no system of assumptions such as `x > 0`.
- `integrate` is heuristic rather than a full Risch algorithm. It returns the integral unevaluated when it finds no antiderivative, for example for `1/(x^4 + 1)`, whose denominator only factors over an algebraic extension.
- `solve` handles polynomials up to degree 4 in radicals, equations that reduce to them, and systems through resultants and linear algebra. For anything else, use `nsolve` or `roots`.
- Floating-point numbers are IEEE doubles. There is no arbitrary-precision floating point.
