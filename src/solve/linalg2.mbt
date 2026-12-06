// More linear algebra: decompositions, canonical forms, matrix functions.

///|
fn mzero(e : Expr) -> Bool {
  @poly.cancel(e).is_zero()
}

///|
fn simp_entry(e : Expr) -> Expr {
  let c = @poly.cancel(e)
  if @expr.has(c, @expr.imag) {
    let t = @calc.simplify(@calc.exp_to_trig(c))
    if @expr.complexity(t) <= @expr.complexity(c) {
      return t
    }
  }
  if @expr.complexity(c) > 12 {
    let s = @calc.simplify(c)
    if @expr.complexity(s) < @expr.complexity(c) {
      return s
    }
  }
  c
}

///|
fn msimp(m : Array[Array[Expr]]) -> Array[Array[Expr]] {
  m.map(r => r.map(simp_entry))
}

///|
pub fn columns(m : Array[Array[Expr]]) -> Array[Array[Expr]] {
  transpose(m)
}

///|
pub fn submatrix_without(m : Array[Array[Expr]], i : Int, j : Int) -> Array[Array[Expr]] {
  let out : Array[Array[Expr]] = []
  for r, row in m {
    if r == i {
      continue
    }
    let nr : Array[Expr] = []
    for c, v in row {
      if c != j {
        nr.push(v)
      }
    }
    out.push(nr)
  }
  out
}

///|
pub fn minor(m : Array[Array[Expr]], i : Int, j : Int) -> Expr? {
  let s = submatrix_without(m, i, j)
  if s.length() == 0 {
    return Some(@expr.one)
  }
  det(s)
}

///|
pub fn cofactor(m : Array[Array[Expr]], i : Int, j : Int) -> Expr? {
  match minor(m, i, j) {
    Some(d) => Some(if (i + j) % 2 == 0 { d } else { @expr.neg(d) })
    None => None
  }
}

///|
pub fn adjugate(m : Array[Array[Expr]]) -> Array[Array[Expr]]? {
  let n = m.length()
  let out : Array[Array[Expr]] = Array::makei(n, _ => Array::make(n, @expr.zero))
  for i in 0..<n {
    for j in 0..<n {
      guard cofactor(m, i, j) is Some(c) else { return None }
      out[j][i] = @poly.expand(c)
    }
  }
  Some(out)
}

///|
/// PA = LU with L unit lower triangular. Returns (P, L, U).
pub fn lu(m : Array[Array[Expr]]) -> (Array[Array[Expr]], Array[Array[Expr]], Array[Array[Expr]]) {
  let rows = m.length()
  let cols = m[0].length()
  let u = m.map(r => r.map(@poly.cancel))
  let l : Array[Array[Expr]] = identity(rows)
  let perm = Array::makei(rows, i => i)
  let mut r = 0
  for c in 0..<cols {
    if r >= rows {
      break
    }
    let mut p = -1
    for i in r..<rows {
      if !mzero(u[i][c]) {
        p = i
        break
      }
    }
    if p < 0 {
      continue
    }
    if p != r {
      let t = u[p]
      u[p] = u[r]
      u[r] = t
      let tp = perm[p]
      perm[p] = perm[r]
      perm[r] = tp
      // Swap the computed part of L too.
      for k in 0..<r {
        let tl = l[p][k]
        l[p][k] = l[r][k]
        l[r][k] = tl
      }
    }
    for i in (r + 1)..<rows {
      if mzero(u[i][c]) {
        continue
      }
      let f = @poly.cancel(@expr.div(u[i][c], u[r][c]))
      l[i][r] = f
      u[i] = Array::makei(cols, j => {
        @poly.cancel(@expr.sub(u[i][j], @expr.mul([f, u[r][j]])))
      })
    }
    r += 1
  }
  let pm : Array[Array[Expr]] = Array::makei(rows, i => {
    Array::makei(rows, j => if perm[i] == j { @expr.one } else { @expr.zero })
  })
  (pm, l, u)
}

