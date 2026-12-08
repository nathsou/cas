// Special functions: gamma relatives, zeta, Lambert W, integrals of
// elementary functions, elliptic integrals and Bessel functions. The
// functions themselves live in @expr; these are their names.

///|
fn special_builtin(name : String, a : Array[Expr]) -> Expr? raise EvalError {
  let one_arg = (canonical : String) => {
    arity(name, a, 1, 1)
    thread(a[0], v => @expr.func(canonical, [v]))
  }
  let two_args = (canonical : String) => {
    arity(name, a, 2, 2)
    @expr.func(canonical, [a[0], a[1]])
  }
  let r = match name {
    "erfc" => one_arg("erfc")
    "zeta" => one_arg("zeta")
    "digamma" | "psi" => one_arg("digamma")
    "polygamma" => {
      arity(name, a, 2, 2)
      match a[0] {
        Num(r) if !r.is_integer() || r.is_neg() =>
          raise EvalError("polygamma(n, x) needs an integer n >= 0")
        _ => ()
      }
      @expr.func("polygamma", [a[0], a[1]])
    }
    "beta" => two_args("beta")
    "lambertw" | "productlog" => one_arg("lambertw")
    "Si" | "sin_integral" => one_arg("Si")
    "Ci" | "cos_integral" => one_arg("Ci")
    "Ei" | "exp_integral" | "expint" => one_arg("Ei")
    "li" | "log_integral" | "logint" => one_arg("li")
    "elliptic_k" | "ellipk" => one_arg("elliptic_k")
    "elliptic_e" | "ellipe" => one_arg("elliptic_e")
    "besselj" | "bessely" | "besseli" | "besselk" => {
      arity(name, a, 2, 2)
      thread(a[1], x => @expr.func(name, [a[0], x]))
    }
    "bernoulli" => {
      arity(name, a, 1, 1)
      match count_of(a[0], name, 5000) {
        Some(n) => Num(@expr.bernoulli_number(n))
        None => Fn(name, a)
      }
    }
    _ => return None
  }
  Some(r)
}
