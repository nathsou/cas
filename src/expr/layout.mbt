// 2D layout shared by the LaTeX and MathML renderers.

///|
pub(all) enum Box {
  NumAtom(String)
  Ident(String)
  ConstAtom(String)
  FnName(String)
  Op(String)
  Text(String)
  Row(Array[Box])
  Frac(Box, Box)
  Sup(Box, Box)
  SubSup(Box, Box?, Box?)
  Under(Box, Box)
  Sqrt(Box)
  Root(Box, Box)
  Paren(Box)
  Brackets(Box)
  Bars(Box)
  Matrix(Array[Array[Box]])
}

///|
fn pbox(b : Box, cond : Bool) -> Box {
  if cond {
    Paren(b)
  } else {
    b
  }
}

///|
fn is_matrix(xs : Array[Expr]) -> Bool {
  if xs.length() == 0 {
    return false
  }
  guard xs[0] is List(first) && first.length() > 0 else { return false }
  // Rows of plain entries only: a list of matrices stays a list.
  xs.iter().all(r => {
    r is List(row) &&
    row.length() == first.length() &&
    !row.iter().any(c => c is List(_))
  })
}

///|
pub fn layout(e : Expr) -> Box {
  lay(e, 0)
}

///|
fn lay(e : Expr, ctx : Int32) -> Box {
  match e {
    Num(r) =>
      if r.is_integer() {
        let n = r.num()
        if n.is_neg() {
          pbox(Row([Op("-"), NumAtom(n.neg().to_string())]), ctx > prec_add)
        } else {
          NumAtom(n.to_string())
        }
      } else {
        let f = Frac(
          NumAtom(r.num().abs().to_string()),
          NumAtom(r.den().to_string()),
        )
        if r.is_neg() {
          pbox(Row([Op("-"), f]), ctx > prec_add)
        } else {
          pbox(f, ctx >= prec_pow)
        }
      }
    Float(f) =>
      if f < 0.0 {
        pbox(Row([Op("-"), NumAtom(format_double(-f))]), ctx > prec_add)
      } else {
        NumAtom(format_double(f))
      }
    Sym(s) => Ident(s)
    Const("-oo") => pbox(Row([Op("-"), ConstAtom("oo")]), ctx > prec_add)
    Const(c) => ConstAtom(c)
    Add(ts) => {
      let items : Array[Box] = []
      for i, t in display_terms(ts) {
        if i == 0 {
          items.push(lay(t, if t is Add(_) { prec_add + 1 } else { prec_add }))
        } else if t.is_negative_term() {
          items.push(Op("-"))
          items.push(lay(neg_display(t), prec_add + 1))
        } else {
          items.push(Op("+"))
          items.push(lay(t, prec_add + 1))
        }
      }
      pbox(Row(items), ctx > prec_add)
    }
    Mul(_) => {
      let (negative, nums, dens) = split_fraction(e)
      let num_box = product_box(nums)
      let body = if dens.length() == 0 {
        num_box
      } else {
        Frac(num_box, product_box(dens))
      }
      if negative {
        pbox(Row([Op("-"), body]), ctx > prec_add)
      } else {
        pbox(body, ctx > prec_mul || (ctx >= prec_pow && dens.length() > 0))
      }
    }
    Pow(Const("E"), x) => Sup(ConstAtom("E"), lay(x, 0))
    Pow(b, Num(r)) if r == @num.Rational::frac(1, 2) => Sqrt(lay(b, 0))
    Pow(b, Num(r)) if r.num().is_one() && r.den().to_int() is Some(n) && n > 2 =>
      Root(lay(b, 0), NumAtom(n.to_string()))
    Pow(b, x) if x.is_negative_term() =>
      pbox(Frac(NumAtom("1"), lay(pow(b, neg(x)), 0)), ctx >= prec_pow)
    Pow(Fn(name, args), x) if !(name is ("abs" | "factorial")) &&
      args.length() == 1 =>
      // sin(x)^2 renders as sin^2(x).
      Row([Sup(FnName(name), lay(x, 0)), Paren(lay(args[0], 0))])
    Pow(b, x) => {
      let bb = match b {
        Num(r) => pbox(lay(b, prec_pow + 1), r.is_neg() || !r.is_integer())
        _ => lay(b, prec_pow + 1)
      }
      Sup(bb, lay(x, 0))
    }
    Fn("abs", [x]) => Bars(lay(x, 0))
    Fn("factorial", [x]) => Row([lay(x, prec_atom), Op("!")])
    Fn("floor", [x]) => Row([Op("⌊"), lay(x, 0), Op("⌋")])
    Fn("ceil", [x]) => Row([Op("⌈"), lay(x, 0), Op("⌉")])
    Fn("binomial", [n, k]) => Paren(Matrix([[lay(n, 0)], [lay(k, 0)]]))
    Fn("Integral", [f, x]) =>
      pbox(
        Row([
          Op("∫"),
          lay(f, prec_mul),
          Op("\\,"),
          Ident("d"),
          lay(x, prec_atom),
        ]),
        ctx > prec_add,
      )
    Fn("Integral", [f, x, a, b]) =>
      pbox(
        Row([
          SubSup(Op("∫"), Some(lay(a, 0)), Some(lay(b, 0))),
          lay(f, prec_mul),
          Op("\\,"),
          Ident("d"),
          lay(x, prec_atom),
        ]),
        ctx > prec_add,
      )
    Fn("Derivative", [f, x]) =>
      Row([
        Frac(Ident("d"), Row([Ident("d"), lay(x, prec_atom)])),
        lay(f, prec_pow),
      ])
    Fn("Limit", [f, x, a]) =>
      Row([
        Under(FnName("lim"), Row([lay(x, 0), Op("→"), lay(a, 0)])),
        lay(f, prec_mul),
      ])
    Fn("Sum", [f, k, a, b]) =>
      pbox(
        Row([
          SubSup(
            Op("∑"),
            Some(Row([lay(k, 0), Op("="), lay(a, 0)])),
            Some(lay(b, 0)),
          ),
          lay(f, prec_mul),
        ]),
        ctx > prec_add,
      )
    Fn("Lambda", [List(ps), body, ..]) => {
      let items : Array[Box] = []
      for i, a in ps {
        if i > 0 {
          items.push(Op(","))
        }
        items.push(lay(a, 0))
      }
      let head = if ps.length() == 1 { items[0] } else { Paren(Row(items)) }
      pbox(Row([head, Op("↦"), lay(body, 0)]), ctx > 0)
    }
    // p[1] shown as a subscript, p₁.
    Fn("bigfloat", [Num(m), Num(k)]) =>
      NumAtom(format_bigfloat(m.num(), k.to_int().unwrap_or(0)))
    Fn("index", [a, Fn("span", [lo, hi])]) =>
      SubSup(lay(a, prec_atom), Some(Row([lay(lo, 0), Op(".."), lay(hi, 0)])), None)
    Fn("index", [a, i]) => SubSup(lay(a, prec_atom), Some(lay(i, 0)), None)
    Fn(("besselj" | "bessely" | "besseli" | "besselk") as name, [nu, x]) => {
      let letter = match name {
        "besselj" => "J"
        "bessely" => "Y"
        "besseli" => "I"
        _ => "K"
      }
      Row([SubSup(FnName(letter), Some(lay(nu, 0)), None), Paren(lay(x, 0))])
    }
    Fn("polygamma", [n, x]) =>
      Row([SubSup(FnName("digamma"), None, Some(Paren(lay(n, 0)))), Paren(lay(x, 0))])
    Fn(name, args) => {
      let items : Array[Box] = []
      for i, a in args {
        if i > 0 {
          items.push(Op(","))
        }
        items.push(lay(a, 0))
      }
      Row([FnName(name), Paren(Row(items))])
    }
    List(xs) =>
      if is_matrix(xs) {
        Brackets(
          Matrix(
            xs.map(r => {
              match r {
                List(row) => row.map(c => lay(c, 0))
                _ => []
              }
            }),
          ),
        )
      } else {
        let items : Array[Box] = []
        for i, a in xs {
          if i > 0 {
            items.push(Op(","))
          }
          items.push(lay(a, 0))
        }
        Brackets(Row(items))
      }
    Rel(op, a, b) => {
      let sym = match op {
        "<=" => "≤"
        ">=" => "≥"
        "!=" => "≠"
        _ => op
      }
      pbox(
        Row([lay(a, prec_rel + 1), Op(sym), lay(b, prec_rel + 1)]),
        ctx > prec_rel,
      )
    }
    Bool(b) => Text(b.to_string())
    Str(s) => Text(s)
  }
}

