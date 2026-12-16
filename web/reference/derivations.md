# Derivations

A derivation is a chain of steps, each checked by the kernel. Write `derive` and a starting expression, then one step per line, each starting with a relation: `=`, `<`, `<=`, `>`, `>=`, or `<=>` between equations. A step can end with `by` and a reason. Every step gets a verdict:

- ✓ **proved**: shown equal by algebra, by a rewrite rule, or by a certificate (an antiderivative checked by differentiating it, a sum checked by telescoping).
- ≈ **plausible**: the two sides agree at 8 sample points to 40 digits, but no proof was found. Limits and products are never better than plausible.
- ✗ **wrong**: the sides differ at a point, which is shown with both values. When a fact such as `x >= 0` would make the step hold, it is suggested.
- **?** **unknown**: nothing could be decided, for example because the sides do not evaluate to numbers.

A step that holds only where its sides are defined carries a condition, such as `if x - 1 != 0` after cancelling a factor, or `if a > 0` for `log(a*b) = log(a) + log(b)`.

The steps can also be written on one line: `derive a = b = c`.

```
> derive (x+1)^2 - (x-1)^2 = x^2 + 2x + 1 - (x^2 - 2x + 1) = 4x
  (x + 1)^2 - (x - 1)^2
✓ = x^2 + 2*x + 1 - (x^2 - 2*x + 1)   [proved (algebra)]
✓ = 4*x   [proved (algebra)]
> derive sqrt(x^2) = x
  sqrt(x^2)
✗ = x   [wrong: at x = -1, left 1, right -1; holds if x >= 0]
> derive (x^2 - 1)/(x - 1) = x + 1
  (x^2 - 1)/(x - 1)
✓ = x + 1   [proved (algebra); if x - 1 != 0]
```

**Reasons** after `by` are a method (`expand`, `factor`, `cancel`, `together`, `apart`, `expand_trig`, `trigsimp`, `simplify`…), `parts(u = …)` for integration by parts, `subs(u = …)` for a substitution, or the name of a stored derivation or of a variable holding an equation, such as `s = x1 + x2 = -b/a`. A method is applied to the previous expression; if it does not give the step, the step is still checked as usual. An equation is used to rewrite one side as the other, or else solved for a variable it is linear in, which is substituted on both sides.

```
> derive sin(2x) = 2 sin(x) cos(x) by expand_trig
  sin(2*x)
✓ = 2*sin(x)*cos(x)   by expand_trig   [proved (expand_trig)]
> derive int(x e^x, x) = x e^x - int(e^x, x) by parts(u = x) = x e^x - e^x
  Integral(x*e^x, x)
✓ = x*e^x - Integral(e^x, x)   by parts(u = x)   [proved (by parts · d/dx)]
✓ = x*e^x - e^x   [proved (d/dx, up to a constant)]
> derive sum(k, k, 1, n) = n*(n + 1)/2
  Sum(k, k, 1, n)
✓ = n*(n + 1)/2   [proved (telescoping)]
```

**Integrals, derivatives, sums, products and limits** stay unevaluated in a derivation, so that each step can rewrite them: `int(x e^x, x)` is the integral itself, not its value. Use `hold` to keep a call unevaluated elsewhere, and `release` to evaluate it.

**Assumptions**: `assume` states facts about the variables for the rest of the cell: bounds such as `x > 0` or `0 < t <= 1`, `n != 0`, and membership such as `n in Integers`. Steps that need them say so. Without them, a step that holds only where both sides are defined says where.

```
> assume x > 0; derive sqrt(x^2) = x
  sqrt(x^2)
✓ = x   [proved; using x > 0]
> assume n in Integers; derive cos(n*pi) = (-1)^n
  cos(n*pi)
✓ = (-1)^n   [proved; using n in Integers]
> derive cos(n*pi) = (-1)^n
  cos(n*pi)
≈ = (-1)^n   [plausible (equal at 6 sample points); if n in Integers]
```

**Goals**: `goal a = b` states what a derivation of the same cell should reach. The derivation reaches it when it starts at one side and ends at the other (or runs backward from the target). Otherwise the cell says what is left: the gap between the last step and the target, and a closing step to add when that gap is 0.

