# cas

A computer algebra system written in [MoonBit](https://www.moonbitlang.com/), with a browser notebook and a terminal REPL.

**Try it: [nathsou.github.io/cas](https://nathsou.github.io/cas/)**

- **No runtime dependencies.** The kernel uses only the MoonBit core library. The notebook is plain HTML, CSS and JavaScript: math is rendered with native MathML, plots with a canvas, and the kernel runs in a Web Worker.
- **Small.** The compiled kernel is about 1.9 MB of JavaScript, or 195 KB gzipped.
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
› contour_integral(1/sin(z), z, 0, 4)
-2*I*pi
› primepi(10^10)
455052511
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

The REPL also runs files (`node scripts/repl.mjs file.cas`) and piped input.

## Hosting

After building, `web/` is a static site with only relative paths, so it can be served from any folder of any web server. It needs HTTP, because browsers do not start module workers from `file://` pages.

The workflow in [`.github/workflows/pages.yml`](.github/workflows/pages.yml) publishes the notebook to GitHub Pages on every push to `main`. It installs the pinned MoonBit toolchain, runs the unit tests, builds the kernel, runs the end-to-end tests, and deploys `web/` only if everything passes. To use it, set **Settings → Pages → Source** to **GitHub Actions** once. To deploy without a push, run the workflow from the **Actions** tab. To upgrade MoonBit, change `MOONBIT_INSTALL_VERSION` in the workflow to the `moonc` version printed by `moon version --all`.

## The notebook

- **Shift+Enter** runs a cell and moves to the next one. **Ctrl+Enter** runs it and stays. **Alt+Enter** runs it and inserts a new cell below.
- **Completion.** Suggestions appear as you type, or with **Tab** and **Ctrl+Space**. They cover every builtin, its aliases, and the functions and variables defined in the notebook, and they show the typed signature, description and an example of the selected function. A function name typed in full stays listed, so its documentation is still there until you type `(`. Tab accepts a suggestion. Enter does too, once you have moved through the list with the arrow keys.
- **Signature help.** Inside a call, a tooltip shows the function's parameters with their types (`expr`, `symbol`, `integer`, `matrix`, …), highlights the one you are typing, and explains what that argument's type means. Help lists every argument type.
- **Hover and go to definition.** Hover over a name to see its documentation, or the line where you defined it. **⌘-click** (Ctrl-click on Windows and Linux) or **F12** jumps to the definition in effect, which is the last one above the cell. For a builtin, it opens the function's Help entry. While ⌘ is held, names you can jump from are underlined.
- **Documentation.** **F1** opens the Help panel at the function under the caret. The panel documents every function, with a search box and examples that run in a new cell. `help(name)` prints the same entry in a cell, and `help()` lists all functions by topic.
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

Matrices are lists of rows, and `M[i, j]` (or `M[i][j]`) is an entry, counting from 1. At the start of a statement, `name = ...` and `f(x) = ...` assign. Anywhere else, `=` builds an equation. Use `clear(x)` to make a name symbolic again. The constants are `pi`, `e` (also `E`), `I` and `oo`.

### Programming

Functions can be recursive, `if` evaluates only the branch it takes, and integers are unbounded. Lambdas are closures: `adder(k) = t -> t + k` returns a function that remembers `k`. A function can be passed to another by name (`fold(max, xs)`) or as a lambda.

```
fact(n) = if(n < 2, 1, n fact(n - 1))
fold((a, b) -> a + b, [1, 2, 3, 4])       # 10; foldlist gives the running results
nest(t -> (t + 2/t)/2, 1, 3)              # 577/408, three Newton steps towards sqrt(2)
while(t -> t > 1, t -> t/2, 100)          # 25/32
count(n, acc) = if(n == 0, acc, count(n - 1, acc + 1))
count(10^6, 0)                            # a tail call: runs in a loop
```

A call that is the last thing a function does (a *tail call*, including through the branches of `if`) reuses the current call instead of nesting, so tail recursion has no depth limit. Other recursion nests and stops with "recursion too deep" when the JavaScript stack runs out, after about 500 to 800 levels in Chrome or Node. A loop (`while`, or recursion through tail calls) may take at most a million steps, so that a mistake ends with an error rather than a hang; `maxsteps(oo)` lifts that limit, and with it the language is Turing complete. In the notebook, **Stop** interrupts any computation.

### Functions

| Area | Functions |
| --- | --- |
| Algebra | `expand` `factor` `simplify` `cancel` `together` `apart` `sqf` `trigsimp` `expand_trig` `expand_log` `logcombine` `powsimp` `numer` `denom` `subs` |
| Polynomials | `gcd` `lcm` `degree` `coeffs` `coeff` `quo` `rem` `divide` `resultant` `discriminant` `roots` |
| Calculus | `diff` `integrate` `nintegrate` `limit` `series` `sum` `product` |
| Equations | `solve` (equations and systems) `nsolve` |
| Linear algebra | `det` `inv` `transpose` `rref` `rank` `nullspace` `columnspace` `rowspace` `trace` `charpoly` `minpoly` `eigenvals` `eigenvects` `neigenvals` `identity` `zeros` `ones` `diag` `matrix` `dot` `cross` `outer` `kron` `norm` `angle` `projection` `minor` `cofactor` `adjugate` `hstack` `vstack` `row` `col` `issymmetric` |
| Decompositions | `lu` `qr` `cholesky` `diagonalize` `jordan` `gram_schmidt` `singular_values` `pinv` |
| Matrix equations | `linsolve` `lstsq` `expm` `matfun` |
| Number theory | `factorint` `isprime` `nextprime` `prevprime` `primes` `primepi` `prime` `primefactors` `totient` `carmichael` `divisors` `sigma` `numdivisors` `mobius` `jacobi` `legendre` `mod` `powmod` `modinv` `gcdex` `crt` `order` `primitive_root` `discrete_log` `sqrtmod` `fibonacci` `lucas` `primorial` `digits` `isqrt` `iroot` `issquare` `binomial` `n!` |
| Complex analysis | `re` `im` `conjugate` `abs` `arg` `expand_complex` `polar` `from_polar` `residue` `residues` `poles` `contour_integral` `laurent` `is_analytic` `cauchy_riemann` `harmonic_conjugate` |
| Numbers | `N` |
| Lists | `seq` `range` `map` `select` `fold` `foldlist` `length` `first` `last` `rest` `reverse` `sort` `flatten` `join` `total` `max` `min` |
| Plots | `plot` `listplot` `cplot` (domain colouring) |
| Control | `if` `nest` `nestlist` `while` `maxsteps` |
| Other | `latex` `text` `clear` `help` |

Every function is documented in [`src/lang/docs.mbt`](src/lang/docs.mbt). That one table feeds completion, signature help, the notebook's **Help** panel, `help(name)` and the REPL's `?name`, and the end-to-end tests check that every function the evaluator accepts appears in it and that each example runs.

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
- **Complex numbers** stay exact: arithmetic on `a + b I` gives `a + b I` again, and roots of negative numbers take their principal value, so `(-1)^(1/3)` is `1/2 + sqrt(3)*I/2`. Residues come from Laurent coefficients, which are computed at increasing precision until two agree. `poles` factors the denominator, solving polynomial factors exactly and enumerating the zeros of `sin`, `cos`, `sinh` and `cosh` inside a disc. `contour_integral` applies the residue theorem. `cplot` evaluates the function on a grid in floating-point complex arithmetic (including a Lanczos Γ) and colours each point by its argument and modulus.
- **Linear algebra** is exact over expressions. The Jordan form comes from the ranks of powers of `A - λI`, and matrix functions such as `expm` from Hermite interpolation on the eigenvalues. The pseudo-inverse uses a rank factorization.
- **Prime counting** uses the Lucy Hedgehog algorithm (about n^(3/4) operations); `prime(n)` inverts it with a bracketing estimate and finishes with a segmented sieve. Modular square roots use Tonelli–Shanks, discrete logarithms baby-step giant-step, and `crt` also accepts moduli that are not coprime.
- **Numerics** use tanh-sinh quadrature, Aberth's method for all polynomial roots, and Newton's method with a secant fallback.

## Tests

```bash
moon test                         # unit tests of each MoonBit package
```

```bash
node scripts/e2e.mjs              # 150+ end-to-end checks of the compiled kernel
```

```bash
node scripts/browser-check.cjs    # drives the notebook in Chromium (needs Playwright)
```

## Limitations

- Symbols are treated as complex in general. `re`, `im`, `conjugate`, `abs` and `arg` only evaluate for numbers and stay unevaluated on symbols, while `expand_complex`, `is_analytic` and `exp_to_trig` assume that symbols are real. There is no system of assumptions such as `x > 0`.
- `integrate` is heuristic rather than a full Risch algorithm. It returns the integral unevaluated when it finds no antiderivative, for example for `1/(x^4 + 1)`, whose denominator only factors over an algebraic extension.
- `solve` handles polynomials up to degree 4 in radicals, equations that reduce to them, and systems through resultants and linear algebra. For anything else, use `nsolve` or `roots`.
- Floating-point numbers are IEEE doubles. There is no arbitrary-precision floating point.
- Eigenvalues, and with them `diagonalize`, `jordan` and `expm`, are exact only when the characteristic polynomial factors into pieces of degree 4 or less. `neigenvals` gives numerical values for any matrix.
- `primepi` is limited to n ≤ 10^11, `prime(n)` to n ≤ 2·10^9 and `discrete_log` to moduli below 10^14, to keep the notebook responsive.
