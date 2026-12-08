# Differential equations

A differential equation relates a function to its derivatives: $y' = ky$, $\theta'' = -\sin\theta$. A few can be solved exactly; most are solved numerically, step by step. This notebook checks exact solutions symbolically, then builds two classic numerical methods from scratch and measures their accuracy.

## Checking exact solutions

$y = Ce^{kt}$ solves $y' = ky$, the law of growth and decay:

```cas
growth = C exp(k t)
diff(growth, t) - k growth
```

The **logistic equation** $y' = ry\left(1 - \frac{y}{K}\right)$ models a population limited by its environment, with capacity $K$. Its solution is an S-shaped curve:

```cas
logistic = K/(1 + A exp(-r t))
simplify(diff(logistic, t) - r logistic (1 - logistic/K))
```

```cas
plot(subs(logistic, [K = 10, A = 99, r = 1]), t, 0, 12)
```

The equation $y' = -2ty$ is separable: $\frac{dy}{y} = -2t\,dt$, so $\log y = -t^2 + c$.

```cas
separated = integrate(1/y, y) == integrate(-2t, t) + c
solve(separated, y)
```

## Linear systems

A linear system $X' = AX$ has the solution $X(t) = e^{At}X(0)$. For the damped oscillator $x'' + 2x' + 5x = 0$, with $X = (x, x')$:

```cas
A = [[0, 1], [-5, -2]]
eigenvals(A)
sol = expm(A, t) * [1, 0]
```

The eigenvalues $-1 \pm 2i$ give the decay rate $e^{-t}$ and the frequency 2. Check that $x$ solves the equation:

```cas
x1 = sol[1]
simplify(diff(x1, t, 2) + 2 diff(x1, t) + 5 x1)
plot(x1, t, 0, 6)
```

## Euler's method

Follow the tangent for a small step $h$: $y_{n+1} = y_n + h f(t_n, y_n)$. Each state is a pair $[t, y]$, and `nestlist` makes the steps. For $y' = y$, $y(0) = 1$, the exact value at $t = 1$ is $e$:

```cas
f(t, y) = y
euler(h) = p -> [p[1] + h, p[2] + h f(p[1], p[2])]
nestlist(euler(0.1), [0, 1.0], 10)
```

The error at $t = 1$, with $n$ steps of size $\frac1n$:

```cas
euler_error(n) = abs(last(nest(euler(1/n), [0, 1.0], n)) - N(E))
map(euler_error, [10, 20, 40, 80, 160])
```

Halving the step halves the error: Euler's method has **order 1**. For six correct digits it would need about a million steps.

## The Runge–Kutta method

The classic fourth-order Runge–Kutta method samples the slope four times per step and averages them:
$$y_{n+1} = y_n + \frac{h}{6}(k_1 + 2k_2 + 2k_3 + k_4),$$
with $k_1 = f(t, y)$, $k_2 = f(t + \frac h2, y + \frac h2 k_1)$, $k_3 = f(t + \frac h2, y + \frac h2 k_2)$ and $k_4 = f(t + h, y + hk_3)$.

Each slope is passed as an argument to the next function, which gives it a name:

```cas
rk(h) = p -> rk1(h, p[1], p[2], f(p[1], p[2]))
rk1(h, t, y, k1) = rk2(h, t, y, k1, f(t + h/2, y + h/2 k1))
rk2(h, t, y, k1, k2) = rk3(h, t, y, k1, k2, f(t + h/2, y + h/2 k2))
rk3(h, t, y, k1, k2, k3) = [t + h, y + h/6 (k1 + 2k2 + 2k3 + f(t + h, y + h k3))]
```

```cas
rk_error(n) = abs(last(nest(rk(1/n), [0, 1.0], n)) - N(E))
map(rk_error, [10, 20, 40, 80, 160])
```

Halving the step divides the error by $2^4 = 16$: **order 4**. Ten steps already beat 160 steps of Euler's method by four orders of magnitude.

```cas
map(n -> rk_error(n)/rk_error(2n), [10, 20, 40])
```

## The pendulum

A pendulum obeys $\theta'' = -\sin\theta$ (in units where $\frac gL = 1$). With $y = (\theta, \theta')$ it is a system $y' = f(t, y)$, and the same Runge–Kutta functions apply, now to vectors:

```cas
f(t, y) = [y[2], -sin(y[1])]
swing = nestlist(rk(0.05), [0, [2.0, 0]], 400);
listplot(map(p -> [p[1], p[2][1]], swing))
```

For small angles, $\sin\theta \approx \theta$ and the motion is harmonic, with period $2\pi$. For an amplitude $\theta_0$ the period is longer:
$$T = 4\int_0^{\pi/2}\frac{d\varphi}{\sqrt{1 - \sin^2\frac{\theta_0}{2}\sin^2\varphi}}.$$

```cas
period(a) = 4 nintegrate(1/sqrt(1 - sin(a/2)^2 sin(u)^2), u, 0, pi/2)
[period(0.1), period(2.0), N(2pi)]
```

The period of the swing above, starting at $\theta_0 = 2$, read from the simulation: the first time $\theta$ crosses 0 is a quarter period. Between the two steps around the crossing, interpolate linearly:

```cas
k = first(select(j -> swing[j + 1][2][1] <= 0, range(400)))
before = swing[k]
after = swing[k + 1]
4 (before[1] + before[2][1] (after[1] - before[1])/(before[2][1] - after[2][1]))
```

The phase portrait, $\theta'$ against $\theta$, is a closed curve: energy is conserved, and the method keeps it well.

```cas
listplot(map(p -> p[2], swing))
```

## Predators and prey

The Lotka–Volterra equations model rabbits $x$ and foxes $y$: rabbits multiply, foxes eat rabbits, and foxes starve without them.
$$x' = x - xy, \qquad y' = xy - y.$$

```cas
f(t, y) = [y[1] - y[1] y[2], y[1] y[2] - y[2]]
populations = nestlist(rk(0.05), [0, [2.0, 1.0]], 300);
listplot(map(p -> [p[1], p[2][1]], populations))
listplot(map(p -> [p[1], p[2][2]], populations))
```

The two populations oscillate out of phase. In the phase plane the orbit is closed:

```cas
listplot(map(p -> p[2], populations))
```
