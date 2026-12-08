# Linear algebra

Vectors are lists, `[1, 2, 3]`, and matrices are lists of rows, `[[1, 2], [3, 4]]`. `*` multiplies matrices, and a matrix by a vector. All the arithmetic is exact, so symbolic entries work too.

## Vectors

```cas
u = [1, 2, 2]
v = [3, 0, 4]
```

The dot product, the lengths, and the angle $\theta$ with $\cos\theta = \frac{u \cdot v}{|u|\,|v|}$:

```cas
dot(u, v)
[norm(u), norm(v)]
angle(u, v)
```

The cross product is orthogonal to both vectors:

```cas
w = cross(u, v)
[dot(w, u), dot(w, v)]
```

## Systems of linear equations

The system
$$2x + y - z = 8,\quad -3x - y + 2z = -11,\quad -2x + y + 2z = -3$$
is $Ax = r$:

```cas
A = [[2, 1, -1], [-3, -1, 2], [-2, 1, 2]]
r = [8, -11, -3]
linsolve(A, r)
```

Gaussian elimination brings the augmented matrix $[A \mid r]$ to reduced row echelon form, where the solution can be read off the last column:

```cas
rref(hstack(A, transpose([r])))
```

The determinant is not zero, so $A$ is invertible, and $x = A^{-1}r$:

```cas
det(A)
inv(A)
inv(A) * r
```

When the determinant is zero, the columns are dependent: the null space holds the combinations that give 0.

```cas
S = [[1, 2, 3], [4, 5, 6], [7, 8, 9]]
[det(S), rank(S)]
nullspace(S)
```

Formulas work with symbols, such as the inverse of a general $2 \times 2$ matrix:

```cas
det([[a, b], [c, d]])
inv([[a, b], [c, d]])
```

## Rotations

The rotation by an angle $t$ in the plane:

```cas
R(t) = [[cos(t), -sin(t)], [sin(t), cos(t)]]
R(pi/6) * [1, 0]
```

A rotation keeps lengths: $R^\mathsf{T} R = I$ and $\det R = 1$.

```cas
simplify(transpose(R(t)) * R(t))
simplify(det(R(t)))
```

Rotating by $a$ then by $b$ is rotating by $a + b$. That is the addition formulas for sine and cosine:

```cas
expand_trig(R(a + b)) - R(a) * R(b)
```

## Eigenvalues and eigenvectors

An eigenvector $v$ of $M$ is only stretched: $Mv = \lambda v$. The eigenvalues are the roots of the characteristic polynomial $\det(M - \lambda I)$.

```cas
M = [[2, 1], [1, 2]]
charpoly(M, t)
eigenvals(M)
eigenvects(M)
```

Each entry of `eigenvects` is an eigenvalue, its multiplicity and a basis of its eigenvectors. Check one:

```cas
M * [1, 1]
```

A symmetric matrix has real eigenvalues and orthogonal eigenvectors, so it is diagonal in a rotated basis: $M = PDP^{-1}$.

```cas
PD = diagonalize(M)
P = PD[1]
D = PD[2]
P * D * inv(P)
```

### Fibonacci numbers from matrix powers

$\begin{pmatrix}1 & 1\\ 1 & 0\end{pmatrix}^n$ holds the Fibonacci numbers $F_{n+1}, F_n, F_{n-1}$:

```cas
F = [[1, 1], [1, 0]]
F^10
```

The eigenvalues of this matrix are the golden ratio $\varphi$ and $1 - \varphi$, which gives **Binet's formula** $F_n = \frac{\varphi^n - (1 - \varphi)^n}{\sqrt5}$:

```cas
eigenvals(F)
binet(n) = ((1 + sqrt(5))^n - (1 - sqrt(5))^n)/(2^n sqrt(5))
map(k -> expand(binet(k)), range(10))
```

## Markov chains

A day is sunny or rainy. After a sunny day, the next is sunny with probability 0.9; after a rainy day, with probability 0.5. Row $i$ of the transition matrix holds the probabilities of tomorrow's weather given today's:

```cas
T = [[9/10, 1/10], [1/2, 1/2]]
```

The weather in $n$ days is given by $T^n$. Its rows converge to the same distribution:

```cas
N(T^5)
N(T^30)
```

That limit is the **stationary distribution** $\pi$, with $\pi T = \pi$: a left eigenvector for the eigenvalue 1, scaled to sum to 1.

```cas
s = nullspace(transpose(T) - identity(2))[1]
s/total(s)
```

In the long run, 5 days out of 6 are sunny.

## Least squares

Four measurements do not lie on a line. The line $y = c_0 + c_1 x$ that fits them best, in the sense of least squares, solves the normal equations $A^\mathsf{T}A\,c = A^\mathsf{T}y$:

```cas
xs = [0, 1, 2, 3]
ys = [1, 3, 4, 7]
A2 = transpose([ones(4)[1], xs])
coef = lstsq(A2, ys)
```

```cas
listplot(transpose([xs, ys]))
plot(coef[1] + coef[2] x, x, -0.5, 3.5)
```

## Matrix exponentials

The system $x' = y,\ y' = -x$ is $X' = KX$ with $K = \begin{pmatrix}0 & 1\\ -1 & 0\end{pmatrix}$, and its solution is $X(t) = e^{Kt}X(0)$. The exponential of $Kt$ is a rotation:

```cas
K = [[0, 1], [-1, 0]]
expm(K, t)
expm(K, t) * [1, 0]
```

## Decompositions

QR writes a matrix as an orthonormal basis $Q$ times an upper triangular $R$ (the Gram–Schmidt process), and LU as lower times upper triangular (Gaussian elimination):

```cas
qr([[1, 1], [1, 0], [0, 1]])
lu([[2, 1, 1], [4, 3, 3], [8, 7, 9]])
```

Singular values measure how much a matrix stretches: the largest is the operator norm.

```cas
singular_values([[3, 0], [4, 5]])
```
