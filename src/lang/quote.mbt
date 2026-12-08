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
    ABlock(items, result) => quote_block(items, result, quote_ast)
  }
}

///|
/// A block as the expression it comes to: its local values substituted
/// into its result, in order.
pub fn quote_block(
  items : Array[(String, Ast)],
  result : Ast,
  quote : (Ast) -> Expr,
) -> Expr {
  let m : Map[String, Expr] = Map([])
  for item in items {
    let v = @expr.subs_map(quote(item.1), m)
    if item.0 != "" {
      m[item.0] = v
    }
  }
  @expr.subs_map(quote(result), m)
}
