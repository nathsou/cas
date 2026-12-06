// Linear algebra over expressions. Matrices are lists of row lists.

///|
pub fn as_matrix(e : Expr) -> Array[Array[Expr]]? {
  guard e is List(rows) && rows.length() > 0 else { return None }
  let out : Array[Array[Expr]] = []
  let mut width = -1
  for r in rows {
    guard r is List(cells) else { return None }
    if width >= 0 && cells.length() != width {
      return None
    }
    width = cells.length()
    out.push(cells)
  }
  Some(out)
}

///|
pub fn from_matrix(m : Array[Array[Expr]]) -> Expr {
  List(m.map(r => List(r)))
}

///|
pub fn identity(n : Int32) -> Array[Array[Expr]] {
  Array::makei(n, i => {
    Array::makei(n, j => if i == j { @expr.one } else { @expr.zero })
  })
}

///|
pub fn transpose(m : Array[Array[Expr]]) -> Array[Array[Expr]] {
  if m.length() == 0 {
    return []
  }
  Array::makei(m[0].length(), j => Array::makei(m.length(), i => m[i][j]))
}

///|
pub fn mat_mul(
  a : Array[Array[Expr]],
  b : Array[Array[Expr]],
) -> Array[Array[Expr]]? {
  if a.length() == 0 || b.length() == 0 || a[0].length() != b.length() {
    return None
  }
  Some(
    Array::makei(a.length(), i => {
      Array::makei(b[0].length(), j => {
        let terms : Array[Expr] = []
        for k in 0..<b.length() {
          terms.push(@expr.mul([a[i][k], b[k][j]]))
        }
        @poly.cancel(@expr.add(terms))
      })
    }),
  )
}

///|
pub fn mat_add(
  a : Array[Array[Expr]],
  b : Array[Array[Expr]],
) -> Array[Array[Expr]]? {
  if a.length() != b.length() ||
    a.length() == 0 ||
    a[0].length() != b[0].length() {
    return None
  }
  Some(
    Array::makei(a.length(), i => {
      Array::makei(a[0].length(), j => @expr.add([a[i][j], b[i][j]]))
    }),
  )
}

///|
pub fn mat_scale(a : Array[Array[Expr]], c : Expr) -> Array[Array[Expr]] {
  a.map(r => r.map(v => @expr.mul([c, v])))
}

///|
/// Determinant by fraction-free (Bareiss) elimination.
pub fn det(m : Array[Array[Expr]]) -> Expr? {
  let n = m.length()
  if n == 0 || m[0].length() != n {
    return None
  }
  let a = m.map(r => r.copy())
  let mut sign = 1
  let mut prev = @expr.one
  for k in 0..<(n - 1) {
    if @poly.cancel(a[k][k]).is_zero() {
      let mut swap = -1
      for i in (k + 1)..<n {
        if !@poly.cancel(a[i][k]).is_zero() {
          swap = i
          break
        }
      }
      if swap < 0 {
        return Some(@expr.zero)
      }
      let t = a[k]
      a[k] = a[swap]
      a[swap] = t
      sign = -sign
    }
    for i in (k + 1)..<n {
      for j in (k + 1)..<n {
        let num = @expr.sub(
          @expr.mul([a[i][j], a[k][k]]),
          @expr.mul([a[i][k], a[k][j]]),
        )
        a[i][j] = @poly.cancel(@expr.div(num, prev))
      }
      a[i][k] = @expr.zero
    }
    prev = a[k][k]
  }
  let d = a[n - 1][n - 1]
  Some(@poly.factor(if sign < 0 { @expr.neg(d) } else { d }))
}

///|
/// Reduced row echelon form of the first `ncols` columns (extra columns are
/// carried along). Returns the matrix and the pivot column of each row.
pub fn rref_rows(
  m : Array[Array[Expr]],
  ncols : Int32,
) -> (Array[Array[Expr]], Array[Int32]) {
  let a = m.map(r => r.map(@poly.cancel))
  let rows = a.length()
  let width = if rows > 0 { a[0].length() } else { 0 }
  let pivots : Array[Int32] = []
  let mut r = 0
  for c in 0..<ncols {
    if r >= rows {
      break
    }
    let mut p = -1
    for i in r..<rows {
      if !a[i][c].is_zero() {
        p = i
        break
      }
    }
    if p < 0 {
      continue
    }
    let t = a[r]
    a[r] = a[p]
    a[p] = t
    let pv = a[r][c]
    a[r] = a[r].map(v => @poly.cancel(@expr.div(v, pv)))
    for i in 0..<rows {
      if i != r && !a[i][c].is_zero() {
        let f = a[i][c]
        a[i] = Array::makei(width, j => {
          @poly.cancel(@expr.sub(a[i][j], @expr.mul([f, a[r][j]])))
        })
      }
    }
    pivots.push(c)
    r += 1
  }
  (a, pivots)
}

