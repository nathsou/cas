// Static analysis of cells: which names a cell defines and which it reads.
// The notebook uses this to re-run dependent cells.

///|
pub let builtin_names : Array[String] = [
  "expand", "factor", "simplify", "cancel", "together", "apart", "sqf", "trigsimp",
  "expand_trig", "expand_log", "logcombine", "powsimp", "trig_to_exp", "exp_to_trig",
  "numer", "denom", "gcd", "lcm", "degree", "coeffs", "coeff", "quo", "rem", "divide",
  "resultant", "discriminant", "diff", "integrate", "nintegrate", "limit", "series",
  "sum", "product", "solve", "nsolve", "roots", "subs", "N", "factorint", "isprime",
  "nextprime", "mod", "powmod", "re", "im", "conjugate", "arg", "lhs", "rhs", "length",
  "map", "select", "seq", "range", "total", "first", "last", "rest", "reverse", "sort",
  "flatten", "join", "max", "min", "det", "inv", "transpose", "rref", "rank", "nullspace",
  "trace", "charpoly", "eigenvals", "eigenvects", "identity", "zeros", "ones", "dot",
  "cross", "norm", "latex", "plot", "if", "clear", "factorial", "binomial", "sqrt",
  "root", "exp", "log", "ln", "sin", "cos", "tan", "cot", "sec", "csc", "asin", "acos",
  "atan", "sinh", "cosh", "tanh", "asinh", "acosh", "atanh", "abs", "floor", "ceil",
  "sign", "gamma", "erf", "pi", "oo", "I", "E",
  // number theory
  "primepi", "nthprime", "primes", "prevprime", "primefactors", "totient", "carmichael",
  "divisors", "numdivisors", "divisor_sigma", "mobius", "jacobi", "legendre", "modinv",
  "gcdex", "crt", "primitive_root", "discrete_log", "sqrtmod", "fibonacci", "lucas",
  "primorial", "isqrt", "iroot", "issquare", "listplot", "scatter",
  // complex analysis
  "expand_complex", "rectform", "from_polar", "cis", "residue", "residues", "poles",
  "contour_integral", "laurent", "is_analytic", "cauchy_riemann", "harmonic_conjugate",
  "cplot",
  // linear algebra
  "minor", "cofactor", "adjugate", "lu", "qr", "cholesky", "gram_schmidt",
  "diagonalize", "jordan", "minpoly", "expm", "matfun", "linsolve", "lstsq", "pinv",
  "singular_values", "neigenvals", "kron", "hstack", "vstack", "columnspace",
  "rowspace", "issymmetric", "projection",
]

///|
/// Names bound locally by a builtin call (the index of seq/sum/product).
fn bound_index(name : String, args : Array[Ast]) -> String? {
  match name {
    "seq" | "table" | "sum" | "product" =>
      if args.length() >= 4 && args[1] is AIdent(k) {
        Some(k)
      } else {
        None
      }
    _ => None
  }
}

///|
fn collect_uses(a : Ast, bound : Array[String], out : Array[String]) -> Unit {
  let add = fn(n : String) {
    if !bound.contains(n) && !out.contains(n) {
      out.push(n)
    }
  }
  match a {
    ANum(_) | AStr(_) => ()
    AIdent(n) => add(n)
    ACall(n, args) => {
      add(n)
      match bound_index(n, args) {
        Some(k) => {
          let inner = bound.copy()
          inner.push(k)
          for x in args {
            collect_uses(x, inner, out)
          }
        }
        None =>
          for x in args {
            collect_uses(x, bound, out)
          }
      }
    }
    AList(xs) =>
      for x in xs {
        collect_uses(x, bound, out)
      }
    ABin(_, x, y) | AIndex(x, y) => {
      collect_uses(x, bound, out)
      collect_uses(y, bound, out)
    }
    ANeg(x) | APostfix(_, x) => collect_uses(x, bound, out)
    ALambda(ps, body) => {
      let inner = bound.copy()
      inner.push_iter(ps.iter())
      collect_uses(body, inner, out)
    }
  }
}

///|
/// (defined names, used names) of a cell's source.
pub fn analyze(src : String) -> (Array[String], Array[String]) raise LangError {
  let defs : Array[String] = []
  let uses : Array[String] = []
  for st in parse_program(src) {
    match st.kind {
      Assign(n, rhs) => {
        collect_uses(rhs, [], uses)
        if !defs.contains(n) {
          defs.push(n)
        }
      }
      FnDef(n, ps, body) => {
        collect_uses(body, ps + [n], uses)
        if !defs.contains(n) {
          defs.push(n)
        }
      }
      ExprStmt(e) => collect_uses(e, [], uses)
    }
  }
  // A name defined earlier in the same cell is not an outside dependency,
  // but a name used before its definition (x = x + 1) still is.
  (defs, uses)
}