///|
fn vdot(u : Array[Expr], v : Array[Expr]) -> Expr {
  @expr.add(Array::makei(u.length(), i => @expr.mul([u[i], v[i]])))
}

///|
/// Orthogonalizes vectors (dropping dependent ones); normalizes if asked.
pub fn gram_schmidt(vs : Array[Array[Expr]], normalize : Bool) -> Array[Array[Expr]] {
  let basis : Array[Array[Expr]] = []
  for v in vs {
    let mut w = v
    for b in basis {
      let c = @poly.cancel(@expr.div(vdot(w, b), vdot(b, b)))
      w = Array::makei(w.length(), i => {
        @poly.cancel(@expr.sub(w[i], @expr.mul([c, b[i]])))
      })
    }
    if !w.iter().all(mzero) {
      basis.push(w)
    }
  }
  if !normalize {
    return basis
  }
  basis.map(b => {
    let n = @expr.sqrt(@calc.simplify(@poly.cancel(vdot(b, b))))
    b.map(x => simp_entry(@expr.div(x, n)))
  })
}

///|
/// QR decomposition for a matrix with independent columns: (Q, R).
pub fn qr(m : Array[Array[Expr]]) -> (Array[Array[Expr]], Array[Array[Expr]])? {
  let cols = columns(m)
  let qs = gram_schmidt(cols, true)
  if qs.length() < cols.length() {
    return None
  }
  let q = transpose(qs)
  let r : Array[Array[Expr]] = Array::makei(cols.length(), i => {
    Array::makei(cols.length(), j => {
      if j < i {
        @expr.zero
      } else {
        simp_entry(vdot(qs[i], cols[j]))
      }
    })
  })
  Some((q, r))
}

///|
/// Cholesky factor L (A = L Lᵀ) of a symmetric positive definite matrix.
pub fn cholesky(m : Array[Array[Expr]]) -> Array[Array[Expr]]? {
  let n = m.length()
  let l : Array[Array[Expr]] = Array::makei(n, _ => Array::make(n, @expr.zero))
  for j in 0..<n {
    let mut s = m[j][j]
    for k in 0..<j {
      s = @expr.sub(s, @expr.pow(l[j][k], @expr.two))
    }
    let s = simp_entry(s)
    match @expr.to_double(@expr.evalf(s)) {
      Some(v) if v <= 0.0 => return None
      _ => ()
    }
    if mzero(s) {
      return None
    }
    l[j][j] = simp_entry(@expr.sqrt(s))
    for i in (j + 1)..<n {
      let mut t = m[i][j]
      for k in 0..<j {
        t = @expr.sub(t, @expr.mul([l[i][k], l[j][k]]))
      }
      l[i][j] = simp_entry(@expr.div(t, l[j][j]))
    }
  }
  Some(l)
}

///|
/// A = P D P⁻¹ with D diagonal; None if A is not diagonalizable.
pub fn diagonalize(m : Array[Array[Expr]]) -> (Array[Array[Expr]], Array[Array[Expr]])? {
  guard eigenvects(m) is Some(vs) else { return None }
  let n = m.length()
  let pcols : Array[Array[Expr]] = []
  let diag : Array[Expr] = []
  for t in vs {
    let (val, _, basis) = t
    for b in basis {
      pcols.push(b)
      diag.push(val)
    }
  }
  if pcols.length() != n {
    return None
  }
  let d : Array[Array[Expr]] = Array::makei(n, i => {
    Array::makei(n, j => if i == j { diag[i] } else { @expr.zero })
  })
  Some((transpose(pcols), d))
}

///|
fn shifted(m : Array[Array[Expr]], lam : Expr) -> Array[Array[Expr]] {
  Array::makei(m.length(), i => {
    Array::makei(m.length(), j => {
      if i == j {
        @expr.sub(m[i][j], lam)
      } else {
        m[i][j]
      }
    })
  })
}

