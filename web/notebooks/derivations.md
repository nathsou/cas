# Checked derivations

A derivation is a chain of steps that the kernel checks one by one. Write `derive` and where you start, then each step on its own line, starting with a relation. Every step gets a mark: ✓ when it is proved, ≈ when it only agrees numerically, ✗ when it is wrong, with a point where the two sides differ. Edit a step and the cell is checked again as you type.

## A first derivation

The difference of two squares, expanded by hand:

```cas
derive (x + 1)^2 - (x - 1)^2
  = x^2 + 2x + 1 - (x^2 - 2x + 1)
  = 4x
```

A slip is caught at once, with a counterexample. Here the sign of the middle term of $(x - 1)^2$ was dropped:

```cas
derive (x + 1)^2 - (x - 1)^2
  = x^2 + 2x + 1 - (x^2 + 2x + 1)
  = 0
```

The first step is wrong; the second follows from it, so it is proved, but the chain no longer says anything about where it started.

## Goals

A `goal` says where the derivation should arrive. The cell says when it does, and otherwise what is still missing.

```cas
goal sin(3x) = 3 sin(x) - 4 sin(x)^3
derive sin(3x)
  = sin(2x + x)
  = sin(2x) cos(x) + cos(2x) sin(x)
  = 2 sin(x) cos(x)^2 + (1 - 2 sin(x)^2) sin(x)
  = 2 sin(x) (1 - sin(x)^2) + sin(x) - 2 sin(x)^3
  = 3 sin(x) - 4 sin(x)^3
```

A step that cancels a factor holds only where that factor is not zero. The condition is shown next to the step, and the goal is reached under it:

```cas
goal (x^2 - 1)/(x - 1) = x + 1
derive (x^2 - 1)/(x - 1)
  = (x - 1)(x + 1)/(x - 1)
  = x + 1
```

When the last step is equal to the target without being written as it, the goal shows the gap, 0, and offers the closing step: click it to add it.

```cas
goal sin(x)^2 = 1 - cos(x)^2
derive sin(x)^2
  = sin(x)^2 + cos(x)^2 - cos(x)^2
```

## Assumptions

Some identities need facts about the variables. Without them, the checker says where a step fails, and which fact would make it hold:

```cas
derive sqrt(x^2) = x
```

With the fact stated, the step is proved, and says what it used:

```cas
assume x >= 0
derive sqrt(x^2) = x
```

The laws of logarithms hold for positive numbers:

```cas
assume a > 0, b > 0
derive log(a^2 b)
  = log(a^2) + log(b)
  = 2 log(a) + log(b)
```

Integer variables: $\cos(n\pi) = (-1)^n$ holds for every integer $n$, and $\sin(n\pi) = 0$.

```cas
assume n in Integers
derive cos(n*pi) + sin(n*pi) = (-1)^n
```

## Integrals

Integrals stay unevaluated in a derivation, so each step can transform them. A step with an integral is proved by differentiating: integration by parts, with $u = x$ and $dv = e^x\,dx$:

```cas
goal int(x e^x, x) = (x - 1) e^x
derive int(x e^x, x)
  = x e^x - int(e^x, x)   by parts(u = x)
  = x e^x - e^x
```

A substitution, $u = x^2$. Naming it again brings the result back to $x$:

```cas
derive int(2x cos(x^2), x)
  = int(cos(u), u)   by subs(u = x^2)
  = sin(u)
  = sin(x^2)   by subs(u = x^2)
```

Definite integrals are checked with an antiderivative, and numerically:

```cas
derive int(x^2, x, 0, 3) = 3^3/3 - 0^3/3 = 9
```

## Sums

A closed form for a sum is proved by telescoping: the difference of consecutive values must be the term. Gauss's sum, and the sum of the first $n$ odd numbers:

```cas
derive sum(k, k, 1, n) = n*(n + 1)/2
derive sum(2k - 1, k, 1, n) = n^2
```

A wrong formula fails at a small $n$:

```cas
derive sum(k^2, k, 1, n) = n^3/3
```

## Inequalities

Steps can be inequalities; the chain then proves the weakest relation of its steps. A step $a \geq b$ is proved when $a - b$ has a known sign, here a square:

```cas
derive x^2 + y^2
  >= 2x y
```

The arithmetic and geometric means of two positive numbers:

```cas
assume a > 0, b > 0
derive (a + b)/2 - sqrt(a b)
  = (sqrt(a) - sqrt(b))^2/2
  >= 0
```

## Equations

Steps with `<=>` transform an equation. Each step must have the same solutions as the one before: dividing by a factor that can vanish, or squaring, loses or adds solutions.

```cas
derive x^2 - 5x + 6 = 0
  <=> (x - 2)(x - 3) = 0
  <=> x = 2 or x = 3
```

```cas
derive x^2 = 2x
  <=> x = 2
```

The quadratic formula, by completing the square. Dividing by $a$ keeps the solutions only because $a \neq 0$, so that is assumed; the first step says it used it.

```cas
assume a != 0
derive a x^2 + b x + c = 0
  <=> x^2 + (b/a) x + c/a = 0
  <=> (x + b/(2a))^2 = (b^2 - 4a c)/(4a^2)
  <=> x + b/(2a) = sqrt(b^2 - 4a c)/(2a) or x + b/(2a) = -sqrt(b^2 - 4a c)/(2a)
  <=> x = (-b + sqrt(b^2 - 4a c))/(2a) or x = (-b - sqrt(b^2 - 4a c))/(2a)
```

## Naming results

A derivation can be named. When all its steps hold, the name stores the relation from its start to its end, and later steps can cite it with `by`.

```cas
sq = derive (a + b)^2 = a^2 + 2a b + b^2
```

```cas
derive (2x + 3)^2 = 4x^2 + 12x + 9   by sq
```

## Holding a computation

Outside a derivation, `hold` keeps a computation unevaluated, and `release` carries it out:

```cas
J = hold(int(x^2 sin(x), x))
release(J)
```
