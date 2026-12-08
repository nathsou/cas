///|
/// The expression an expression's syntax spells, without evaluating it:
/// `isprime(t)` stays a call to isprime.
pub fn quote_ast(a : Ast) -> Expr {
  match a {
    ANum(s) =>
      match @num.Integer::parse(s) {
        Some(i) => Expr::integer(i)
        None =>
          match parse_decimal(s) {
            Some(d) => Float(d)
            None => Sym(s)
          }
      }
    AStr(s) => Str(s)
    AIdent(n) => Sym(n)
    ACall(n, args) => Fn(n, args.map(quote_ast))
    AList(xs) => List(xs.map(quote_ast))
    ABin("+", x, y) => Add([quote_ast(x), quote_ast(y)])
    ABin("-", x, y) => Add([quote_ast(x), Mul([Expr::int(-1), quote_ast(y)])])
    ABin("*", x, y) => Mul([quote_ast(x), quote_ast(y)])
    ABin("/", x, y) => Mul([quote_ast(x), Pow(quote_ast(y), Expr::int(-1))])
    ABin("^", x, y) => Pow(quote_ast(x), quote_ast(y))
    ABin(op, x, y) => Rel(op, quote_ast(x), quote_ast(y))
    ANeg(x) => Mul([Expr::int(-1), quote_ast(x)])
    APostfix("!", x) => Fn("factorial", [quote_ast(x)])
    APostfix(_, x) => Fn("transpose", [quote_ast(x)])
    AIndex(x, i) => Fn("index", [quote_ast(x), quote_ast(i)])
    ALambda(ps, body) =>
      Fn("Lambda", [List(ps.map(p => Expr::Sym(p))), quote_ast(body)])
    ABlock(stmts, _) => quote_block(stmts, quote_ast)
    AAssign(_, x) | AUnpack(_, x) | AReturn(x) => quote_ast(x)
    AYield(x) => Fn("yield", [quote_ast(x)])
    AFor(vars, iter, body) =>
      Fn("for", [List(vars.map(v => Expr::Sym(v))), quote_ast(iter), quote_ast(body)])
    AWhile(c, body) => Fn("while", [quote_ast(c), quote_ast(body)])
    AComp(body, clauses, _) => {
      let parts = [quote_ast(body)]
      for c in clauses {
        match c {
          CFor(vars, iter) =>
            parts.push(Fn("for", [List(vars.map(v => Expr::Sym(v))), quote_ast(iter)]))
          CIf(c) => parts.push(Fn("if", [quote_ast(c)]))
        }
      }
      Fn("comprehension", parts)
    }
    ABreak => Sym("break")
    AContinue => Sym("continue")
  }
}

///|
/// A block as the expression it comes to: the values it assigns substituted
/// into its last statement, in order.
pub fn quote_block(stmts : Array[Ast], quote : (Ast) -> Expr) -> Expr {
  let m : Map[String, Expr] = Map([])
  let mut last : Expr = Str("")
  for st in stmts {
    let v = @expr.subs_map(quote(st), m)
    if st is AAssign(name, _) {
      m[name] = v
    }
    last = v
  }
  last
}