///|
/// Implicit multiplication, with an explicit dot between adjacent numbers.
fn product_box(fs : Array[Expr]) -> Box {
  if fs.length() == 0 {
    return NumAtom("1")
  }
  if fs.length() == 1 {
    // Alone in a numerator or denominator: no parentheses needed.
    return lay(fs[0], 0)
  }
  let items : Array[Box] = []
  for i, f in fs {
    if i > 0 {
      let starts_numeric = match f {
        Num(_) | Float(_) => true
        Pow(Num(_), _) => true
        _ => false
      }
      items.push(if starts_numeric { Op("·") } else { Op("") })
    }
    items.push(lay(f, prec_mul))
  }
  Row(items)
}

// ---------------------------------------------------------------------------
// LaTeX

///|
let greek : Array[String] = [
  "alpha", "beta", "gamma", "delta", "epsilon", "zeta", "eta", "theta", "iota", "kappa",
  "lambda", "mu", "nu", "xi", "omicron", "rho", "sigma", "tau", "upsilon", "phi",
  "chi", "psi", "omega", "Gamma", "Delta", "Theta", "Lambda", "Xi", "Pi", "Sigma",
  "Phi", "Psi", "Omega",
]

///|
let greek_unicode : Array[String] = [
  "α", "β", "γ", "δ", "ε", "ζ", "η", "θ", "ι", "κ", "λ", "μ", "ν", "ξ",
  "ο", "ρ", "σ", "τ", "υ", "φ", "χ", "ψ", "ω", "Γ", "Δ", "Θ", "Λ", "Ξ",
  "Π", "Σ", "Φ", "Ψ", "Ω",
]

