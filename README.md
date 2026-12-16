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
./scripts/build.sh          # compile the kernel to web/kernel.js and web/kernel.wasm
```

```bash
node scripts/serve.mjs      # notebook at http://localhost:8080/
```

```bash
node scripts/repl.mjs       # interactive terminal REPL
```

The REPL also runs files (`node scripts/repl.mjs file.cas`) and piped input. It uses the WebAssembly kernel where Node supports it (Node 22 or later); `CAS_KERNEL=js` forces the JavaScript one.

## Hosting

After building, `web/` is a static site with only relative paths, so it can be served from any folder of any web server. It needs HTTP, because browsers do not start module workers from `file://` pages.

The workflow in [`.github/workflows/pages.yml`](.github/workflows/pages.yml) publishes the notebook to GitHub Pages on every push to `main`. It installs the pinned MoonBit toolchain, runs the unit tests, builds the kernel, runs the end-to-end tests, the reference manual's examples and the example notebooks on both builds, and deploys `web/` only if everything passes. To use it, set **Settings → Pages → Source** to **GitHub Actions** once. To deploy without a push, run the workflow from the **Actions** tab. To upgrade MoonBit, change `MOONBIT_INSTALL_VERSION` in the workflow to the `moonc` version printed by `moon version --all`.

## The notebook

### Notebooks

- **Tabs.** Each open notebook has a tab and its own kernel, so variables in one notebook never leak into another. **+** or **Alt+N** creates a notebook, and a tab's **×** closes it without deleting it. Click the title in the header to rename the notebook.
- **All notebooks** shows every notebook saved in this browser as a card with a preview of its first result. A card's menu opens, renames, duplicates, downloads, shares or deletes the notebook. A deleted notebook can be restored from the *Undo* notice. The same page has examples to start from, **Open .json** and **Paste share link**.
- Notebooks are saved in your browser as you type. **Share link** puts the whole notebook, compressed, into a URL. Opening one adds it as a new notebook, or switches to it if you opened that link before. **Save as a file** and **Open a file…** use `.json` files.

### Search and commands

**⌘K** (Ctrl+K on Windows and Linux) opens a palette that searches functions, the cells of the current notebook, your notebooks and every command. The chips at the top narrow the search to one of these. Start the query with `>` to search only commands, or `#` to search only cells. Choosing a function inserts it at the caret, and the panel on the right shows its documentation and an example to run.

### Panes and layout

- The sidebars hold four panes: **Notebooks**, **Outline** (the headings of the text cells, for jumping around), **Workspace** (every variable and function defined, with its value and the cell that defined it) and **Reference**.
- Click a pane's header to fold it. Drag a pane by its header to reorder it or move it to the other sidebar, or use the pane's **⋯** menu.
- **⌘B** folds the left sidebar to a strip of icons, and **⌘⌥B** (Ctrl+Alt+B) does the same for the right one. Click an icon in the strip to open that pane. Drag a sidebar's edge to resize it, and double-click the edge to reset its width.
- **⌘\\** turns focus mode on and off, which hides both sidebars. The layout button in the header also has presets: *Study*, *Reference*, *Explore* and *Focus*. The layout is remembered.
- On a narrow screen, the sidebars open as drawers over the notebook.

### Cells

- **Shift+Enter** runs a cell and moves to the next one. **Ctrl+Enter** runs it and stays. **Alt+Enter** runs it and inserts a new cell below.
- **Escape** leaves the editor and selects the cell. Then **j** and **k** (or the arrow keys) move between cells, **a** and **b** insert a cell above or below, **m** and **t** turn a cell into a math or text cell, **Enter** edits it and **Shift+Enter** runs it.
- **Math** cells hold code; **Text** cells hold simple Markdown, with math between `$...$` or `$$...$$`, written in the input language (`x^2/2`, `sqrt(x)`) or in LaTeX (`\frac{x^2}{2}`). The **+ Math**, **+ Text** and **+ Plot** buttons between cells insert a new one.
- **Status.** The line under each cell says what happened: queued, running (with a timer and a **Stop** button), the time it took, an error, or why it re-ran (*Re-ran because a changed*). A cell you edited after running it has a dashed amber border until it runs again. A syntax error is underlined at its position.
- **Reactive updates.** When you re-run a cell that assigns a variable, the cells that use that variable re-run too. Turn the **Reactive** switch off to stop this. The affected cells are then marked as out of date instead.
- **Stop** ends a long computation by restarting the worker. The cells that ran before it are then replayed to restore your variables, and the stopped cell says so.
- Click a result to see it as plain text. Hover over a result to copy it as text or LaTeX, or to get its numeric value with `N(...)` in a new cell.
- Drag a plot to pan, scroll to zoom, and double-click to reset. Plots are resampled when you zoom. A plot can be saved as a PNG.
- On a touch screen, a row of math keys appears above the keyboard.

