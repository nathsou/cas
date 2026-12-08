# Linear algebra

A **vector** is a list, `[1, 2, 3]`, and a **matrix** is a list of rows of equal length, `[[1, 2], [3, 4]]`. Entries may be any expressions, and all computations are exact: fractions stay fractions, symbols stay symbols, radicals stay radicals. Floats in the entries give floating-point results.

Arithmetic works on matrices directly: `+` and `-` entry by entry, `*` is the matrix product (or matrix times vector, or scalar times matrix), `M^n` is a matrix power (with negative $n$ through the inverse), and `M'` is the transpose. `M[i]` is row *i* and `M[i, j]` an entry, counting from 1.

Most functions are built on fraction-free Gaussian elimination: Bareiss's algorithm for determinants, Gauss–Jordan elimination for `rref`, inverses and linear systems. Eigenvalues are the roots of the characteristic polynomial, found by `solve`, and so are exact when that polynomial factors or has degree at most 2.

```
> A = [[2, 1], [1, 3]]
A = [[2, 1], [1, 3]]
> A * [1, -1]
[1, -2]
> A^2
[[5, 5], [5, 10]]
> det(A)
5
> inv(A)
[[3/5, -1/5], [-1/5, 2/5]]
> eigenvals(A)
[5/2 - sqrt(5)/2, sqrt(5)/2 + 5/2]
```

## det

`det(M)` gives the determinant of the square matrix *M*.

