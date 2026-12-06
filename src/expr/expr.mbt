// Symbolic expressions.
//
// Expressions are immutable trees kept in a canonical form by the smart
// constructors in canon.mbt (`add`, `mul`, `pow`, `func`): sums and products
// are flattened, sorted and have like terms collected, so structural
// equality is a cheap and reliable first-line equality test.

///|
#derive(Eq, Hash)
pub(all) enum Expr {
  /// Exact rational number.
  Num(@num.Rational)
  /// Inexact floating point number.
  Float(Double)
  /// Free variable.
  Sym(String)
  /// Named constant: "pi", "E", "I", "oo", "-oo", "zoo", "nan".
  Const(String)
  /// Canonical sum, at least two terms.
  Add(Array[Expr])
  /// Canonical product, at least two factors, numeric coefficient first.
  Mul(Array[Expr])
  Pow(Expr, Expr)
  /// Function application: sin, log, abs, Integral, ...
  Fn(String, Array[Expr])
  List(Array[Expr])
  /// Relation: "=", "!=", "<", "<=", ">", ">=".
  Rel(String, Expr, Expr)
  Bool(Bool)
  Str(String)
}

///|
pub fn Expr::int(i : Int32) -> Expr {
  Num(@num.Rational::from_int(i))
}

///|
pub fn Expr::integer(i : @num.Integer) -> Expr {
  Num(@num.Rational::from_integer(i))
}

///|
pub fn Expr::rat(n : Int32, d : Int32) -> Expr {
  Num(@num.Rational::frac(n, d))
}

///|
pub fn Expr::sym(name : String) -> Expr {
  Sym(name)
}

///|
pub let zero : Expr = Expr::int(0)

///|
pub let one : Expr = Expr::int(1)

///|
pub let minus_one : Expr = Expr::int(-1)

///|
pub let two : Expr = Expr::int(2)

///|
pub let half : Expr = Expr::rat(1, 2)

///|
pub let pi : Expr = Const("pi")

///|
pub let e_const : Expr = Const("E")

///|
pub let imag : Expr = Const("I")

///|
pub let infinity : Expr = Const("oo")

///|
pub let neg_infinity : Expr = Const("-oo")

///|
pub let complex_infinity : Expr = Const("zoo")

///|
pub let nan : Expr = Const("nan")

///|
pub fn Expr::is_zero(self : Expr) -> Bool {
  match self {
    Num(r) => r.is_zero()
    Float(f) => f == 0.0
    _ => false
  }
}

///|
pub fn Expr::is_one(self : Expr) -> Bool {
  match self {
    Num(r) => r.is_one()
    _ => false
  }
}

///|
pub fn Expr::is_minus_one(self : Expr) -> Bool {
  match self {
    Num(r) => r.is_minus_one()
    _ => false
  }
}

///|
pub fn Expr::is_number(self : Expr) -> Bool {
  self is (Num(_) | Float(_))
}

///|
pub fn Expr::is_rational(self : Expr) -> Bool {
  self is Num(_)
}

///|
pub fn Expr::is_integer_num(self : Expr) -> Bool {
  match self {
    Num(r) => r.is_integer()
    _ => false
  }
}

///|
pub fn Expr::as_int(self : Expr) -> Int32? {
  match self {
    Num(r) => r.to_int()
    _ => None
  }
}

///|
pub fn Expr::as_rational(self : Expr) -> @num.Rational? {
  match self {
    Num(r) => Some(r)
    _ => None
  }
}

///|
pub fn Expr::is_infinite(self : Expr) -> Bool {
  self is Const("oo" | "-oo" | "zoo")
}

///|
pub fn Expr::is_nan(self : Expr) -> Bool {
  self is Const("nan")
}

///|
pub fn Expr::is_symbol(self : Expr) -> Bool {
  self is Sym(_)
}

///|
/// True for a negative real number, or a product with a negative coefficient.
pub fn Expr::is_negative_term(self : Expr) -> Bool {
  match self {
    Num(r) => r.is_neg()
    Float(f) => f < 0.0
    Const("-oo") => true
    Mul(fs) => fs[0].is_negative_term()
    _ => false
  }
}

///|
pub fn Expr::args(self : Expr) -> Array[Expr] {
  match self {
    Add(xs) | Mul(xs) | Fn(_, xs) | List(xs) => xs
    Pow(b, e) => [b, e]
    Rel(_, a, b) => [a, b]
    _ => []
  }
}

// ---------------------------------------------------------------------------
// Numeric coefficients: the exact/inexact numbers that canonical sums and
// products fold together.

///|
pub(all) enum Coef {
  Q(@num.Rational)
  F(Double)
}

///|
pub fn Coef::to_expr(self : Coef) -> Expr {
  match self {
    Q(r) => Num(r)
    F(f) => Float(f)
  }
}

///|
pub fn Coef::of(e : Expr) -> Coef? {
  match e {
    Num(r) => Some(Q(r))
    Float(f) => Some(F(f))
    _ => None
  }
}

///|
pub fn Coef::to_double(self : Coef) -> Double {
  match self {
    Q(r) => r.to_double()
    F(f) => f
  }
}

///|
pub fn Coef::add(self : Coef, o : Coef) -> Coef {
  match (self, o) {
    (Q(a), Q(b)) => Q(a + b)
    _ => F(self.to_double() + o.to_double())
  }
}

///|
pub fn Coef::mul(self : Coef, o : Coef) -> Coef {
  match (self, o) {
    (Q(a), Q(b)) => Q(a * b)
    _ => F(self.to_double() * o.to_double())
  }
}

///|
pub fn Coef::is_zero(self : Coef) -> Bool {
  match self {
    Q(r) => r.is_zero()
    F(f) => f == 0.0
  }
}

///|
pub fn Coef::is_one(self : Coef) -> Bool {
  match self {
    Q(r) => r.is_one()
    F(_) => false
  }
}

///|
pub fn Coef::sign(self : Coef) -> Int32 {
  match self {
    Q(r) => r.sign()
    F(f) => if f > 0.0 { 1 } else if f < 0.0 { -1 } else { 0 }
  }
}

///|
/// Splits a term into its numeric coefficient and the remaining factor.
pub fn Expr::split_coef(self : Expr) -> (Coef, Expr) {
  match self {
    Num(r) => (Q(r), one)
    Float(f) => (F(f), one)
    Mul(fs) =>
      match Coef::of(fs[0]) {
        Some(c) =>
          if fs.length() == 2 {
            (c, fs[1])
          } else {
            (c, Mul(fs[1:].to_owned()))
          }
        None => (Q(@num.Rational::one()), self)
      }
    _ => (Q(@num.Rational::one()), self)
  }
}

///|
/// Splits a factor into base and exponent.
pub fn Expr::base_exp(self : Expr) -> (Expr, Expr) {
  match self {
    Pow(b, e) => (b, e)
    _ => (self, one)
  }
}

///|
/// Numerator and denominator of a canonical expression (no expansion).
pub fn Expr::numer_denom(self : Expr) -> (Expr, Expr) {
  match self {
    Num(r) =>
      (
        Num(@num.Rational::from_integer(r.num())),
        Num(@num.Rational::from_integer(r.den())),
      )
    Pow(b, e) if e.is_negative_term() => (one, pow(b, neg(e)))
    Mul(fs) => {
      let ns : Array[Expr] = []
      let ds : Array[Expr] = []
      for f in fs {
        let (n, d) = f.numer_denom()
        ns.push(n)
        ds.push(d)
      }
      (mul(ns), mul(ds))
    }
    _ => (self, one)
  }
}