### Writing code

- **Completion.** Suggestions appear as you type, or with **Tab** and **Ctrl+Space**. They cover every builtin, its aliases, and the functions and variables defined in the notebook, and they show the typed signature, description and an example of the selected function. A function name typed in full stays listed, so its documentation is still there until you type `(`. Tab accepts a suggestion. Enter does too, once you have moved through the list with the arrow keys.
- **Signature help.** Inside a call, a tooltip shows the function's parameters with their types (`expr`, `symbol`, `integer`, `matrix`, …), highlights the one you are typing, and explains what that argument's type means. The Reference pane lists every argument type.
- **Hover and go to definition.** Hover over a name to see its documentation, or the line where you defined it. **⌘-click** (Ctrl-click on Windows and Linux) or **F12** jumps to the definition in effect, which is the last one above the cell. For a builtin, it opens the function's reference page. While ⌘ is held, names you can jump from are underlined.
- **Reference manual.** **F1** opens the reference page of the function under the caret in the Reference pane, which widens to show it. Every function has a page in the style of a mathematical handbook: its forms, details on the definitions, conventions and branch cuts it uses, and examples grouped into basic examples, scope, applications, properties and relations, possible issues and neat examples. Formulas are typeset with MathML, examples show their recorded results and run in a new cell when clicked, and each topic has an overview page. Without a page open, the pane lists every function with a search box, and its *At the caret* card follows the function you are typing. `help(name)` prints a short entry in a cell, and `help()` lists all functions by topic.

### Examples

