# Matrix decompositions

A decomposition writes a matrix as a product of simpler ones: triangular, orthogonal or diagonal. Here they are computed **exactly**, over expressions: square roots appear where the decomposition needs them, as in QR and Cholesky, and eigenvalues must be found exactly for `diagonalize` and `jordan`.

Exact decompositions explain structure: rank, eigenvalues, Jordan blocks. For large or floating-point matrices, numerical libraries use different algorithms (with pivoting by magnitude, Householder reflections, the QR algorithm), whose results can differ by signs or ordering.

```
> M = [[4, 2], [2, 3]]
M = [[4, 2], [2, 3]]
> L = cholesky(M)
L = [[2, 0], [1, sqrt(2)]]
> L * L'
[[4, 2], [2, 3]]
```

## lu

`lu(M)` gives the LU decomposition `[P, L, U]` of *M*: $PM = LU$, with $P$ a permutation matrix, $L$ unit lower triangular and $U$ upper triangular (in row echelon form).

### Details
- Gaussian elimination. At each column the pivot is the first row with a nonzero entry, and rows are swapped into $P$ only when needed. (Numerical LU picks the largest entry instead, for stability; with exact arithmetic that does not matter.)
- Works for rectangular and singular matrices: $U$ is then in row echelon form with zero rows at the bottom.

### Examples
#### Basic examples
```
> lu([[1, 2], [3, 4]])
[[[1, 0], [0, 1]], [[1, 0], [3, 1]], [[1, 2], [0, -2]]]
```
#### Scope
A zero pivot forces a row swap:
```
> lu([[0, 1], [2, 3]])
[[[0, 1], [1, 0]], [[1, 0], [0, 1]], [[2, 3], [0, 1]]]
```
Rectangular matrices:
```
> lu([[1, 2, 3], [2, 4, 7]])
[[[1, 0], [0, 1]], [[1, 0], [2, 1]], [[1, 2, 3], [0, 0, 1]]]
```
#### Properties and relations
Check $PM = LU$:
```
> M = [[2, 1, 1], [4, 3, 3], [8, 7, 9]]
M = [[2, 1, 1], [4, 3, 3], [8, 7, 9]]
> d = lu(M)
d = [[[1, 0, 0], [0, 1, 0], [0, 0, 1]], [[1, 0, 0], [2, 1, 0], [4, 3, 1]], [[2, 1, 1], [0, 1, 1], [0, 0, 2]]]
> d[1] * M - d[2] * d[3]
[[0, 0, 0], [0, 0, 0], [0, 0, 0]]
```
The determinant is the product of the diagonal of $U$, up to the sign of $P$:
```
> M = [[2, 1, 1], [4, 3, 3], [8, 7, 9]]
M = [[2, 1, 1], [4, 3, 3], [8, 7, 9]]
> d = lu(M)
d = [[[1, 0, 0], [0, 1, 0], [0, 0, 1]], [[1, 0, 0], [2, 1, 0], [4, 3, 1]], [[2, 1, 1], [0, 1, 1], [0, 0, 2]]]
> d[3][1, 1] d[3][2, 2] d[3][3, 3]
4
> det(M)
4
```

### See also
qr, cholesky, rref, det

## qr

`qr(M)` gives `[Q, R]` with $M = QR$, where $Q$ has orthonormal columns and $R$ is upper triangular.

### Details
- Computed by Gram–Schmidt orthonormalization of the columns of *M*: the columns of $Q$ are the orthonormal vectors, and $R = Q^{\mathsf T} M$.
- The columns of *M* must be linearly independent. A tall matrix gives a rectangular $Q$ (the "thin" QR decomposition).
- Entries may contain square roots, from the normalizations.