///|
pub fn rref(m : Array[Array[Expr]]) -> Array[Array[Expr]] {
  if m.length() == 0 {
    return m
  }
  rref_rows(m, m[0].length()).0
}

///|
pub fn rank(m : Array[Array[Expr]]) -> Int32 {
  if m.length() == 0 {
    return 0
  }
  rref_rows(m, m[0].length()).1.length()
}

///|
pub fn inverse(m : Array[Array[Expr]]) -> Array[Array[Expr]]? {
  let n = m.length()
  if n == 0 || m[0].length() != n {
    return None
  }
  let id = identity(n)
  let aug = Array::makei(n, i => {
    let row = m[i].copy()
    row.push_iter(id[i].iter())
    row
  })
  let (r, pivots) = rref_rows(aug, n)
  if pivots.length() < n {
    return None
  }
  Some(r.map(row => row[n:].to_owned()))
}

///|
/// Basis of the null space.
pub fn nullspace(m : Array[Array[Expr]]) -> Array[Array[Expr]] {
  if m.length() == 0 {
    return []
  }
  let ncols = m[0].length()
  let (r, pivots) = rref_rows(m, ncols)
  let basis : Array[Array[Expr]] = []
  for free in 0..<ncols {
    if pivots.contains(free) {
      continue
    }
    let v = Array::make(ncols, @expr.zero)
    v[free] = @expr.one
    for i, pc in pivots {
      v[pc] = @poly.cancel(@expr.neg(r[i][free]))
    }
    basis.push(v)
  }
  basis
}

///|
/// Characteristic polynomial det(lambda I - M).
pub fn charpoly(m : Array[Array[Expr]], lam : Expr) -> Expr? {
  let n = m.length()
  let a = Array::makei(n, i => {
    Array::makei(n, j => {
      if i == j {
        @expr.sub(lam, m[i][j])
      } else {
        @expr.neg(m[i][j])
      }
    })
  })
  match det(a) {
    Some(d) => Some(@poly.expand(d))
    None => None
  }
}

///|
/// Eigenvalues with algebraic multiplicities.
pub fn eigenvals(m : Array[Array[Expr]]) -> Array[(Expr, Int32)]? {
  let lam = "_lambda"
  guard charpoly(m, Expr::Sym(lam)) is Some(p) else { return None }
  let out : Array[(Expr, Int32)] = []
  // Use the factorization to get multiplicities.
  match @poly.factor_list(p) {
    Some((_, fs)) =>
      for fk in fs {
        let (f, k) = fk
        if !@expr.has_symbol(f, lam) {
          continue
        }
        match solve(f, lam) {
          Some(vs) =>
            for v in vs {
              out.push((v, k))
            }
          None => return None
        }
      }
    None =>
      match solve(p, lam) {
        Some(vs) =>
          for v in vs {
            out.push((v, 1))
          }
        None => return None
      }
  }
  Some(out)
}

///|
/// Eigenvectors: (eigenvalue, multiplicity, basis of eigenspace).
pub fn eigenvects(
  m : Array[Array[Expr]],
) -> Array[(Expr, Int32, Array[Array[Expr]])]? {
  guard eigenvals(m) is Some(vals) else { return None }
  let n = m.length()
  Some(
    vals.map(vk => {
      let (v, k) = vk
      let shifted = Array::makei(n, i => {
        Array::makei(n, j => {
          if i == j {
            @expr.sub(m[i][j], v)
          } else {
            m[i][j]
          }
        })
      })
      (v, k, nullspace(shifted))
    }),
  )
}

///|
pub fn trace(m : Array[Array[Expr]]) -> Expr {
  @expr.add(Array::makei(m.length(), i => m[i][i]))
}