**All notebooks** (and the ⌘K palette) has fourteen example notebooks, each of which opens as a notebook of its own and runs: a short tour, then introductions to calculus, linear algebra, complex analysis (a tour of the tools, and a second notebook that builds the subject from scratch, starting from pairs of real numbers), finding roots numerically, primes and cryptography, probability and Monte Carlo, differential equations, Fourier series, iteration and chaos, and checked derivations, and two notebooks on computing π, by geometry (Archimedes' polygons, lattice points, Buffon's needle) and by algorithms (Machin, Ramanujan, Chudnovsky, Gauss–Legendre). Opening an example again returns to the notebook it made. A link ending in `#example=<name>` opens one directly, such as `#example=pi-algorithms`. They are Markdown files in [`web/notebooks/`](web/notebooks/).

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
select(n -> isprime(n) and not isprime(n + 2), range(50))   # infix and, or, not
```

A function body can be a *block*: statements in braces, one per line or separated by `;`, whose variables and functions are local and whose value is that of the last statement. A local function can call itself.

```
newton(f, x0, n) = {
  df = diff(f(x), x)
  step(t) = t - f(t)/subs(df, x = t)
  nest(step, x0, n)
}
newton(t -> t^2 - 2, 1, 3)                # 577/408
```

The usual statements are there too: `if c { … } else if d { … } else { … }`, `for x in xs { … }`, `while c { … }`, `break`, `continue`, `return`, `x += 1`, `xs[k] = v` and `[a, b] = [b, a + b]`. Their bodies are not blocks of their own: assignments in them change the variables of the enclosing block or function, or, at top level, the notebook's. `print` shows values from inside a loop. `a..b` is a range, and a loop through it counts without building the list. Comprehensions build lists and sets.

```
collatz(n) = {
  steps = 0
  while n != 1 {
    n = if mod(n, 2) == 0 { n/2 } else { 3n + 1 }
    steps += 1
  }
  steps
}
[k^2 for k in 1..10 if isprime(k)]                  # [4, 9, 25, 49]
[[a, b, c] for c in 1..20 for b in 1..c for a in 1..b if a^2 + b^2 == c^2]
{mod(k^2, 10) for k in 1..100}                      # a set: [0, 1, 4, 5, 6, 9]
for [k, p] in enumerate(primes(10)) { print(k, p) }
```

`append(xs, x)` adds to the list in *xs* (`appended` gives a new list instead). Other variables that held the list keep their value, and in a loop the list is extended in place when nothing else holds it, so building a list one element at a time takes linear time.

A function with `yield` in its body is a generator: calling it gives an iterator, whose values are produced one at a time as a loop, a comprehension or a function goes through it. Nothing is stored, and `take`, `first`, `break` or `return` stop the generator where it is, so iterators can be infinite. `map`, `select`, `takewhile`, `drop` and `enumerate` on an iterator give another lazy iterator, and `a..oo` counts without end.

```
naturals() = { n = 1; while true { yield n; n += 1 } }
naturals() |> select(isprime) |> take(5)             # [2, 3, 5, 7, 11]
evens(it) = { for x in it { if mod(x, 2) == 0 { yield x } } }
first(evens(1..oo |> map(n -> n^3 + 1)) |> drop(2))  # 126
```

The body of a generator runs inside the loop that goes through it: each `yield` calls the loop's body directly, so a generator costs about as much as the loop would with the values computed inline, with no thread, queue or intermediate list.

Statements are compiled like the rest: the variables a body assigns get slots in the function's frame, so a `for` loop over a range runs 1.5 to 2 times as fast as the same loop written as tail recursion.

Loops that only compute with numbers run faster still. When a `for` over a range, a `while` or a comprehension uses only `+`, `-`, `*`, `/`, `^`, comparisons, `mod`, `abs`, `floor`, `ceil`, `max`, `min` and the elementary functions (`sin`, `exp`, `log`, `sqrt` and so on), and its variables hold integers, floats or booleans when it starts, it runs on unboxed machine numbers, 4 to 15 times as fast as on exact values. Nothing changes in the results: integers stay exact as long as they are below 2^53, and as soon as a step would leave that typed path (an integer grows past 2^53, a division leaves a fraction, `sqrt` of a negative number, a symbol, a call to your own function), the step is undone and the loop goes on in the general evaluator from there. Loops typed at the top level of a cell run the same way.

Pipes and method calls avoid nested parentheses. `x |> f(a)` and `x.f(a)` are both `f(x, a)`. `_` puts the value elsewhere: `pi |> N(_, 50)`. A line that starts with `|>` or `.f` continues the one before it. `map`, `select`, `fold`, `nest` and `while` also accept the data first.

```
range(100) |> select(isprime) |> map(p -> p^2) |> sum
sin(x)^2 |> diff(x) |> integrate(x, 0, pi/2)    # 1
range(20).select(isprime).sum                   # 77
```

`|>`, `.f` and `_` are rewritten when parsed into the calls they stand for, so they cost nothing at run time. The local variables of a block in a compiled function get slots in the same frame as the parameters, so a block runs as fast as the equivalent nested expression.

A call that is the last thing a function does (a *tail call*, including through the branches of `if`) reuses the current call instead of nesting, so tail recursion has no depth limit. Other recursion nests and stops with "recursion too deep" when the JavaScript stack runs out, after about 500 to 800 levels in Chrome or Node. A loop (`while`, or recursion through tail calls) may take at most a million steps, so that a mistake ends with an error rather than a hang; `maxsteps(oo)` lifts that limit, and with it the language is Turing complete. In the notebook, **Stop** interrupts any computation.

The functions you define and the lambdas you make are compiled the first time they run: their body becomes a tree in which parameters are numbered slots instead of names looked up at each call, number literals and constants are already values, and `if` and calls are their own nodes. Calls to other functions are still resolved when they run, so redefining a function changes the behaviour of those that call it. This is compilation to a tree the evaluator walks, not to machine code: the JavaScript or WebAssembly engine compiles the evaluator itself.

Floats print with a decimal point (`2.0`) so that you can tell them from exact numbers. `floor`, `ceil`, `round` and `trunc` turn them into exact integers: `seq(floor(x^x), x, 4.81, 4.91, 0.01)` gives `[1910, 1960, …]`.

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
| Number theory | `factorint` `isprime` `nextprime` `prevprime` `primes` `primepi` `prime` `primefactors` `totient` `carmichael` `divisors` `sigma` `numdivisors` `mobius` `jacobi` `legendre` `mod` `powmod` `modinv` `gcdex` `crt` `order` `primitive_root` `discrete_log` `sqrtmod` `fibonacci` `lucas` `primorial` `digits` `from_digits` `to_base` `from_base` `continued_fraction` `convergents` `from_continued_fraction` `rationalize` `isqrt` `iroot` `issquare` `binomial` `n!` |
| Complex analysis | `re` `im` `conjugate` `abs` `arg` `expand_complex` `polar` `from_polar` `residue` `residues` `poles` `contour_integral` `laurent` `is_analytic` `cauchy_riemann` `harmonic_conjugate` |
| Numbers | `N` (doubles, or `N(e, digits)` to any precision) `floor` `ceil` `round` `trunc` (exact integers, also from floats) |
| Statistics | `mean` `median` `mode` `variance` `stdev` `quantile` `quartiles` `covariance` `correlation` `geometric_mean` `harmonic_mean` `standardize` `fit` `bin_counts` `histogram`; distributions `normal` `uniform` `exponential` `poisson` `binomial_distribution` with `pdf` `cdf` and `random(d, n)` |
| Special functions | `gamma` `erf` `erfc` `zeta` `digamma` `polygamma` `beta` `lambertw` `Si` `Ci` `Ei` `li` `elliptic_k` `elliptic_e` `besselj` `bessely` `besseli` `besselk` `bernoulli`, the constant `euler_gamma`; exact values, derivatives, integrals and sums, and any number of digits with `N` |
| Random numbers | `random` `randint` `seed` `shuffle` (xoshiro128**, seeded per session) |
| Lists | `seq` `range` `map` `select` `fold` `foldlist` `length` `first` `last` `rest` `reverse` `sort` `sortby` `flatten` `join` `total` `max` `min` `take` `drop` `xs[a..b]` `zip` `count` `position` `unique` `tally` `any` `all` `append` `prepend` `appended` `prepended` `list` `takewhile` `partition` `argmax` `argmin` `differences` `accumulate` `rotate` `groupby` |
| Sets | `union` `intersection` `complement` `symdiff` `subset` `member` |
| Combinatorics | `permutations` `combinations` `subsets` `tuples` `cartesian` `stirling1` `stirling2` `bell` `catalan` `partitions` `integer_partitions` `multinomial` `subfactorial` `factorial2` `pochhammer` `falling_factorial` `harmonic` |
| Plots | `plot` `listplot` `cplot` (domain colouring) |
| Control | `if` `and` `or` `not` `nest` `nestlist` `while` `maxsteps` |
| Derivations | `derive` `goal` `assume` `by` (statements) `hold` `release` |
| Other | `latex` `text` `clear` `help` |

Every function has a short entry in [`src/lang/docs.mbt`](src/lang/docs.mbt). That one table feeds completion, signature help, the index of the notebook's **Reference** pane, `help(name)` and the REPL's `??name`, and the end-to-end tests check that every function the evaluator accepts appears in it and that each example runs.

The reference manual is in [`web/reference/`](web/reference/), one Markdown file per topic, with a page for each function: about 200 pages and 1300 examples. The notebook's Reference pane shows it, and the REPL's `?name` prints a page as plain text. Each example block records the inputs and the outputs the kernel gave, and `node scripts/reference.mjs` runs them again and reports any output that changed, so the manual cannot drift from the kernel (`--update` records the new outputs).

## Checked derivations

A derivation is a chain of steps that the kernel checks one by one, for working through a proof or a calculation by hand:

```
goal int(x e^x, x) = (x - 1) e^x
derive int(x e^x, x)
  = x e^x - int(e^x, x)   by parts(u = x)
  = x e^x - e^x