### Examples
#### Basic examples
```
> qr([[1, 1], [1, 0]])
[[[sqrt(2)/2, sqrt(2)/2], [sqrt(2)/2, -sqrt(2)/2]], [[sqrt(2), sqrt(2)/2], [0, sqrt(2)/2]]]
```
#### Scope
A tall matrix:
```
> qr([[1, 0], [1, 1], [0, 1]])
[[[sqrt(2)/2, -sqrt(6)/6], [sqrt(2)/2, sqrt(6)/6], [0, sqrt(6)/3]], [[sqrt(2), sqrt(2)/2], [0, sqrt(6)/2]]]
```
#### Properties and relations
$Q^{\mathsf T}Q = I$ and $QR = M$:
```
> M = [[3, 1], [4, 2]]
M = [[3, 1], [4, 2]]
> d = qr(M)
d = [[[3/5, -4/5], [4/5, 3/5]], [[5, 11/5], [0, 2/5]]]
> d[1]' * d[1]
[[1, 0], [0, 1]]
> simplify(d[1] * d[2])
[[3, 1], [4, 2]]
```
#### Possible issues
Dependent columns:
```
> qr([[1, 2], [2, 4]])
Error: qr: the columns are linearly dependent
```

### See also
gram_schmidt, lu, lstsq

## cholesky

`cholesky(M)` gives the lower-triangular matrix $L$ with $LL^{\mathsf T} = M$, for a symmetric positive definite matrix *M*.

### Details
- The Cholesky–Banachiewicz algorithm, column by column: $l_{jj} = \sqrt{m_{jj} - \sum_{k<j} l_{jk}^2}$ and $l_{ij} = \left(m_{ij} - \sum_{k<j} l_{ik} l_{jk}\right)/l_{jj}$.
- The decomposition exists exactly when *M* is symmetric and positive definite; otherwise an error says which condition fails. It is a quick test of positive definiteness.

### Examples
#### Basic examples
```
> cholesky([[4, 2], [2, 3]])
[[2, 0], [1, sqrt(2)]]
```
#### Scope
```
> cholesky([[2, -1, 0], [-1, 2, -1], [0, -1, 2]])
[[sqrt(2), 0, 0], [-sqrt(2)/2, sqrt(6)/2, 0], [0, -sqrt(6)/3, 2*sqrt(3)/3]]
```
#### Applications
Test whether a matrix is positive definite:
```
> cholesky([[1, 2], [2, 1]])
Error: cholesky: the matrix is not positive definite
```
#### Possible issues
Non-symmetric matrices:
```
> cholesky([[1, 2], [0, 1]])
Error: cholesky: the matrix is not symmetric
```

### See also
lu, issymmetric, eigenvals

## diagonalize

`diagonalize(M)` gives `[P, D]` with $M = PDP^{-1}$ and $D$ diagonal.

### Details
- The columns of $P$ are eigenvectors of *M* (bases of the eigenspaces from `eigenvects`), and the diagonal of $D$ holds the corresponding eigenvalues.
- *M* is diagonalizable when each eigenvalue has as many independent eigenvectors as its multiplicity. Otherwise there is an error; `jordan` gives the closest form.
- Diagonalization makes powers and functions of matrices easy: $M^k = PD^kP^{-1}$.

### Examples
#### Basic examples
```
> diagonalize([[2, 1], [1, 2]])
[[[1, -1], [1, 1]], [[3, 0], [0, 1]]]
```
#### Scope
Complex eigenvalues:
```
> diagonalize([[0, -1], [1, 0]])
[[[-I, I], [1, 1]], [[-I, 0], [0, I]]]
```
#### Applications
The powers of $\begin{pmatrix}1 & 1\\ 1 & 0\end{pmatrix}$ hold the Fibonacci numbers, and its eigenvalues are the golden ratio and its conjugate, which gives Binet's formula:
```
> d = diagonalize([[1, 1], [1, 0]])
d = [[[-2/(sqrt(5) + 1), 2/(sqrt(5) - 1)], [1, 1]], [[1/2 - sqrt(5)/2, 0], [0, sqrt(5)/2 + 1/2]]]
> d[2]
[[1/2 - sqrt(5)/2, 0], [0, sqrt(5)/2 + 1/2]]
```
#### Properties and relations
Check $M = PDP^{-1}$:
```
> M = [[4, 1], [2, 3]]
M = [[4, 1], [2, 3]]
> d = diagonalize(M)
d = [[[-1/2, 1], [1, 1]], [[2, 0], [0, 5]]]
> d[1] * d[2] * inv(d[1])
[[4, 1], [2, 3]]
```
#### Possible issues
Defective matrices cannot be diagonalized:
```
> diagonalize([[1, 1], [0, 1]])
Error: diagonalize: the matrix is not diagonalizable (try jordan)
```

