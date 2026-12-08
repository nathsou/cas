// Complex analysis builtins.

///|
fn disc_args(a : Array[Expr], from : Int, fname : String) -> @solve.Disc? raise EvalError {
  if a.length() <= from {
    return None
  }
  if a.length() != from + 2 {
    raise EvalError("\{fname}: give the disc as center, radius")
  }
  match @expr.to_double(@expr.evalf(a[from + 1])) {
    Some(r) if r > 0.0 => ()
    _ => raise EvalError("\{fname}: the radius must be a positive number")
  }
  Some({ center: a[from], radius: a[from + 1] })
}

///|
fn cx_builtin(name : String, a : Array[Expr]) -> Expr? raise EvalError {
  let r = match name {
    "re" | "im" | "conjugate" | "conj" =>
      {
        arity(name, a, 1, 1)
        thread(a[0], v => {
          // Symbols may be complex here; expand_complex assumes they are real.
          let parts = if @expr.free_symbols(v).length() == 0 {
            @calc.split_complex(v)
          } else {
            None
          }
          match parts {
            Some((x, y)) =>
              match name {
                "re" => @poly.cancel(x)
                "im" => @poly.cancel(y)
                _ =>
                  @expr.sub(@poly.cancel(x), @expr.mul([@poly.cancel(y), @expr.imag]))
              }
            None => @expr.func(if name == "conj" { "conjugate" } else { name }, [v])
          }
        })
      }
    "abs" => {
      arity(name, a, 1, 1)
      thread(a[0], v => {
        let closed = @expr.free_symbols(v).length() == 0
        match (if closed { @calc.complex_abs(v) } else { None }) {
          Some(m) => m
          None => {
            let w = @expr.func("abs", [v])
            // A closed real number of known sign, such as 1 - sqrt(2).
            match (if closed && w is Fn("abs", _) { @expr.to_double(@expr.evalf(v)) } else { None }) {
              Some(d) if d > 1.0e-9 => v
              Some(d) if d < -1.0e-9 => @expr.neg(v)
              _ => w
            }
          }
        }
      })
    }
    "arg" | "angle" => {
      arity(name, a, 1, 1)
      thread(a[0], v => {
        let closed = @expr.free_symbols(v).length() == 0
        match (if closed { @calc.complex_arg(v) } else { None }) {
          Some(t) => t
          None => @expr.func("arg", [v])
        }
      })
    }
    "expand_complex" | "rectform" | "rect" => {
      arity(name, a, 1, 1)
      thread(a[0], v => {
        match @calc.expand_complex(v) {
          Some(w) => w
          None => raise EvalError("\{name}: cannot split \{@expr.to_text(v)} into real and imaginary parts")
        }
      })
    }
    "polar" => {
      arity(name, a, 1, 1)
      match (@calc.complex_abs(a[0]), @calc.complex_arg(a[0])) {
        (Some(m), Some(t)) => List([m, t])
        (None, Some(t)) => List([@expr.abs(a[0]), t])
        _ => raise EvalError("polar: cannot find the modulus and argument")
      }
    }
    "from_polar" | "cis" => {
      arity(name, a, 1, 2)
      let (m, t) = if a.length() == 2 { (a[0], a[1]) } else { (@expr.one, a[0]) }
      @expr.mul([m, @expr.exp(@expr.mul([@expr.imag, t]))]) |> @calc.normalize_complex
    }
    "residue" => {
      arity(name, a, 3, 3)
      let z = sym_name(a[1], "the variable of residue")
      match @calc.residue(a[0], z, a[2]) {
        Some(r) => tidy_complex(@calc.simplify(r))
        None => raise EvalError("residue: cannot expand the function around \{@expr.to_text(a[2])}")
      }
    }
    "poles" | "singularities" => {
      arity(name, a, 1, 4)
      let z = main_var(a[0], a, 1, name)
      match @solve.poles(a[0], z, disc_args(a, 2, name)) {
        Ok(ps) => List(ps.map(p => List([tidy_complex(p.0), Expr::int(p.1)])))
        Err(msg) => raise EvalError("poles: " + msg)
      }
    }
    "residues" => {
      arity(name, a, 1, 4)
      let z = main_var(a[0], a, 1, name)
      match @solve.residues(a[0], z, disc_args(a, 2, name)) {
        Ok(rs) =>
          List(rs.map(p => List([tidy_complex(p.0), tidy_complex(@calc.simplify(p.1))])))
        Err(msg) => raise EvalError("residues: " + msg)
      }
    }
    "contour_integral" | "contour" => {
      arity(name, a, 4, 4)
      let z = sym_name(a[1], "the variable")
      match @solve.contour_integral(a[0], z, disc_args(a, 2, name).unwrap()) {
        Ok(v) => tidy_complex(v)
        Err(msg) => raise EvalError("contour_integral: " + msg)
      }
    }
    "laurent" => {
      arity(name, a, 3, 4)
      let z = sym_name(a[1], "the variable of laurent")
      let n = if a.length() == 4 { int_arg(a[3], "the order") } else { 4 }
      @calc.series(a[0], z, a[2], n)
    }
    "is_analytic" | "analytic" | "holomorphic" => {
      arity(name, a, 1, 2)
      let z = main_var(a[0], a, 1, name)
      match @calc.is_analytic(a[0], z) {
        Some(b) => Bool(b)
        None => raise EvalError("is_analytic: cannot split the function into real and imaginary parts")
      }
    }
    "cauchy_riemann" => {
      // cauchy_riemann(u, v, x, y): the two equations u_x = v_y, u_y = -v_x.
      arity(name, a, 4, 4)
      let x = sym_name(a[2], "x")
      let y = sym_name(a[3], "y")
      let (u, v) = (a[0], a[1])
      let e1 = @calc.simplify(@expr.sub(@calc.diff(u, x), @calc.diff(v, y)))
      let e2 = @calc.simplify(@expr.add([@calc.diff(u, y), @calc.diff(v, x)]))
      Bool(e1.is_zero() && e2.is_zero())
    }
    "harmonic_conjugate" => {
      arity(name, a, 3, 3)
      let x = sym_name(a[1], "x")
      let y = sym_name(a[2], "y")
      match @calc.harmonic_conjugate(a[0], x, y) {
        Some(v) => v
        None => raise EvalError("harmonic_conjugate: the function is not harmonic, or the integrals failed")
      }
    }
    "cplot" | "domain_plot" | "complexplot" => {
      arity(name, a, 1, 6)
      let z = main_var(a[0], a, 1, name)
      let num = fn(i : Int, d : Int) -> Expr raise EvalError {
        if a.length() > i {
          match @expr.to_double(@expr.evalf(a[i])) {
            Some(v) => Expr::Float(v)
            None => raise EvalError("cplot: the ranges must be numbers")
          }
        } else {
          Expr::int(d)
        }
      }
      if a.length() != 1 && a.length() != 2 && a.length() != 4 && a.length() != 6 {
        raise EvalError("cplot expects (f, z), (f, z, re0, re1) or (f, z, re0, re1, im0, im1)")
      }
      let re0 = num(2, -2)
      let re1 = num(3, 2)
      let (im0, im1) = if a.length() == 6 { (num(4, -2), num(5, 2)) } else { (re0, re1) }
      let others = @expr.free_symbols(a[0]).filter(s => s != z)
      if others.length() > 0 {
        raise EvalError("cplot: the function depends on \{others.join(", ")}; give them values first")
      }
      Fn("ComplexPlot", [a[0], Sym(z), re0, re1, im0, im1])
    }
    _ => return None
  }
  Some(r)
}