///|
/// Jordan block sizes of each eigenvalue, from the ranks of (A - λI)^k.
pub fn jordan_structure(m : Array[Array[Expr]]) -> Array[(Expr, Array[Int])]? {
  guard eigenvals(m) is Some(vals) else { return None }
  let n = m.length()
  let out : Array[(Expr, Array[Int])] = []
  for vk in vals {
    let (lam, mult) = vk
    let nmat = shifted(m, lam)
    // ranks[j] = rank(N^j)
    let ranks = [n]
    let mut p = identity(n)
    for _ in 0..<mult {
      p = mat_mul(p, nmat).unwrap()
      ranks.push(rank(p))
      if ranks[ranks.length() - 1] == ranks[ranks.length() - 2] {
        break
      }
    }
    // blocks of size >= j: ranks[j-1] - ranks[j]
    let sizes : Array[Int] = []
    for j = ranks.length() - 1; j >= 1; j = j - 1 {
      let at_least = ranks[j - 1] - ranks[j]
      let at_least_next = if j + 1 < ranks.length() {
        ranks[j] - ranks[j + 1]
      } else {
        0
      }
      for _ in 0..<(at_least - at_least_next) {
        sizes.push(j)
      }
    }
    out.push((lam, sizes))
  }
  Some(out)
}

///|
pub fn jordan_form(m : Array[Array[Expr]]) -> Array[Array[Expr]]? {
  guard jordan_structure(m) is Some(st) else { return None }
  let n = m.length()
  let j : Array[Array[Expr]] = Array::makei(n, _ => Array::make(n, @expr.zero))
  let mut at = 0
  for s in st {
    for size in s.1 {
      for k in 0..<size {
        j[at + k][at + k] = s.0
        if k + 1 < size {
          j[at + k][at + k + 1] = @expr.one
        }
      }
      at += size
    }
  }
  if at != n {
    return None
  }
  Some(j)
}

///|
/// Minimal polynomial in the variable x.
pub fn minpoly(m : Array[Array[Expr]], x : Expr) -> Expr? {
  guard jordan_structure(m) is Some(st) else { return None }
  let fs : Array[Expr] = []
  for s in st {
    let mut big = 0
    for k in s.1 {
      big = Int::max(big, k)
    }
    fs.push(@expr.pow(@expr.sub(x, s.0), Expr::int(big)))
  }
  Some(@poly.expand(@expr.mul(fs)))
}

///|
/// f(A) for f given as an expression in `v`, by Hermite interpolation of f
/// at the eigenvalues.
pub fn matrix_function(m : Array[Array[Expr]], f : Expr, v : String) -> Array[Array[Expr]]? {
  guard eigenvals(m) is Some(vals) else { return None }
  let n = m.length()
  let rows : Array[Array[Expr]] = []
  for vk in vals {
    let (lam, mult) = vk
    for j in 0..<mult {
      let row : Array[Expr] = []
      for i in 0..<n {
        if i < j {
          row.push(@expr.zero)
        } else {
          // d^j/dλ^j λ^i = i!/(i-j)! λ^(i-j)
          let mut c = 1
          for t in 0..<j {
            c = c * (i - t)
          }
          row.push(@expr.mul([Expr::int(c), @expr.pow(lam, Expr::int(i - j))]))
        }
      }
      row.push(@expr.subs(@calc.diff_n(f, v, j), Sym(v), lam))
      rows.push(row)
    }
  }
  let (r, pivots) = rref_rows(rows, n)
  if pivots.length() < n {
    return None
  }
  let cs = Array::makei(n, i => r[i][n])
  let mut acc : Array[Array[Expr]] = Array::makei(n, _ => Array::make(n, @expr.zero))
  let mut pw = identity(n)
  for i in 0..<n {
    acc = mat_add(acc, mat_scale(pw, cs[i])).unwrap()
    pw = mat_mul(pw, m).unwrap()
  }
  Some(msimp(acc))
}