///|
let latex_functions : Array[String] = [
  "sin", "cos", "tan", "cot", "sec", "csc", "sinh", "cosh", "tanh", "coth", "log",
  "ln", "exp", "lim", "max", "min", "det", "gcd", "arcsin", "arccos", "arctan",
]

///|
fn latex_ident(s : String) -> String {
  if greek.contains(s) {
    return "\\" + s
  }
  // x1 -> x_{1}, x_1 -> x_{1}
  match s.find("_") {
    Some(i) if i > 0 =>
      return latex_ident(s[:i].to_owned()) +
        "_{" +
        latex_ident(s[i + 1:].to_owned()) +
        "}"
    _ => ()
  }
  if s.length() == 1 {
    s
  } else {
    "\\mathit{" + s + "}"
  }
}

///|
fn latex_fn_name(s : String) -> String {
  match s {
    "gamma" => return "\\Gamma"
    "zeta" => return "\\zeta"
    "digamma" => return "\\psi"
    "beta" => return "\\mathrm{B}"
    "lambertw" => return "W"
    "elliptic_k" => return "K"
    "elliptic_e" => return "E"
    _ => ()
  }
  let mapped = match s {
    "asin" => "arcsin"
    "acos" => "arccos"
    "atan" => "arctan"
    _ => s
  }
  if latex_functions.contains(mapped) {
    "\\" + mapped
  } else if mapped.length() == 1 {
    mapped
  } else {
    "\\operatorname{" + mapped + "}"
  }
}

///|
pub fn to_latex(e : Expr) -> String {
  let sb = StringBuilder()
  latex_box(layout(e), sb)
  sb.to_string()
}