```

```
goal Integral(x*e^x, x) = (x - 1)*e^x: reached
  Integral(x*e^x, x)
✓ = x*e^x - Integral(e^x, x)   by parts(u = x)   [proved (by parts · d/dx)]
✓ = x*e^x - e^x   [proved (d/dx, up to a constant)]
```

- **Steps** start with `=`, `<`, `<=`, `>`, `>=`, or `<=>` between equations, and can end with `by` and a reason: a method (`expand`, `factor`, `trigsimp`…), `parts(u = …)`, `subs(u = …)`, or the name of an earlier result or of an equation, such as `s = x1 + x2 = -b/a`. Integrals, derivatives, sums, products and limits stay unevaluated in a derivation, so that each step can rewrite them.
- **Verdicts.** Each step is ✓ proved, ≈ plausible (equal at sample points to 40 digits, without a proof), ✗ wrong (with a point where the sides differ, and a fact that would make the step hold, such as `x >= 0`), or ? unknown. A step that holds only where its sides are defined carries a condition, such as `if x - 1 != 0` after a cancellation.
- **How a step is checked**, in order: certificates for the inert forms (an antiderivative is checked by differentiating it, a closed form of a sum by telescoping, a definite integral through an antiderivative and numerically), the canonical form of the difference of the two sides, rewrites (trigonometric, exponential, powers, and those the assumptions allow), each confirmed numerically, and last a numeric test with high-precision floats at sample points chosen to satisfy the assumptions. Inequalities are proved from the sign of the difference, and `<=>` steps by comparing the solutions.
- **`assume`** states facts for the rest of the cell: bounds (`x > 0`, `0 < t <= 1`), `n != 0` and membership (`n in Integers`). Steps say which facts they used.
- **`goal a = b`** states where a derivation of the same cell should arrive. The cell reports it reached, or the gap that remains, with the step that closes it when the gap is 0.
- **`r = derive …`** stores the relation from the start to the end of the chain when every step holds, so that later steps can cite it with `by r`.

In the notebook, steps are marked in the margin, a wrong step is underlined in the editor with its counterexample under it, a suggested fact or closing step is one click away, and the outline lists the goals with their status. A cell with a derivation is checked as you type, without running it. The checker is an assistant rather than a proof kernel: proved means that algebra, a certificate or a rewrite agrees, under the stated assumptions. The *Checked derivations* example notebook and the *Derivations* topic of the reference manual show it at work.

## How it works

```
src/
  num/      Integer (machine int or BigInt), Rational, primes, factoring
  expr/     expression trees in canonical form; text, LaTeX and MathML output
  poly/     recursive dense polynomials, gcd, square-free and full factoring, partial fractions
  calc/     derivatives, series, limits, integrals, sums, simplification
  solve/    equations and systems, numerical roots, linear algebra
  check/    the derivation checker: certificates, rewrites, assumptions, numeric tests
  lang/     parser and evaluator for the notebook language
  kernel/   JSON protocol exported to JavaScript and WebAssembly
