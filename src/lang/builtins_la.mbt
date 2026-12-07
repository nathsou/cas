// Linear algebra builtins beyond the basics.

///|
fn mat(m : Array[Array[Expr]]) -> Expr {
  @solve.from_matrix(m)
}

///|
fn vec_arg(e : Expr, what : String) -> Array[Expr] raise EvalError {
  match e {
    List(xs) if xs.iter().all(x => !(x is List(_))) && xs.length() > 0 => xs
    _ => raise EvalError("\{what} must be a vector (a list of numbers or expressions)")
  }
}

///|
fn index_arg(e : Expr, n : Int, what : String) -> Int raise EvalError {
  let k = int_arg(e, what)
  if k < 1 || k > n {
    raise EvalError("\{what} \{k} is out of range 1..\{n}")
  }
  k - 1
}

///|
fn Session::la_builtin(self : Session, name : String, a : Array[Expr]) -> Expr? raise EvalError {
  let r = match name {
    "minor" | "cofactor" => {
      arity(name, a, 3, 3)
      let m = square_arg(a[0], name)
      let i = index_arg(a[1], m.length(), "row")
      let j = index_arg(a[2], m.length(), "column")
      let v = if name == "minor" {
        @solve.minor(m, i, j)
      } else {
        @solve.cofactor(m, i, j)
      }
      match v {
        Some(d) => d
        None => raise EvalError("\{name}: could not compute the determinant")
      }
    }
    "adjugate" | "adj" => {
      arity(name, a, 1, 1)
      match @solve.adjugate(square_arg(a[0], name)) {
        Some(m) => mat(m)
        None => raise EvalError("adjugate: could not compute the cofactors")
      }
    }
    "lu" => {
      arity(name, a, 1, 1)
      let (p, l, u) = @solve.lu(matrix_arg(a[0], name))
      List([mat(p), mat(l), mat(u)])
    }
    "qr" => {
      arity(name, a, 1, 1)
      match @solve.qr(matrix_arg(a[0], name)) {
        Some((q, r)) => List([mat(q), mat(r)])
        None => raise EvalError("qr: the columns are linearly dependent")
      }
    }
    "cholesky" => {
      arity(name, a, 1, 1)
      let m = square_arg(a[0], name)
      if !is_symmetric(m) {
        raise EvalError("cholesky: the matrix is not symmetric")
      }
      match @solve.cholesky(m) {
        Some(l) => mat(l)
        None => raise EvalError("cholesky: the matrix is not positive definite")
      }
    }
    "gram_schmidt" | "orthonormalize" | "orthogonalize" => {
      arity(name, a, 1, 2)
      guard a[0] is List(vs) && vs.length() > 0 else {
        raise EvalError("\{name} expects a list of vectors")
      }
      let vecs = vs.map(v => vec_arg(v, "each vector"))
      let normalize = if a.length() == 2 {
        a[1] is Bool(true)
      } else {
        name != "orthogonalize"
      }
      List(@solve.gram_schmidt(vecs, normalize).map(v => List(v)))
    }
    "diagonalize" => {
      arity(name, a, 1, 1)
      match @solve.diagonalize(square_arg(a[0], name)) {
        Some((p, d)) => List([mat(p), mat(d)])
        None => raise EvalError("diagonalize: the matrix is not diagonalizable (try jordan)")
      }
    }
    "jordan" | "jordan_form" => {
      arity(name, a, 1, 1)
      match @solve.jordan_form(square_arg(a[0], name)) {
        Some(j) => mat(j)
        None => raise EvalError("jordan: could not find the eigenvalues")
      }
    }
    "minpoly" | "minimal_polynomial" => {
      arity(name, a, 1, 2)
      let x = if a.length() == 2 { a[1] } else { Sym("x") }
      match @solve.minpoly(square_arg(a[0], name), x) {
        Some(p) => p
        None => raise EvalError("minpoly: could not find the eigenvalues")
      }
    }
    "expm" | "matrix_exp" => {
      arity(name, a, 1, 2)
      let m = square_arg(a[0], name)
      let f = if a.length() == 2 {
        @expr.exp(@expr.mul([Sym("_lam"), a[1]]))
      } else {
        @expr.exp(Sym("_lam"))
      }
      match @solve.matrix_function(m, f, "_lam") {
        Some(r) => mat(r)
        None => raise EvalError("expm: could not find the eigenvalues")
      }
    }
    "matfun" | "matrix_function" => {
      arity(name, a, 2, 2)
      let m = square_arg(a[0], name)
      let f = match a[1] {
        Fn("Lambda", [List([Sym(p)]), body, ..]) => @expr.subs(body, Sym(p), Sym("_lam"))
        Sym(fname) => self.apply(Sym(fname), [Sym("_lam")])
        _ => raise EvalError("matfun expects a function such as t -> sqrt(t)")
      }
      match @solve.matrix_function(m, f, "_lam") {
        Some(r) => mat(r)
        None => raise EvalError("matfun: could not find the eigenvalues")
      }
    }
    "linsolve" => {
      arity(name, a, 2, 2)
      let m = matrix_arg(a[0], name)
      let b = vec_arg(a[1], "the right-hand side")
      if b.length() != m.length() {
        raise EvalError("linsolve: the right-hand side needs \{m.length()} entries")
      }
      match @solve.linsolve(m, b, k => Sym("t\{k}")) {
        Some(x) => List(x)
        None => raise EvalError("linsolve: the system has no solution")
      }
    }
    "lstsq" | "least_squares" => {
      arity(name, a, 2, 2)
      let m = matrix_arg(a[0], name)
      let b = vec_arg(a[1], "the right-hand side")
      if b.length() != m.length() {
        raise EvalError("lstsq: the right-hand side needs \{m.length()} entries")
      }
      let mt = @solve.transpose(m)
      let ata = @solve.mat_mul(mt, m).unwrap()
      let atb = @solve.mat_mul(mt, b.map(x => [x])).unwrap().map(r => r[0])
      match @solve.linsolve(ata, atb, k => Sym("t\{k}")) {
        Some(x) => List(x)
        None => raise EvalError("lstsq: no solution")
      }
    }
    "pinv" | "pseudoinverse" => {
      arity(name, a, 1, 1)
      match @solve.pinv(matrix_arg(a[0], name)) {
        Some(p) => mat(p)
        None => raise EvalError("pinv: could not compute the pseudo-inverse")
      }
    }
    "singular_values" | "svals" => {
      arity(name, a, 1, 1)
      match @solve.singular_values(matrix_arg(a[0], name)) {
        Some(vs) => List(vs)
        None => raise EvalError("singular_values: could not find the eigenvalues of AᵀA")
      }
    }
    "neigenvals" | "neigenvalues" => {
      arity(name, a, 1, 1)
      match @solve.numeric_eigenvals(square_arg(a[0], name)) {
        Some(vs) => List(vs)
        None => raise EvalError("neigenvals: the matrix entries must be numbers")
      }
    }
    "kron" | "kronecker" => {
      arity(name, a, 2, 2)
      mat(@solve.kron(matrix_arg(a[0], name), matrix_arg(a[1], name)))
    }
    "outer" => {
      arity(name, a, 2, 2)
      let u = vec_arg(a[0], "u")
      let v = vec_arg(a[1], "v")
      mat(u.map(x => v.map(y => @expr.mul([x, y]))))
    }
    "diag" => {
      arity(name, a, 1, 1000)
      match a {
        [List(xs)] if @solve.as_matrix(List(xs)) is Some(m) && m.length() == m[0].length() &&
          xs.iter().all(x => x is List(_)) =>
          List(Array::makei(m.length(), i => m[i][i]))
        _ => {
          let ds = match a {
            [List(xs)] => xs
            _ => a
          }
          mat(Array::makei(ds.length(), i => {
            Array::makei(ds.length(), j => if i == j { ds[i] } else { @expr.zero })
          }))
        }
      }
    }
    "row" | "col" | "column" => {
      arity(name, a, 2, 2)
      let m = matrix_arg(a[0], name)
      if name == "row" {
        List(m[index_arg(a[1], m.length(), "row")])
      } else {
        let j = index_arg(a[1], m[0].length(), "column")
        List(m.map(r => r[j]))
      }
    }
    "hstack" | "vstack" => {
      arity(name, a, 1, 1000)
      let ms = a.map(x => {
        match x {
          List(xs) if xs.iter().all(v => !(v is List(_))) =>
            // A vector is a column for hstack and a row for vstack.
            if name == "hstack" { xs.map(v => [v]) } else { [xs] }
          _ => matrix_arg(x, name)
        }
      })
      if name == "vstack" {
        let w = ms[0][0].length()
        let out : Array[Array[Expr]] = []
        for m in ms {
          if m[0].length() != w {
            raise EvalError("vstack: the matrices need the same number of columns")
          }
          out.push_iter(m.iter())
        }
        mat(out)
      } else {
        let h = ms[0].length()
        for m in ms {
          if m.length() != h {
            raise EvalError("hstack: the matrices need the same number of rows")
          }
        }
        mat(Array::makei(h, i => {
          let r : Array[Expr] = []
          for m in ms {
            r.push_iter(m[i].iter())
          }
          r
        }))
      }
    }
    "columnspace" | "colspace" | "rowspace" => {
      arity(name, a, 1, 1)
      let m = matrix_arg(a[0], name)
      let vs = if name == "rowspace" {
        @solve.rowspace(m)
      } else {
        @solve.columnspace(m)
      }
      List(vs.map(v => List(v)))
    }
    "matrix" => {
      arity(name, a, 3, 3)
      let r = int_arg(a[0], "the number of rows")
      let c = int_arg(a[1], "the number of columns")
      if r < 1 || c < 1 || r * c > 250000 {
        raise EvalError("matrix: bad size")
      }
      let out : Array[Array[Expr]] = []
      for i in 1..=r {
        let row : Array[Expr] = []
        for j in 1..=c {
          row.push(self.apply(a[2], [Expr::int(i), Expr::int(j)]))
        }
        out.push(row)
      }
      mat(out)
    }
    "issymmetric" | "is_symmetric" => {
      arity(name, a, 1, 1)
      Bool(is_symmetric(square_arg(a[0], name)))
    }
    "norm" => {
      arity(name, a, 1, 2)
      match @solve.as_matrix(a[0]) {
        Some(m) if a[0] is List(rows) && rows.iter().all(x => x is List(_)) => {
          // Frobenius norm.
          let terms : Array[Expr] = []
          for r in m {
            for v in r {
              terms.push(@expr.pow(@expr.abs(v), @expr.two))
            }
          }
          @calc.simplify(@expr.sqrt(@expr.add(terms)))
        }
        _ =>
          match a[0] {
            List(u) => {
              let p = if a.length() == 2 { a[1] } else { @expr.two }
              if p is Const("oo") {
                let abs_vals = u.map(x => thread(x, @expr.abs))
                self.builtin("max", abs_vals)
              } else {
                @expr.pow(
                  @expr.add(u.map(x => @expr.pow(@expr.abs(x), p))),
                  @expr.div(@expr.one, p),
                )
              }
            }
            v => @expr.abs(v)
          }
      }
    }
    "projection" | "project" => {
      arity(name, a, 2, 2)
      let u = vec_arg(a[0], "u")
      let v = vec_arg(a[1], "v")
      if u.length() != v.length() {
        raise EvalError("projection: the vectors must have the same length")
      }
      let c = @poly.cancel(
        @expr.div(
          @expr.add(Array::makei(u.length(), i => @expr.mul([u[i], v[i]]))),
          @expr.add(v.map(x => @expr.pow(x, @expr.two))),
        ),
      )
      List(v.map(x => @poly.cancel(@expr.mul([c, x]))))
    }
    "angle" if a.length() == 2 && a[0] is List(_) => {
      let u = vec_arg(a[0], "u")
      let v = vec_arg(a[1], "v")
      let dot = @expr.add(Array::makei(u.length(), i => @expr.mul([u[i], v[i]])))
      let nu = @expr.sqrt(@expr.add(u.map(x => @expr.pow(x, @expr.two))))
      let nv = @expr.sqrt(@expr.add(v.map(x => @expr.pow(x, @expr.two))))
      @expr.func("acos", [@calc.simplify(@expr.div(dot, @expr.mul([nu, nv])))])
    }
    _ => return None
  }
  Some(r)
}

///|
fn is_symmetric(m : Array[Array[Expr]]) -> Bool {
  for i in 0..<m.length() {
    for j in 0..<i {
      if !@poly.cancel(@expr.sub(m[i][j], m[j][i])).is_zero() {
        return false
      }
    }
  }
  true
}