///|
fn latex_box(b : Box, sb : StringBuilder) -> Unit {
  match b {
    NumAtom(s) => sb.write_string(s)
    Ident(s) => sb.write_string(latex_ident(s))
    ConstAtom(c) =>
      sb.write_string(
        match c {
          "pi" => "\\pi"
          "E" => "e"
          "euler_gamma" => "\\gamma"
          "I" => "i"
          "oo" => "\\infty"
          "zoo" => "\\tilde{\\infty}"
          "nan" => "\\mathrm{NaN}"
          _ => c
        },
      )
    FnName(s) => sb.write_string(latex_fn_name(s))
    Op(s) =>
      sb.write_string(
        match s {
          "+" => " + "
          "-" => " - "
          "·" => " \\cdot "
          "" => " "
          "," => ", "
          "=" => " = "
          "<" => " < "
          ">" => " > "
          "≤" => " \\le "
          "≥" => " \\ge "
          "≠" => " \\ne "
          "→" => " \\to "
          "↦" => " \\mapsto "
          "∫" => "\\int "
          "∑" => "\\sum "
          "⌊" => "\\left\\lfloor "
          "⌋" => "\\right\\rfloor "
          "⌈" => "\\left\\lceil "
          "⌉" => "\\right\\rceil "
          _ => s
        },
      )
    Text(s) => sb.write_string("\\text{" + s + "}")
    Row(items) =>
      for i, it in items {
        // A leading minus needs no surrounding spaces.
        if i == 0 && it is Op("-") {
          sb.write_string("-")
        } else {
          latex_box(it, sb)
        }
      }
    Frac(n, d) => {
      sb.write_string("\\frac{")
      latex_box(n, sb)
      sb.write_string("}{")
      latex_box(d, sb)
      sb.write_string("}")
    }
    Sup(FnName(_) as base, ex) => {
      latex_box(base, sb)
      sb.write_string("^{")
      latex_box(ex, sb)
      sb.write_string("}")
    }
    Sup(base, ex) => {
      sb.write_string("{")
      latex_box(base, sb)
      sb.write_string("}^{")
      latex_box(ex, sb)
      sb.write_string("}")
    }
    SubSup(base, lo, hi) => {
      latex_box(base, sb)
      if lo is Some(l) {
        sb.write_string("_{")
        latex_box(l, sb)
        sb.write_string("}")
      }
      if hi is Some(h) {
        sb.write_string("^{")
        latex_box(h, sb)
        sb.write_string("}")
      }
      sb.write_string(" ")
    }
    Under(base, lo) => {
      latex_box(base, sb)
      sb.write_string("_{")
      latex_box(lo, sb)
      sb.write_string("} ")
    }
    Sqrt(x) => {
      sb.write_string("\\sqrt{")
      latex_box(x, sb)
      sb.write_string("}")
    }
    Root(x, n) => {
      sb.write_string("\\sqrt[")
      latex_box(n, sb)
      sb.write_string("]{")
      latex_box(x, sb)
      sb.write_string("}")
    }
    Paren(x) => {
      sb.write_string("\\left(")
      latex_box(x, sb)
      sb.write_string("\\right)")
    }
    Brackets(Matrix(rows)) => {
      sb.write_string("\\begin{bmatrix}")
      latex_rows(rows, sb)
      sb.write_string("\\end{bmatrix}")
    }
    Brackets(x) => {
      sb.write_string("\\left[")
      latex_box(x, sb)
      sb.write_string("\\right]")
    }
    Bars(x) => {
      sb.write_string("\\left|")
      latex_box(x, sb)
      sb.write_string("\\right|")
    }
    Matrix(rows) => {
      sb.write_string("\\begin{matrix}")
      latex_rows(rows, sb)
      sb.write_string("\\end{matrix}")
    }
  }
}

///|
fn latex_rows(rows : Array[Array[Box]], sb : StringBuilder) -> Unit {
  for i, row in rows {
    if i > 0 {
      sb.write_string(" \\\\ ")
    }
    for j, c in row {
      if j > 0 {
        sb.write_string(" & ")
      }
      latex_box(c, sb)
    }
  }
}

// ---------------------------------------------------------------------------
// MathML (presentation markup, rendered natively by modern browsers)

///|
fn xml_escape(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    match c {
      '<' => sb.write_string("&lt;")
      '>' => sb.write_string("&gt;")
      '&' => sb.write_string("&amp;")
      '"' => sb.write_string("&quot;")
      _ => sb.write_char(c)
    }
  }
  sb.to_string()
}

///|
pub fn to_mathml(e : Expr, display~ : Bool = true) -> String {
  let sb = StringBuilder()
  sb.write_string(if display { "<math display=\"block\">" } else { "<math>" })
  mathml_box(layout(e), sb)
  sb.write_string("</math>")
  sb.to_string()
}

///|
fn mathml_ident(s : String) -> String {
  match greek.search(s) {
    Some(i) => return "<mi>" + greek_unicode[i] + "</mi>"
    None => ()
  }
  match s.find("_") {
    Some(i) if i > 0 =>
      return "<msub>" +
        mathml_ident(s[:i].to_owned()) +
        mathml_ident(s[i + 1:].to_owned()) +
        "</msub>"
    _ => ()
  }
  "<mi>" + xml_escape(s) + "</mi>"
}