web/        notebook (app.js), plots (plot.js), worker (worker.js), kernel loaders
  reference/  the reference manual, one Markdown file per topic
  notebooks/  the example notebooks (Markdown: ```cas blocks are code cells)
scripts/    build, static server, REPL, tests, benchmarks
```

- **Canonical forms.** Building an expression puts it in a canonical form: sums and products are flattened and sorted, like terms are collected, and numbers are folded. Expressions that differ only in the order of their terms are therefore structurally equal, which makes comparison cheap. Deeper rewriting, such as expanding products, happens only when you ask for it.
- **Polynomials** use a recursive dense representation, like Maxima's CRE. The gcd uses primitive polynomial remainder sequences. Factoring over the rationals uses Yun's square-free decomposition, then Cantor–Zassenhaus modulo a prime, Hensel lifting and recombination of factors. Multivariate polynomials go through Kronecker substitution. Modular arithmetic uses primes below 2^26, so that products stay exact in JavaScript doubles.
- **Integration** tries, in order: a table of integrals, linearity, rational functions (partial fractions, giving logarithms and arctangents), substitution, trigonometric rewriting through complex exponentials, and integration by parts in LIATE order. Definite integrals evaluate the antiderivative with limits at the endpoints. Every result in the test suite is verified by differentiating it.
- **Limits** use series expansion at the point, rules for growth at infinity and L'Hôpital's rule. They then check the answer numerically on each side.
- **Complex numbers** stay exact: arithmetic on `a + b I` gives `a + b I` again, and roots of negative numbers take their principal value, so `(-1)^(1/3)` is `1/2 + sqrt(3)*I/2`. Residues come from Laurent coefficients, which are computed at increasing precision until two agree. `poles` factors the denominator, solving polynomial factors exactly and enumerating the zeros of `sin`, `cos`, `sinh` and `cosh` inside a disc. `contour_integral` applies the residue theorem. `cplot` evaluates the function on a grid in floating-point complex arithmetic (including a Lanczos Γ) and colours each point by its argument and modulus.
- **Linear algebra** is exact over expressions. The Jordan form comes from the ranks of powers of `A - λI`, and matrix functions such as `expm` from Hermite interpolation on the eigenvalues. The pseudo-inverse uses a rank factorization.
- **Prime counting** uses the Lucy Hedgehog algorithm (about n^(3/4) operations); `prime(n)` inverts it with a bracketing estimate and finishes with a segmented sieve. Modular square roots use Tonelli–Shanks, discrete logarithms baby-step giant-step, and `crt` also accepts moduli that are not coprime.
- **Numerics** use tanh-sinh quadrature checked against adaptive Gauss–Kronrod (which catches narrow peaks and kinks that tanh-sinh steps over), and Aberth's method for all polynomial roots. `nsolve` uses a damped Newton's method: a step that does not decrease |f| (or overflows) is halved until it does, so `nsolve(x^x = 1998, x, 2)` converges where plain Newton jumps to x ≈ 296. Given a bracket `[a, b]`, it keeps Newton steps inside it and bisects when a step would leave it; a fourth argument sets the number of iterations (100 by default).

## Performance

The kernel is compiled twice. `web/kernel.wasm` (wasm-gc, about 410 KB) runs where the browser supports WebAssembly GC and the JS String Builtins: Chrome 130, Firefox 134, Node 22 and later. Elsewhere the notebook falls back to `web/kernel.js` (about 2 MB). The status pill's tooltip shows which build is running, and `?kernel=js` or `?kernel=wasm` in the URL forces one.

On WebAssembly, small integers are machine integers inside the module. Big integers are the engine's own `BigInt`, imported from JavaScript (`src/num/big_wasm.mbt`), because its multiplication and division are much faster on large numbers than code compiled to WebAssembly. On JavaScript, MoonBit's `BigInt` already is the engine's.

`node scripts/bench.mjs` times representative workloads (`--kernel ../web/kernel-wasm.js` for the WebAssembly build). Here are the medians in milliseconds, in Node 22, before this round of work and now:

| Workload | Before | JavaScript | WebAssembly |
| --- | ---: | ---: | ---: |
| `expand((x + y + z + 1)^12)` | 25.5 | 26.7 | 15.1 |
| `factor` of a degree-14 product | 5.7 | 5.4 | 2.6 |
| `integrate(x^3 exp(x) sin(x), x)` | 2.9 | 3.4 | 1.3 |
| `series(tan(x), x, 0, 14)` | 2.8 | 3.1 | 1.5 |
| `inv` of a 6×6 Hilbert matrix | 1.9 | 3.1 | 0.8 |
| `simplify((sin(x)^2 + cos(x)^2)^3 + (x^2 - 1)/(x - 1))` | 5781 | 1.2 | 0.5 |
| `length(digits(3000!))` | 20.8 | 1.3 | 0.8 |
| `fib(18)`, naive recursion | 25.5 | 5.4 | 2.5 |
| `map(t -> t^2 + 1, range(20000))` | 34.3 | 20.5 | 10.9 |
| `seq(k^2, k, 1, 20000)` | 61.4 | 14.2 | 8.8 |
| tail-recursive loop, 100 000 steps | stack overflow | 56.0 | 36.3 |
| all 29 workloads | 6247 | 313 | 225 |

What made the difference:

- WebAssembly runs the symbolic code (canonical forms, polynomials, linear algebra) 2 to 3 times faster than the JavaScript build.
- Multivariate factoring recognizes polynomials of degree 1 in some variable with coprime coefficients as irreducible, without Kronecker substitution. That case once cost 6 seconds inside `simplify`.
- Distinct-degree factorization computes Frobenius powers with a matrix, instead of a modular exponentiation for each degree.
- The evaluator handles arithmetic on exact numbers and floats directly, runs tail calls as loops, and keeps its hot functions small, because their stack frames are paid at each level of recursion.
- Function bodies are compiled (see [Programming](#programming)). Compared with interpreting them (medians in ms, JavaScript / WebAssembly):

  | Workload | Interpreted | Compiled |
  | --- | ---: | ---: |
  | tail-recursive loop, 100 000 steps | 41 / 35 | 26 / 26 |
  | `fib(22)`, naive recursion | 18 / 14 | 14 / 10 |
  | float loop, `acc + sin(x n)` 20 000 times | 30 / 29 | 15 / 8 |
  | `map(scale(3), range(20000))`, a closure | 22 / 15 | 16 / 10 |
- The tree the evaluator walks names its operators with an enumeration instead of strings, adds and compares small integers without going through the general arithmetic, caches at each call site what the name it calls resolves to (your function, a builtin or a fast numeric builtin) until a definition changes, and runs loops without setting up a handler for `break` and `continue` when the body has none. Loops of numbers run on unboxed machine numbers (see [Programming](#programming)). Medians in ms, JavaScript / WebAssembly, before and after:

  | Workload | Before | After |
  | --- | ---: | ---: |
  | `for k in 1..200000 { s += k }` in a function | 20 / 17 | 4.5 / 2.9 |
  | nested loops, 400 × 400 | 24 / 16 | 3.7 / 2.1 |
  | Collatz lengths up to 3000, `while` and `if` | 181 / 97 | 17 / 19 |
  | float loop, `acc + sin(1.5 k)` 50 000 times | 30 / 9.4 | 3.6 / 2.2 |
  | Newton square roots, 20 000 × 6 steps | 37 / 19 | 9.5 / 4.4 |
  | `[k^2 + 1 for k in 1..100000 if mod(k, 3) != 0]` | 76 / 44 | 19 / 14 |
  | `for k in 1..200000 { s += k }` at the top level | 39 / 42 | 6.9 / 2.9 |
  | tail-recursive loop, 200 000 steps | 65 / 49 | 38 / 18 |
  | `fib(23)`, naive recursion | 25 / 17 | 20 / 14 |
  | harmonic sum of 400 exact fractions | 10 / 12 | 10 / 12 |

  Recursion and exact arithmetic stay on the general path, so they gain only from the cheaper calls.
- `digits` converts in large chunks, and small-integer helpers avoid `Int64`, which JavaScript emulates with `BigInt`.

## Tests

```bash
moon test                         # unit tests of each MoonBit package (JavaScript target)
```

```bash
node scripts/e2e.mjs              # 500 end-to-end checks of the compiled kernel
```

```bash
KERNEL=web/kernel-wasm.js node scripts/e2e.mjs   # the same checks on the WebAssembly build
```

```bash
node scripts/reference.mjs        # runs every example of the reference manual and compares the outputs
```

```bash
node scripts/notebooks.mjs        # runs every example notebook, as Run all does; --show prints the outputs
```

```bash
node scripts/browser-check.cjs    # drives the notebook in Chromium (needs Playwright); add js or wasm to pick the kernel
```

The unit tests run on the JavaScript target: under `moon test --target wasm-gc`, the test runner does not provide the `BigInt` imports that the notebook's loader does.

## Limitations

- Symbols are treated as complex in general. `re`, `im`, `conjugate`, `abs` and `arg` only evaluate for numbers and stay unevaluated on symbols, while `expand_complex`, `is_analytic` and `exp_to_trig` assume that symbols are real. Assumptions such as `x > 0` (`assume`) apply to checking derivations only; other functions do not use them.
- `integrate` is heuristic rather than a full Risch algorithm. It returns the integral unevaluated when it finds no antiderivative, for example for `1/(x^4 + 1)`, whose denominator only factors over an algebraic extension.
- `solve` handles polynomials up to degree 4 in radicals, equations that reduce to them, and systems through resultants and linear algebra. For anything else, use `nsolve` or `roots`.
- Floating-point numbers are IEEE doubles. `N(e, digits)` computes to any number of digits; special functions such as `gamma` and `zeta` only at real arguments.
- Eigenvalues, and with them `diagonalize`, `jordan` and `expm`, are exact only when the characteristic polynomial factors into pieces of degree 4 or less. `neigenvals` gives numerical values for any matrix.
- `primepi` is limited to n ≤ 10^11, `prime(n)` to n ≤ 2·10^9 and `discrete_log` to moduli below 10^14, to keep the notebook responsive.