### Details
- Computed by fraction-free elimination (Bareiss's algorithm): every intermediate entry is a polynomial in the original entries, and each division is exact. For a matrix of integers this keeps every number an integer, and for symbolic entries it avoids nested fractions.
- Row swaps are made when a pivot vanishes, with the corresponding sign change.

### Examples
#### Basic examples
```
> det([[a, b], [c, d]])
-b*c + a*d
> det([[1, 2, 3], [4, 5, 6], [7, 8, 10]])
-3
```
#### Scope
Symbolic entries:
```
> factor(det([[1, 1, 1], [a, b, c], [a^2, b^2, c^2]]))
-(a - b)*(a - c)*(b - c)
```
#### Applications
A matrix is invertible exactly when its determinant is nonzero:
```
> solve(det([[k, 1], [1, k]]) = 0, k)
[-1, 1]
```
The area of the triangle with vertices $(0, 0)$, $(4, 1)$, $(1, 3)$:
```
> abs(det([[4, 1], [1, 3]]))/2
11/2
```
#### Properties and relations
$\det(AB) = \det A \det B$:
```
> A = [[1, 2], [3, 4]]
A = [[1, 2], [3, 4]]
> B = [[0, 1], [5, 2]]
B = [[0, 1], [5, 2]]
> det(A * B) - det(A) det(B)
0
```
The determinant is the product of the eigenvalues:
```
> eigenvals([[2, 1], [1, 2]])
[3, 1]
> det([[2, 1], [1, 2]])
3
```

### See also
inv, charpoly, minor, cofactor, rank

## inv

`inv(M)` gives the inverse of the square matrix *M*.

### Details
- Computed by Gauss–Jordan elimination of $[M \mid I]$, with exact arithmetic.
- A singular matrix gives an error. `M^(-1)` and `M^(-n)` also use the inverse.
- For a matrix that is not square or not invertible, `pinv` gives the pseudo-inverse.

### Examples
#### Basic examples
```
> inv([[1, 2], [3, 4]])
[[-2, 1], [3/2, -1/2]]
```
#### Scope
Symbolic entries:
```
> inv([[a, b], [c, d]])
[[d/(-b*c + a*d), -b/(-b*c + a*d)], [-c/(-b*c + a*d), a/(-b*c + a*d)]]
```
Negative powers:
```
> [[2, 1], [1, 1]]^(-2)
[[2, -3], [-3, 5]]
```
The Hilbert matrices are notoriously ill-conditioned, but exact arithmetic gives their integer inverses:
```
> inv(matrix(4, 4, (i, j) -> 1/(i + j - 1)))
[[16, -120, 240, -140], [-120, 1200, -2700, 1680], [240, -2700, 6480, -4200], [-140, 1680, -4200, 2800]]
```
#### Properties and relations
The inverse is the adjugate divided by the determinant:
```
> M = [[2, 1], [7, 4]]
M = [[2, 1], [7, 4]]
> M * inv(M)
[[1, 0], [0, 1]]
> adjugate(M)/det(M)
[[4, -1], [-7, 2]]
> inv(M)
[[4, -1], [-7, 2]]
```
#### Possible issues
A singular matrix has no inverse:
```
> inv([[1, 2], [2, 4]])
Error: inv: the matrix is singular
```

### See also
det, pinv, linsolve, adjugate

## transpose

`transpose(M)` gives the transpose of the matrix *M*, also written `M'`.

### Details
- The transpose of a vector (a plain list) is a column matrix.

### Examples
#### Basic examples
```
> transpose([[1, 2], [3, 4]])
[[1, 3], [2, 4]]
> [[1, 2, 3]]'
[[1], [2], [3]]
```
#### Scope
A vector becomes a column:
```
> transpose([1, 2, 3])
[[1], [2], [3]]
```
#### Properties and relations
$(AB)' = B'A'$:
```
> A = [[1, 2], [3, 4]]
A = [[1, 2], [3, 4]]
> B = [[0, 1], [1, 1]]
B = [[0, 1], [1, 1]]
> (A * B)' - B' * A'
[[0, 0], [0, 0]]
```

### See also
issymmetric, outer

## rref

`rref(M)` gives the reduced row echelon form of the matrix *M*.

### Details
- Gauss–Jordan elimination: each pivot is 1, and the other entries of its column are 0. Pivots are chosen as the first nonzero entry in each column, with exact arithmetic.
- The nonzero rows of the result form a basis of the row space, and their number is the rank.

### Examples
#### Basic examples
```
> rref([[1, 2, 3], [4, 5, 6]])
[[1, 0, -1], [0, 1, 2]]
```
#### Applications
Solve a linear system by reducing its augmented matrix:
```
> rref([[1, 1, 1, 6], [1, -1, 0, 0], [1, 2, -1, 0]])
[[1, 0, 0, 6/5], [0, 1, 0, 6/5], [0, 0, 1, 18/5]]
```

### See also
rank, rowspace, nullspace, linsolve

## rank

`rank(M)` gives the rank of the matrix *M*: the number of linearly independent rows (or columns).

### Details
- Computed as the number of pivots of `rref(M)`.

### Examples
#### Basic examples
```
> rank([[1, 2], [2, 4]])
1
> rank(identity(3))
3
```
#### Properties and relations
The rank–nullity theorem: rank plus the dimension of the null space is the number of columns:
```
> M = [[1, 2, 3], [2, 4, 6], [1, 0, 1]]
M = [[1, 2, 3], [2, 4, 6], [1, 0, 1]]
> rank(M) + length(nullspace(M))
3
```

### See also
rref, nullspace, columnspace, det

## trace

`trace(M)` gives the sum of the diagonal entries of the square matrix *M*.

### Examples
#### Basic examples
```
> trace([[1, 2], [3, 4]])
5
```
#### Properties and relations
The trace is the sum of the eigenvalues:
```
> total(eigenvals([[1, 2], [3, 4]]))
5
```

### See also
det, charpoly, diag

## nullspace

`nullspace(M)` gives a basis of the null space (kernel) of *M*: the vectors $v$ with $Mv = 0$.

### Details
- Read off `rref(M)`: one basis vector for each free (non-pivot) column, with 1 in that position.
- An empty list means the null space is $\{0\}$.

### Examples
#### Basic examples
```
> nullspace([[1, 2], [2, 4]])
[[-2, 1]]
> nullspace([[1, 2, 3], [4, 5, 6]])
[[1, -2, 1]]
```
#### Applications
Find a linear dependency between vectors (the columns of the matrix):
```
> nullspace([[1, 4, 7], [2, 5, 8], [3, 6, 9]])
[[1, -2, 1]]
```
#### Properties and relations
```
> M = [[1, 2, 3], [4, 5, 6]]
M = [[1, 2, 3], [4, 5, 6]]
> M * nullspace(M)[1]
[0, 0]
```

### See also
columnspace, rowspace, rank, linsolve, eigenvects

## columnspace

`columnspace(M)` gives a basis of the column space (image) of *M*: the pivot columns of *M*.

### Examples
#### Basic examples
```
> columnspace([[1, 2], [2, 4]])
[[1, 2]]
> columnspace([[1, 0, 1], [0, 1, 1]])
[[1, 0], [0, 1]]
```

### See also
rowspace, nullspace, rank

## rowspace

`rowspace(M)` gives a basis of the row space of *M*: the nonzero rows of `rref(M)`.

### Examples
#### Basic examples
```
> rowspace([[1, 2], [2, 4]])
[[1, 2]]
> rowspace([[1, 2, 3], [4, 5, 6], [7, 8, 9]])
[[1, 0, -1], [0, 1, 2]]
```

### See also
columnspace, rref

## charpoly

`charpoly(M, x)` gives the characteristic polynomial $\det(x I - M)$ of the square matrix *M*.

### Details
- The polynomial is monic, of degree $n$; its roots are the eigenvalues.
- With no variable, `x` is used.

### Examples
#### Basic examples
```
> charpoly([[1, 2], [3, 4]], t)
t^2 - 5*t - 2
```
#### Properties and relations
Cayley–Hamilton: a matrix satisfies its characteristic polynomial:
```
> M = [[1, 2], [3, 4]]
M = [[1, 2], [3, 4]]
> M^2 - 5M - 2identity(2)
[[0, 0], [0, 0]]
```
The coefficients give the trace and the determinant:
```
> charpoly([[a, b], [c, d]], x)
x^2 - b*c + a*d - a*x - d*x
```

### See also
minpoly, eigenvals, det, trace

## minpoly

`minpoly(M, x)` gives the minimal polynomial of the square matrix *M*: the monic polynomial of least degree with $p(M) = 0$.

### Details
- It divides the characteristic polynomial and has the same roots; each eigenvalue $\lambda$ appears with the size of the largest Jordan block for $\lambda$.

### Examples
#### Basic examples
```
> minpoly([[2, 0], [0, 2]], x)
x - 2
> minpoly([[2, 1], [0, 2]], x)
x^2 - 4*x + 4
```
#### Properties and relations
A matrix is diagonalizable exactly when its minimal polynomial has no repeated roots:
```
> minpoly([[1, 1], [0, 1]], x)
x^2 - 2*x + 1
```

### See also
charpoly, jordan, diagonalize

## eigenvals

`eigenvals(M)` gives the eigenvalues of the square matrix *M*, repeated by algebraic multiplicity.

### Details
- The characteristic polynomial is factored over $\mathbb{Q}$ and each factor is solved with `solve`: exactly for factors of degree 1 or 2 and for $x^n - c$, numerically for other factors with numeric coefficients.
- `neigenvals` gives every eigenvalue as a float.

### Examples
#### Basic examples
```
> eigenvals([[2, 1], [1, 2]])
[3, 1]
```
#### Scope
Repeated and complex eigenvalues:
```
> eigenvals([[1, 1], [0, 1]])
[1, 1]
> eigenvals([[0, -1], [1, 0]])
[-I, I]
```
Symbolic entries:
```
> eigenvals([[a, b], [b, a]])
[a - b, a + b]
```
Triangular matrices have their diagonal as eigenvalues:
```
> eigenvals([[1, 5, 7], [0, 2, 9], [0, 0, 3]])
[3, 2, 1]
```
#### Properties and relations
Symmetric matrices have real eigenvalues:
```
> eigenvals([[2, 1, 0], [1, 2, 1], [0, 1, 2]])
[2, 2 - sqrt(2), sqrt(2) + 2]
```

### See also
eigenvects, neigenvals, charpoly, diagonalize

## eigenvects

`eigenvects(M)` gives, for each eigenvalue, `[value, multiplicity, basis]`, where *basis* spans the eigenspace.

### Details
- Each eigenspace is the null space of $M - \lambda I$. Its dimension, the geometric multiplicity, can be smaller than the algebraic multiplicity: then *M* is not diagonalizable.

### Examples
#### Basic examples
```
> eigenvects([[2, 1], [1, 2]])
[[3, 1, [[1, 1]]], [1, 1, [[-1, 1]]]]
```
#### Scope
A defective matrix has fewer independent eigenvectors:
```
> eigenvects([[1, 1], [0, 1]])
[[1, 2, [[1, 0]]]]
```
#### Properties and relations
Check $Mv = \lambda v$:
```
> M = [[2, 1], [1, 2]]
M = [[2, 1], [1, 2]]
> ev = eigenvects(M)[1]
ev = [3, 1, [[1, 1]]]
> M * ev[3][1] - ev[1] ev[3][1]
[0, 0]
```

### See also
eigenvals, diagonalize, nullspace, jordan

## neigenvals

`neigenvals(M)` gives the eigenvalues of the square matrix *M* numerically.

### Details
- The characteristic polynomial is computed exactly, then all its roots are found with the Aberth method of `roots`. This works for any size with numeric entries, but repeated eigenvalues lose accuracy.

### Examples
#### Basic examples
```
> neigenvals([[1, 2, 3], [4, 5, 6], [7, 8, 10]])
[-0.905740179521759, 0.19824686339701, 16.7074933161247]
```
#### Scope
Complex eigenvalues:
```
> neigenvals([[0, -2], [1, 0]])
[-1.4142135623731*I, 1.4142135623731*I]
```

### See also
eigenvals, roots, singular_values

## singular_values

`singular_values(M)` gives the singular values of *M*, largest first.

### Details
- The singular values are the square roots of the eigenvalues of $M^{\mathsf T} M$, which are real and non-negative. They are exact when those eigenvalues are.
- Their number is the number of columns of *M*; the nonzero ones count the rank.

### Examples
#### Basic examples
```
> singular_values([[3, 0], [0, 4]])
[4, 3]
> singular_values([[1, 1], [0, 1]])
[sqrt(sqrt(5)/2 + 3/2), sqrt(3/2 - sqrt(5)/2)]
```
#### Applications
The 2-norm of a matrix and its condition number:
```
> s = singular_values([[1, 2], [3, 4]])
s = [sqrt(sqrt(221) + 15), sqrt(15 - sqrt(221))]
> N(s[1]/s[2])
14.9330343736593
```

### See also
norm, pinv, eigenvals

## linsolve

`linsolve(A, b)` gives the general solution of the linear system $Ax = b$.

### Details
- Gauss–Jordan elimination of the augmented matrix $[A \mid b]$. When the solution is not unique, the free variables become parameters `t1`, `t2`, …
- An inconsistent system gives an error.

### Examples
#### Basic examples
```
> linsolve([[2, 1], [1, -1]], [5, 1])
[2, 1]
```
#### Scope
Infinitely many solutions:
```
> linsolve([[1, 2], [2, 4]], [3, 6])
[3 - 2*t1, t1]
```
Symbolic right-hand side:
```
> linsolve([[1, 1], [1, -1]], [a, b])
[a/2 + b/2, a/2 - b/2]
```
#### Possible issues
No solution:
```
> linsolve([[1, 1], [1, 1]], [1, 2])
Error: linsolve: the system has no solution
```

### See also
solve, lstsq, inv, rref

## lstsq

`lstsq(A, b)` gives the least-squares solution of $Ax = b$: the $x$ that minimizes $\|Ax - b\|$.

### Details
- Solves the normal equations $A^{\mathsf T} A x = A^{\mathsf T} b$ exactly. When $A$ has dependent columns, the solution is not unique and free parameters `t1`, … appear.

### Examples
#### Basic examples
```
> lstsq([[1, 0], [1, 1], [1, 2]], [1, 2, 4])
[5/6, 3/2]
```
#### Applications
Fit a line $y = c_0 + c_1 x$ through the points $(1, 1)$, $(2, 3)$, $(3, 4)$, $(4, 6)$:
```
> xs = [1, 2, 3, 4]
xs = [1, 2, 3, 4]
> c = lstsq(map(t -> [1, t], xs), [1, 3, 4, 6])
c = [-1/2, 8/5]
> c[1] + c[2] x
8*x/5 - 1/2
```

### See also
linsolve, pinv, solve

## pinv

`pinv(M)` gives the Moore–Penrose pseudo-inverse of the matrix *M*.

### Details
- Computed exactly from a rank factorization $M = CF$, with $C$ of full column rank and $F$ of full row rank: $M^+ = F^{\mathsf T}(FF^{\mathsf T})^{-1}(C^{\mathsf T}C)^{-1}C^{\mathsf T}$.
- For an invertible matrix, it is the inverse. `pinv(M) * b` is the least-squares solution of least norm.

### Examples
#### Basic examples
```
> pinv([[1, 2], [2, 4]])
[[1/25, 2/25], [2/25, 4/25]]
> pinv([[1, 0], [0, 1], [1, 1]])
[[2/3, -1/3, 1/3], [-1/3, 2/3, 1/3]]
```
#### Properties and relations
The defining property $M M^+ M = M$:
```
> M = [[1, 2], [2, 4]]
M = [[1, 2], [2, 4]]
> M * pinv(M) * M
[[1, 2], [2, 4]]
```

### See also
inv, lstsq, singular_values

## expm

`expm(M)` gives the matrix exponential $e^M = \sum_k M^k/k!$.

`expm(M, t)` gives $e^{tM}$.

### Details
- Computed exactly by Hermite interpolation: $e^{tM} = p(M)$ where the polynomial $p$ agrees with $e^{t\lambda}$ (and its derivatives, for repeated eigenvalues) at the eigenvalues $\lambda$ of *M*. The eigenvalues must be found exactly.

### Examples
#### Basic examples
```
> expm([[0, -1], [1, 0]], t)
[[cos(t), -sin(t)], [sin(t), cos(t)]]
```
#### Scope
A nilpotent matrix gives a polynomial:
```
> expm([[0, 1], [0, 0]], t)
[[1, t], [0, 1]]
```
Repeated eigenvalues:
```
> expm([[2, 1], [0, 2]], t)
[[exp(2*t), t*exp(2*t)], [0, exp(2*t)]]
```
#### Applications
Solve the system $x' = Ax$ with $x(0) = (1, 0)$:
```
> expm([[0, 1], [-1, 0]], t) * [1, 0]
[cos(t), -sin(t)]
```

### See also
matfun, eigenvals, exp

## matfun

`matfun(M, f)` applies the function *f* to the square matrix *M*.

### Details
- *f* is a function of one variable (a lambda or a name). As for `expm`, $f(M) = p(M)$ where $p$ interpolates $f$ and its derivatives at the eigenvalues of *M*. This is the standard definition of a primary matrix function.

### Examples
#### Basic examples
```
> matfun([[4, 0], [0, 9]], x -> sqrt(x))
[[2, 0], [0, 3]]
```
#### Scope
A square root of a non-diagonal matrix:
```
> R = matfun([[5, 4], [4, 5]], sqrt)
R = [[2, 1], [1, 2]]
> R * R
[[5, 4], [4, 5]]
```
Trigonometric functions:
```
> matfun([[0, 1], [0, 0]], sin)
[[0, 1], [0, 0]]
```

### See also
expm, eigenvals, diagonalize

## identity

`identity(n)` gives the $n \times n$ identity matrix.

### Examples
#### Basic examples
```
> identity(3)
[[1, 0, 0], [0, 1, 0], [0, 0, 1]]
```
#### Applications
```
> charpoly([[1, 2], [3, 4]], x)
x^2 - 5*x - 2
> det(x identity(2) - [[1, 2], [3, 4]])
x^2 - 5*x - 2
```

### See also
zeros, ones, diag

## zeros

`zeros(m, n)` gives the $m \times n$ zero matrix; `zeros(n)` is square.

### Examples
#### Basic examples
```
> zeros(2, 3)
[[0, 0, 0], [0, 0, 0]]
> zeros(2)
[[0, 0], [0, 0]]
```

### See also
ones, identity, matrix

## ones

`ones(m, n)` gives the $m \times n$ matrix of ones; `ones(n)` is square.

### Examples
#### Basic examples
```
> ones(2)
[[1, 1], [1, 1]]
> ones(2, 3)
[[1, 1, 1], [1, 1, 1]]
```
#### Properties and relations
```
> eigenvals(ones(3))
[3, 0, 0]
```

### See also
zeros, identity

## diag

`diag(v)` gives the diagonal matrix with the entries of the list *v* on its diagonal.

`diag(M)` gives the diagonal of the square matrix *M*.

### Examples
#### Basic examples
```
> diag([1, 2, 3])
[[1, 0, 0], [0, 2, 0], [0, 0, 3]]
> diag([[1, 2], [3, 4]])
[1, 4]
```
#### Properties and relations
Powers of a diagonal matrix act entry by entry:
```
> diag([2, 3])^5
[[32, 0], [0, 243]]
```

### See also
identity, trace, diagonalize

## matrix

`matrix(m, n, f)` gives the $m \times n$ matrix whose entry in row *i* and column *j* is $f(i, j)$.

### Details
- *f* is a function of two variables, a lambda or the name of a function; *i* and *j* count from 1.

### Examples
#### Basic examples
```
> matrix(3, 3, (i, j) -> 1/(i + j - 1))
[[1, 1/2, 1/3], [1/2, 1/3, 1/4], [1/3, 1/4, 1/5]]
```
#### Scope
A function you defined:
```
> f(i, j) = if(i == j, 2, if(abs(i - j) == 1, -1, 0))
f(i, j) = if(i = j, 2, if(abs(i - j) = 1, -1, 0))
> matrix(4, 4, f)
[[2, -1, 0, 0], [-1, 2, -1, 0], [0, -1, 2, -1], [0, 0, -1, 2]]
```
Symbolic entries:
```
> matrix(2, 3, (i, j) -> x^(i + j))
[[x^2, x^3, x^4], [x^3, x^4, x^5]]
```
#### Applications
A Vandermonde matrix:
```
> det(matrix(3, 3, (i, j) -> i^(j - 1)))
2
```

### See also
seq, map, identity

## row

`row(M, i)` gives row *i* of *M*, counting from 1. `M[i]` does the same.

### Examples
#### Basic examples
```
> row([[1, 2], [3, 4]], 2)
[3, 4]
> [[1, 2], [3, 4]][2]
[3, 4]
```

### See also
col, transpose

## col

`col(M, j)` gives column *j* of *M*, as a list, counting from 1.

### Examples
#### Basic examples
```
> col([[1, 2], [3, 4]], 1)
[1, 3]
```

### See also
row, transpose, columnspace

## hstack

`hstack(A, B, …)` joins matrices side by side.

### Details
- The matrices must have the same number of rows. A vector is taken as a column.

### Examples
#### Basic examples
```
> hstack([[1], [2]], [[3], [4]])
[[1, 3], [2, 4]]
```
#### Applications
Build an augmented matrix:
```
> rref(hstack([[2, 1], [1, -1]], [5, 1]))
[[1, 0, 2], [0, 1, 1]]
```

### See also
vstack, join

## vstack

`vstack(A, B, …)` stacks matrices on top of each other.

### Details
- The matrices must have the same number of columns. A vector is taken as a row.

### Examples
#### Basic examples
```
> vstack([[1, 2]], [[3, 4]])
[[1, 2], [3, 4]]
> vstack([[1, 2]], [3, 4])
[[1, 2], [3, 4]]
```

### See also
hstack, join

## minor

`minor(M, i, j)` gives the minor of *M*: the determinant of *M* without row *i* and column *j*.

### Examples
#### Basic examples
```
> minor([[1, 2], [3, 4]], 1, 1)
4
> minor([[1, 2, 3], [4, 5, 6], [7, 8, 10]], 2, 3)
-6
```

### See also
cofactor, adjugate, det

## cofactor

`cofactor(M, i, j)` gives the signed minor $(-1)^{i+j}\,\mathrm{minor}(M, i, j)$.

### Examples
#### Basic examples
```
> cofactor([[1, 2], [3, 4]], 1, 2)
-3
```
#### Properties and relations
Laplace expansion along the first row gives the determinant:
```
> M = [[2, 0, 1], [1, 3, 2], [1, 1, 2]]
M = [[2, 0, 1], [1, 3, 2], [1, 1, 2]]
> total(map(j -> M[1, j] cofactor(M, 1, j), [1, 2, 3]))
6
> det(M)
6
```

### See also
minor, adjugate, det

## adjugate

`adjugate(M)` gives the adjugate of *M*: the transpose of its matrix of cofactors.

### Details
- $M \operatorname{adj}(M) = \det(M) I$, even when *M* is singular.

### Examples
#### Basic examples
```
> adjugate([[1, 2], [3, 4]])
[[4, -2], [-3, 1]]
```
#### Properties and relations
```
> M = [[1, 2], [3, 4]]
M = [[1, 2], [3, 4]]
> M * adjugate(M)
[[-2, 0], [0, -2]]
```

### See also
cofactor, inv, det

## issymmetric

`issymmetric(M)` gives `true` if *M* equals its transpose, `false` otherwise.

### Examples
#### Basic examples
```
> issymmetric([[1, 2], [2, 1]])
true
> issymmetric([[1, 2], [3, 1]])
false
```
#### Properties and relations
$M^{\mathsf T}M$ is always symmetric:
```
> M = [[1, 2], [3, 4], [5, 6]]
M = [[1, 2], [3, 4], [5, 6]]
> issymmetric(M' * M)
true
```

### See also
transpose, cholesky

## dot

`dot(u, v)` gives the dot product $\sum_i u_i v_i$ of two vectors of the same length.

### Details
- No complex conjugation is applied.

### Examples
#### Basic examples
```
> dot([1, 2, 3], [4, 5, 6])
32
> dot([a, b], [c, d])
a*c + b*d
```
#### Applications
Test orthogonality:
```
> dot([1, 2, -1], [3, -1, 1])
0
```

### See also
cross, norm, angle, projection

## cross

`cross(u, v)` gives the cross product of two 3-vectors.

### Examples
#### Basic examples
```
> cross([1, 0, 0], [0, 1, 0])
[0, 0, 1]
```
#### Properties and relations
The cross product is orthogonal to both vectors:
```
> u = [1, 2, 3]
u = [1, 2, 3]
> v = [4, 5, 6]
v = [4, 5, 6]
> [dot(cross(u, v), u), dot(cross(u, v), v)]
[0, 0]
```

### See also
dot, det

## outer

`outer(u, v)` gives the outer product $u v^{\mathsf T}$: the matrix with entries $u_i v_j$.

### Examples
#### Basic examples
```
> outer([1, 2], [3, 4])
[[3, 4], [6, 8]]
```
#### Properties and relations
An outer product has rank 1:
```
> rank(outer([1, 2, 3], [4, 5, 6]))
1
```

### See also
dot, kron

## kron

`kron(A, B)` gives the Kronecker product of the matrices *A* and *B*: the block matrix $[a_{ij} B]$.

### Examples
#### Basic examples
```
> kron([[1, 2], [3, 4]], [[0, 1], [1, 0]])
[[0, 1, 0, 2], [1, 0, 2, 0], [0, 3, 0, 4], [3, 0, 4, 0]]
```
#### Properties and relations
The eigenvalues of a Kronecker product are the products of the eigenvalues:
```
> eigenvals(kron([[2, 0], [0, 3]], [[1, 1], [0, 5]]))
[2, 10, 15, 3]
```

### See also
outer, hstack

## norm

`norm(v)` gives the Euclidean norm of the vector *v*.

`norm(v, p)` gives the $p$-norm $\left(\sum |v_i|^p\right)^{1/p}$; `norm(v, oo)` is the largest $|v_i|$.

`norm(M)` gives the Frobenius norm of the matrix *M*.

`norm(z)` gives the absolute value of a number.

### Details
- The Frobenius norm is $\sqrt{\sum_{ij} |m_{ij}|^2}$. For the 2-norm of a matrix, take the largest `singular_values`.

### Examples
#### Basic examples
```
> norm([3, 4])
5
```
#### Scope
Other norms:
```
> norm([1, -2, 3], 1)
6
> norm([1, -2, 3], oo)
3
```
Matrices:
```
> norm([[1, 2], [3, 4]])
sqrt(30)
```
Symbolic entries:
```
> norm([x, y])
sqrt(abs(x)^2 + abs(y)^2)
```
#### Applications
A unit vector:
```
> v = [1, 2, 2]
v = [1, 2, 2]
> v/norm(v)
[1/3, 2/3, 2/3]
```

### See also
dot, singular_values, abs

## projection

`projection(u, v)` gives the orthogonal projection of the vector *u* onto the vector *v*: $\frac{u \cdot v}{v \cdot v}\, v$.

### Examples
#### Basic examples
```
> projection([1, 1], [1, 0])
[1, 0]
> projection([1, 2, 3], [1, 1, 1])
[2, 2, 2]
```
#### Properties and relations
The rest is orthogonal to *v*:
```
> u = [1, 2, 3]
u = [1, 2, 3]
> v = [1, 1, 1]
v = [1, 1, 1]
> dot(u - projection(u, v), v)
0
```

### See also
dot, gram_schmidt, angle

## angle

`angle(u, v)` gives the angle between the vectors *u* and *v*, in $[0, \pi]$.

`angle(z)` gives the argument of the complex number *z*, like `arg`.

### Details
- $\theta = \arccos \dfrac{u \cdot v}{\|u\|\,\|v\|}$, exact when the cosine is a known value.

### Examples
#### Basic examples
```
> angle([1, 0], [1, 1])
pi/4
> angle([1, 0, 0], [0, 1, 0])
pi/2
```
#### Scope
```
> angle([1, 2], [3, 1])
pi/4
> angle(1 + I)
pi/4
```

### See also
dot, norm, arg