### See also
eigenvects, jordan, matfun, expm

## jordan

`jordan(M)` gives the Jordan normal form of the square matrix *M*.

### Details
- For each eigenvalue $\lambda$, the sizes of its Jordan blocks are found from the ranks of the powers $(M - \lambda I)^k$: the number of blocks of size at least $k$ is $\operatorname{rank}(M - \lambda I)^{k-1} - \operatorname{rank}(M - \lambda I)^k$.
- The result is block diagonal, with ones above the diagonal inside each block. Two matrices are similar exactly when they have the same Jordan form (up to the order of the blocks).

### Examples
#### Basic examples
```
> jordan([[1, 1], [0, 1]])
[[1, 1], [0, 1]]
```
#### Scope
A diagonalizable matrix gives a diagonal matrix:
```
> jordan([[2, 1], [1, 2]])
[[3, 0], [0, 1]]
```
Blocks of different sizes:
```
> jordan([[2, 1, 0, 0], [0, 2, 0, 0], [0, 0, 2, 1], [0, 0, 0, 2]])
[[2, 1, 0, 0], [0, 2, 0, 0], [0, 0, 2, 1], [0, 0, 0, 2]]
> jordan([[5, 4, 2, 1], [0, 1, -1, -1], [-1, -1, 3, 0], [1, 1, -1, 2]])
[[2, 0, 0, 0], [0, 1, 0, 0], [0, 0, 4, 1], [0, 0, 0, 4]]
```
#### Properties and relations
The largest block for each eigenvalue gives its multiplicity in the minimal polynomial:
```
> factor(minpoly([[5, 4, 2, 1], [0, 1, -1, -1], [-1, -1, 3, 0], [1, 1, -1, 2]], x))
(x - 4)^2*(x - 2)*(x - 1)
```

### See also
diagonalize, minpoly, eigenvects

## gram_schmidt

`gram_schmidt(vs)` gives an orthonormal basis of the span of the list of vectors *vs*.

`gram_schmidt(vs, false)` gives an orthogonal basis, without normalizing.

### Details
- The Gram–Schmidt process: each vector minus its projections on the previous ones, then divided by its norm. Vectors that depend on the previous ones are dropped, so the result has as many vectors as the rank.
- `orthogonalize(vs)` does not normalize; `orthonormalize(vs)` does.
- Uses the real dot product, without conjugation.

### Examples
#### Basic examples
```
> gram_schmidt([[1, 1, 0], [1, 0, 1]])
[[sqrt(2)/2, sqrt(2)/2, 0], [sqrt(6)/6, -sqrt(6)/6, sqrt(6)/3]]
```
#### Scope
Without normalizing, the vectors stay free of square roots:
```
> gram_schmidt([[1, 1, 0], [1, 0, 1]], false)
[[1, 1, 0], [1/2, -1/2, 1]]
```
Dependent vectors are dropped:
```
> gram_schmidt([[1, 2], [2, 4], [0, 1]])
[[sqrt(5)/5, 2*sqrt(5)/5], [-2*sqrt(5)/5, sqrt(5)/5]]
```
#### Properties and relations
The vectors are orthonormal:
```
> q = gram_schmidt([[1, 1, 1], [1, 2, 3], [1, 0, 2]])
q = [[sqrt(3)/3, sqrt(3)/3, sqrt(3)/3], [-sqrt(2)/2, 0, sqrt(2)/2], [sqrt(6)/6, -sqrt(6)/3, sqrt(6)/6]]
> simplify(matrix(3, 3, (i, j) -> dot(q[i], q[j])))
[[1, 0, 0], [0, 1, 0], [0, 0, 1]]
```

### See also
qr, projection, dot, norm