///|
/// General solution of A x = b, with free parameters named by `param`.
pub fn linsolve(a : Array[Array[Expr]], b : Array[Expr], param : (Int) -> Expr) -> Array[Expr]? {
  let n = a[0].length()
  let aug = Array::makei(a.length(), i => {
    let r = a[i].copy()
    r.push(b[i])
    r
  })
  let (r, pivots) = rref_rows(aug, n)
  // Inconsistent: a zero row with a non-zero right-hand side.
  for i in pivots.length()..<r.length() {
    if !mzero(r[i][n]) {
      return None
    }
  }
  let x = Array::make(n, @expr.zero)
  let mut k = 0
  for j in 0..<n {
    if !pivots.contains(j) {
      k += 1
      x[j] = param(k)
    }
  }
  for i, pc in pivots {
    let mut v = r[i][n]
    for j in 0..<n {
      if !pivots.contains(j) {
        v = @expr.sub(v, @expr.mul([r[i][j], x[j]]))
      }
    }
    x[pc] = @poly.cancel(v)
  }
  Some(x)
}

///|
/// Moore–Penrose pseudo-inverse through a rank factorization A = C F.
pub fn pinv(a : Array[Array[Expr]]) -> Array[Array[Expr]]? {
  let n = a[0].length()
  let (r, pivots) = rref_rows(a, n)
  if pivots.length() == 0 {
    return Some(Array::makei(n, _ => Array::make(a.length(), @expr.zero)))
  }
  let c : Array[Array[Expr]] = Array::makei(a.length(), i => pivots.map(j => a[i][j]))
  let f : Array[Array[Expr]] = Array::makei(pivots.length(), i => r[i])
  let ct = transpose(c)
  let ft = transpose(f)
  guard inverse(mat_mul(f, ft).unwrap()) is Some(ffi) else { return None }
  guard inverse(mat_mul(ct, c).unwrap()) is Some(cci) else { return None }
  let p = mat_mul(mat_mul(mat_mul(ft, ffi).unwrap(), cci).unwrap(), ct).unwrap()
  Some(msimp(p))
}

///|
/// Singular values: square roots of the eigenvalues of AᵀA, largest first.
pub fn singular_values(a : Array[Array[Expr]]) -> Array[Expr]? {
  let ata = mat_mul(transpose(a), a).unwrap()
  guard eigenvals(ata) is Some(vals) else { return None }
  let out : Array[Expr] = []
  for vk in vals {
    for _ in 0..<vk.1 {
      out.push(simp_entry(@expr.sqrt(vk.0)))
    }
  }
  out.sort_by((x, y) => {
    match (@expr.to_double(@expr.evalf(x)), @expr.to_double(@expr.evalf(y))) {
      (Some(p), Some(q)) => q.compare(p)
      _ => 0
    }
  })
  Some(out)
}

///|
/// Numerical eigenvalues (any size), from the characteristic polynomial.
pub fn numeric_eigenvals(m : Array[Array[Expr]]) -> Array[Expr]? {
  let lam = Expr::Sym("_l")
  guard charpoly(m, lam) is Some(p) else { return None }
  guard @poly.coeffs_in(p, lam) is Some(cs) else { return None }
  numeric_roots(cs)
}

///|
pub fn kron(a : Array[Array[Expr]], b : Array[Array[Expr]]) -> Array[Array[Expr]] {
  let (ra, ca, rb, cb) = (a.length(), a[0].length(), b.length(), b[0].length())
  Array::makei(ra * rb, i => {
    Array::makei(ca * cb, j => @expr.mul([a[i / rb][j / cb], b[i % rb][j % cb]]))
  })
}

///|
/// Basis of the column space: the pivot columns of A.
pub fn columnspace(a : Array[Array[Expr]]) -> Array[Array[Expr]] {
  let (_, pivots) = rref_rows(a, a[0].length())
  pivots.map(j => a.map(r => r[j]))
}

///|
/// Basis of the row space: the non-zero rows of rref(A).
pub fn rowspace(a : Array[Array[Expr]]) -> Array[Array[Expr]] {
  let (r, pivots) = rref_rows(a, a[0].length())
  Array::makei(pivots.length(), i => r[i])
}