```
> goal (x+1)^3 = x^3 + 3x^2 + 3x + 1; derive (x+1)^3 = (x+1)*(x^2 + 2x + 1) = x^3 + 3x^2 + 3x + 1
  (x + 1)^3
✓ = (x + 1)*(x^2 + 2*x + 1)   [proved (algebra)]
✓ = x^3 + 3*x^2 + 3*x + 1   [proved (algebra)]
goal (x + 1)^3 = x^3 + 3*x^2 + 3*x + 1: reached
> goal sin(x)^2 = 1 - cos(x)^2; derive sin(x)^2 = sin(x)^2 + cos(x)^2 - cos(x)^2
  sin(x)^2
✓ = sin(x)^2 + cos(x)^2 - cos(x)^2   [proved (algebra)]
goal sin(x)^2 = 1 - cos(x)^2: open; gap 0, close with = 1 - cos(x)^2
```

In a notebook, write `derive` and its start on one line, then each step on a line of its own, indented and starting with its relation, all in one cell. Each step is marked in the margin; a wrong step is underlined in the editor, and its counterexample is shown under it, with a button to assume the fact that would make it hold. The derivation is checked as you type. The *Checked derivations* example notebook shows it at work.

**Naming a result**: `r = derive …` stores the relation from the start to the end of the chain as `r`, when no step is wrong or unknown. Later steps can then cite it with `by r`.

```
> r = derive (a+b)^2 = a^2 + 2a b + b^2
  (a + b)^2
✓ = a^2 + 2*a*b + b^2   [proved (algebra)]
r: (a + b)^2 = a^2 + b^2 + 2*a*b
> derive (a+b)^2 (a-b)^2 = (a^2-b^2)^2 by r
  (a + b)^2*(a - b)^2
✓ = (a^2 - b^2)^2   by r   [proved (by r)]
```

**Inequalities** chain like equalities: a chain of `=`, `<=` and `<` proves `<` when one step is strict. A step `a <= b` is proved when `b - a` has a known sign, for example as a sum of squares.

```
> derive x^2 + 1 >= 2x
  x^2 + 1
✓ >= 2*x   [proved (sign)]
> derive x^2 + 1 >= 1 > 0
  x^2 + 1
✓ >= 1   [proved (sign)]
✓ > 0   [proved (sign)]
```

**Equivalences**: steps with `<=>` transform an equation; each step must have the same solutions as the one before.

```
> derive 2x + 3 = 7 <=> 2x = 4 <=> x = 2
  2*x + 3 = 7
✓ <=> 2*x = 4   [proved (algebra)]
✓ <=> x = 2   [proved (algebra)]
> derive x^2 = 4 <=> x = 2
  x^2 = 4
✗ <=> x = 2   [wrong (solutions): at x = -2; x = -2 solves the first equation but not the second]
```

The checker is a careful assistant, not a proof kernel: proved means that algebra or a certificate agrees, under the stated assumptions, not that a formal proof was built.

## hold

`hold(f(args))` keeps the call `f(args)` unevaluated; its arguments are evaluated.

`hold(e)` evaluates `e`, but keeps its integrals, derivatives, sums, products and limits unevaluated.

### Details
- Inside `derive` and `goal`, integrals, derivatives, sums, products and limits are held already: `hold` is for the rest of the notebook.
- A held integral is shown with its integral sign, and `release` evaluates it.

### Examples
```
> h = hold(integrate(x e^x, x))
h = integrate(x*exp(x), x)
> release(h)
x*exp(x) - exp(x)
> hold(diff(sin(x)^2, x) + sum(k, k, 1, 10))
Sum(k, k, 1, 10) + Derivative(sin(x)^2, x)
```

### See also
release, integrate, diff, sum

## release

`release(e)` evaluates the held calls in `e`: integrals, derivatives, sums, products and limits kept unevaluated, and calls kept by `hold`.

### Examples
```
> release(hold(integrate(x e^x, x)))
x*exp(x) - exp(x)
> release(hold(sum(k^2, k, 1, n)))
n*(n + 1)*(2*n + 1)/6
```

### See also
hold, integrate, sum, limit