///|
fn mathml_box(b : Box, sb : StringBuilder) -> Unit {
  match b {
    NumAtom(s) => sb.write_string("<mn>" + s + "</mn>")
    Ident(s) => sb.write_string(mathml_ident(s))
    ConstAtom(c) =>
      sb.write_string(
        match c {
          "pi" => "<mi>π</mi>"
          "E" => "<mi mathvariant=\"normal\">e</mi>"
          "euler_gamma" => "<mi>γ</mi>"
          "I" => "<mi mathvariant=\"normal\">i</mi>"
          "oo" => "<mi>∞</mi>"
          "zoo" => "<mover><mi>∞</mi><mo>~</mo></mover>"
          "nan" => "<mi mathvariant=\"normal\">NaN</mi>"
          _ => "<mi>" + xml_escape(c) + "</mi>"
        },
      )
    FnName(s) =>
      sb.write_string(
        "<mi>" +
        xml_escape(
          match s {
            "asin" => "arcsin"
            "acos" => "arccos"
            "atan" => "arctan"
            "gamma" => "Γ"
            "zeta" => "ζ"
            "digamma" => "ψ"
            "beta" => "B"
            "lambertw" => "W"
            "elliptic_k" => "K"
            "elliptic_e" => "E"
            _ => s
          },
        ) +
        "</mi><mo>&#x2061;</mo>",
      )
    Op("") => sb.write_string("<mo>&#x2062;</mo>")
    Op("\\,") => sb.write_string("<mspace width=\"0.17em\"/>")
    Op("·") => sb.write_string("<mo>·</mo>")
    Op("∫") => sb.write_string("<mo largeop=\"true\">∫</mo>")
    Op("∑") => sb.write_string("<mo largeop=\"true\">∑</mo>")
    Op("-") => sb.write_string("<mo>−</mo>")
    Op(s) => sb.write_string("<mo>" + xml_escape(s) + "</mo>")
    Text(s) => sb.write_string("<mtext>" + xml_escape(s) + "</mtext>")
    Row(items) => {
      sb.write_string("<mrow>")
      for it in items {
        mathml_box(it, sb)
      }
      sb.write_string("</mrow>")
    }
    Frac(n, d) => {
      sb.write_string("<mfrac>")
      mathml_wrap(n, sb)
      mathml_wrap(d, sb)
      sb.write_string("</mfrac>")
    }
    Sup(base, ex) => {
      sb.write_string("<msup>")
      mathml_wrap(base, sb)
      mathml_wrap(ex, sb)
      sb.write_string("</msup>")
    }
    SubSup(base, lo, hi) =>
      match (lo, hi) {
        (Some(l), Some(h)) => {
          sb.write_string("<msubsup>")
          mathml_wrap(base, sb)
          mathml_wrap(l, sb)
          mathml_wrap(h, sb)
          sb.write_string("</msubsup>")
        }
        (Some(l), None) => {
          sb.write_string("<msub>")
          mathml_wrap(base, sb)
          mathml_wrap(l, sb)
          sb.write_string("</msub>")
        }
        (None, Some(h)) => {
          sb.write_string("<msup>")
          mathml_wrap(base, sb)
          mathml_wrap(h, sb)
          sb.write_string("</msup>")
        }
        (None, None) => mathml_box(base, sb)
      }
    Under(base, lo) => {
      sb.write_string("<munder>")
      mathml_wrap(base, sb)
      mathml_wrap(lo, sb)
      sb.write_string("</munder>")
    }
    Sqrt(x) => {
      sb.write_string("<msqrt>")
      mathml_box(x, sb)
      sb.write_string("</msqrt>")
    }
    Root(x, n) => {
      sb.write_string("<mroot>")
      mathml_wrap(x, sb)
      mathml_wrap(n, sb)
      sb.write_string("</mroot>")
    }
    Paren(x) => fenced("(", ")", x, sb)
    Brackets(x) => fenced("[", "]", x, sb)
    Bars(x) => fenced("|", "|", x, sb)
    Matrix(rows) => {
      sb.write_string("<mtable>")
      for row in rows {
        sb.write_string("<mtr>")
        for c in row {
          sb.write_string("<mtd>")
          mathml_box(c, sb)
          sb.write_string("</mtd>")
        }
        sb.write_string("</mtr>")
      }
      sb.write_string("</mtable>")
    }
  }
}

///|
fn fenced(open : String, close : String, x : Box, sb : StringBuilder) -> Unit {
  if open == "[" && x is Matrix(_) {
    // Brackets drawn with CSS: stretchy operators need a math font with a
    // MATH table, which many systems lack.
    sb.write_string("<mrow class=\"bmatrix\">")
    mathml_box(x, sb)
    sb.write_string("</mrow>")
    return
  }
  sb.write_string("<mrow><mo stretchy=\"true\">" + open + "</mo>")
  mathml_box(x, sb)
  sb.write_string("<mo stretchy=\"true\">" + close + "</mo></mrow>")
}

///|
/// Child of a fixed-arity element: must be a single element.
fn mathml_wrap(b : Box, sb : StringBuilder) -> Unit {
  match b {
    Row(_) | NumAtom(_) | Ident(_) | Text(_) => mathml_box(b, sb)
    _ => {
      sb.write_string("<mrow>")
      mathml_box(b, sb)
      sb.write_string("</mrow>")
    }
  }
}
