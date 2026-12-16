// Lexer and parser for the input language.
//
//   x := 3            assignment       f(x) := x^2     function definition
//   x = 3             (top level, plain name) assignment, else an equation
//   solve(x^2 = 4, x) equations use =, also ==, !=, <, <=, >, >=
//   [1, 2], [[1, 2], [3, 4]]   lists and matrices; m[1][2] indexes from 1
//   k -> k^2          lambda           2x, 3(x+1)      implicit products
//   # comment         ; separates statements and hides the result

///|
#derive(Eq)
pub(all) enum Tok {
  TNum(String)
  TIdent(String)
  TStr(String)
  TOp(String)
  TNewline
  TEof
}

///|
pub(all) struct Token {
  tok : Tok
  line : Int
  col : Int
}

///|
pub(all) suberror LangError {
  LangError(String, Int, Int)
}

///|
fn is_ident_start(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_' || c.to_int() > 127
}

///|
/// The token of a dot at the start of a line (see `tokenize`).
let chain_dot = ". "

///|
/// Whether the next line, from `i`, goes on with a chain: `|> f` or
/// `.f(…)`, so that a pipeline can be written one step per line.
fn continues_chain(chars : Array[Char], i : Int) -> Bool {
  let mut j = i
  while j < chars.length() &&
        (chars[j] == ' ' || chars[j] == '\t' || chars[j] == '\r' || chars[j] == '\n') {
    j += 1
  }
  if j + 1 >= chars.length() {
    return false
  }
  (chars[j] == '|' && chars[j + 1] == '>') ||
  (chars[j] == '.' && is_ident_start(chars[j + 1]))
}

///|
fn is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

///|
let two_char_ops : Array[String] = [
  ":=", "==", "!=", "<=", ">=", "->", "**", "..", "|>", "+=", "-=", "*=", "/=",
]

///|
pub fn tokenize(src : String) -> Array[Token] raise LangError {
  let chars = src.iter().collect()
  let toks : Array[Token] = []
  let mut i = 0
  let mut line = 1
  let mut col = 1
  // Open brackets: newlines inside ( and [ continue the line; inside { }
  // they separate the statements of a block.
  let open : Array[Char] = []
  let n = chars.length()
  let push = fn(t : Tok, l : Int, c : Int) { toks.push({ tok: t, line: l, col: c }) }
  while i < n {
    let c = chars[i]
    let start_col = col
    if c == '\n' {
      // Newlines separate statements only outside brackets and when the
      // previous token does not expect a continuation.
      let cont = match toks.last() {
        Some({ tok: TOp(op), .. }) =>
          op != ")" && op != "]" && op != "}" && op != "!" && op != "'" && op != ";"
        _ => false
      }
      let separates = match open.last() {
        None | Some('{') => true
        _ => false
      }
      if separates && !cont && !continues_chain(chars, i + 1) {
        push(TNewline, line, col)
      }
      i += 1
      line += 1
      col = 1
      continue
    }
    if c == ' ' || c == '\t' || c == '\r' {
      i += 1
      col += 1
      continue
    }
    if c == '#' {
      while i < n && chars[i] != '\n' {
        i += 1
      }
      continue
    }
    if is_digit(c) || (c == '.' && i + 1 < n && is_digit(chars[i + 1])) {
      let sb = StringBuilder()
      while i < n && (is_digit(chars[i]) || chars[i] == '.') {
        // Stop before a second dot, before `..` (as in xs[2..5]) and before
        // a method call (as in 2.5.floor).
        if chars[i] == '.' &&
          (
            sb.to_string().contains(".") ||
            (i + 1 < n && (chars[i + 1] == '.' || is_ident_start(chars[i + 1])))
          ) {
          break
        }
        sb.write_char(chars[i])
        i += 1
        col += 1
      }
      if i < n && (chars[i] == 'e' || chars[i] == 'E') {
        // Exponent only when followed by digits (else 2e is 2*e).
        let mut j = i + 1
        if j < n && (chars[j] == '+' || chars[j] == '-') {
          j += 1
        }
        if j < n && is_digit(chars[j]) {
          sb.write_char('e')
          i += 1
          col += 1
          while i < n && (is_digit(chars[i]) || chars[i] == '+' || chars[i] == '-') {
            sb.write_char(chars[i])
            i += 1
            col += 1
          }
        }
      }
      push(TNum(sb.to_string()), line, start_col)
      continue
    }
    // Relation symbols as typed or pasted: ≤ ≥ ≠ ⇔.
    let uni = match c {
      '≤' => "<="
      '≥' => ">="
      '≠' => "!="
      '⇔' | '⟺' => "<=>"
      _ => ""
    }
    if uni != "" {
      push(TOp(uni), line, start_col)
      i += 1
      col += 1
      continue
    }
    if is_ident_start(c) {
      let sb = StringBuilder()
      while i < n && (is_ident_start(chars[i]) || is_digit(chars[i])) {
        sb.write_char(chars[i])
        i += 1
        col += 1
      }
      push(TIdent(sb.to_string()), line, start_col)
      continue
    }
    if c == '"' {
      let sb = StringBuilder()
      i += 1
      col += 1
      while i < n && chars[i] != '"' {
        sb.write_char(chars[i])
        i += 1
        col += 1
      }
      if i >= n {
        raise LangError("unterminated string", line, start_col)
      }
      i += 1
      col += 1
      push(TStr(sb.to_string()), line, start_col)
      continue
    }
    if c == '<' && i + 2 < n && chars[i + 1] == '=' && chars[i + 2] == '>' {
      push(TOp("<=>"), line, start_col)
      i += 3
      col += 3
      continue
    }
    if i + 1 < n {
      let two = String::from_array([c, chars[i + 1]])
      if two_char_ops.contains(two) {
        push(TOp(if two == "**" { "^" } else { two }), line, start_col)
        i += 2
        col += 2
        continue
      }
    }
    match c {
      '(' | '[' | '{' => open.push(c)
      ')' | ']' | '}' => open.pop() |> ignore
      _ => ()
    }
    // A dot that starts a line continues a chain: it applies to all that
    // comes before, as a pipe does, and not to the last step alone.
    if c == '.' && toks.length() > 0 && toks[toks.length() - 1].line < line {
      push(TOp(chain_dot), line, start_col)
      i += 1
      col += 1
      continue
    }
    if "+-*/^()[]{},;=<>!'.".contains_char(c) {
      push(TOp(c.to_string()), line, start_col)
      i += 1
      col += 1
      continue
    }
    raise LangError("unexpected character '\{c}'", line, start_col)
  }
  push(TEof, line, col)
  toks
}

///|
pub(all) enum Ast {
  ANum(String)
  AStr(String)
  AIdent(String)
  ACall(String, Array[Ast])
  AList(Array[Ast])
  ABin(String, Ast, Ast)
  ANeg(Ast)
  APostfix(String, Ast)
  AIndex(Ast, Ast)
  ALambda(Array[String], Ast)
  // { stmt; …; stmt }, whose value is that of the last statement. A block
  // used as a value has its own scope (`true`); the body of an if, for or
  // while shares the scope around it (`false`).
  ABlock(Array[Ast], Bool)
  // name = value, as a statement of a block.
  AAssign(String, Ast)
  // [a, b] = value: the entries of a list into several variables.
  AUnpack(Array[String], Ast)
  // for x in xs { body }; for [a, b] in pairs { body }
  AFor(Array[String], Ast, Ast)
  // while condition { body }
  AWhile(Ast, Ast)
  // [e for x in xs if c …], or a set {e for …} (`true`)
  AComp(Ast, Array[Clause], Bool)
  ABreak
  AContinue
  AReturn(Ast)
  // yield value, in a function that then gives an iterator
  AYield(Ast)
} derive(Eq, Hash)

///|
/// A clause of a comprehension.
pub(all) enum Clause {
  CFor(Array[String], Ast)
  CIf(Ast)
} derive(Eq, Hash)

///|
/// Whether a block may assign the name: not a constant, except `i` and `e`,
/// which are common names for variables (a local `i` hides the imaginary
/// unit, which remains `I`).
fn assignable_locally(name : String) -> Bool {
  constant(name) is None || name is ("i" | "e")
}

///|
/// Words of the language that are not names.
fn is_keyword(name : String) -> Bool {
  name is ("for" | "in" | "else" | "break" | "continue" | "return" | "yield")
}

///|
pub(all) enum StmtKind {
  Assign(String, Ast)
  FnDef(String, Array[String], Ast)
  ExprStmt(Ast)
  // derive e = e' = …, optionally stored under a name (r = derive …).
  Derive(String?, Ast, Array[DStep])
  // goal lhs = rhs
  Goal(Ast)
  // assume x > 0, n in Integers
  Assume(Array[Ast])
}

///|
/// A step of a derivation: `= e by hint`, on its own line or the same one.
pub(all) struct DStep {
  rel : String
  expr : Ast
  hint : Ast?
  line : Int32
}

///|
pub(all) struct Stmt {
  kind : StmtKind
  silent : Bool
  line : Int
}

///|
priv struct Parser {
  toks : Array[Token]
  mut pos : Int
  // Set while parsing the right side of a pipe, whose first operand takes
  // no method call: in `xs |> map(f).sum`, `.sum` applies to the pipe.
  mut pipe_rhs : Bool
  // Set while parsing a derivation, where `by` starts a hint rather than
  // multiplying: `= 4x by expand`.
  mut in_derive : Bool
}

///|
fn Parser::peek(self : Parser) -> Tok {
  self.toks[self.pos].tok
}

///|
fn Parser::peek_at(self : Parser, k : Int) -> Tok {
  let i = Int::min(self.pos + k, self.toks.length() - 1)
  self.toks[i].tok
}

///|
fn Parser::prev(self : Parser) -> Tok {
  if self.pos == 0 {
    TEof
  } else {
    self.toks[self.pos - 1].tok
  }
}

///|
fn Parser::advance(self : Parser) -> Tok {
  let t = self.toks[self.pos].tok
  if self.pos < self.toks.length() - 1 {
    self.pos += 1
  }
  t
}

///|
fn Parser::fail(self : Parser, msg : String) -> LangError {
  let t = self.toks[self.pos]
  LangError(msg, t.line, t.col)
}

///|
fn Parser::is_op(self : Parser, op : String) -> Bool {
  self.peek() == TOp(op)
}

///|
fn Parser::expect(self : Parser, op : String) -> Unit raise LangError {
  if !self.is_op(op) {
    raise self.fail("expected '\{op}'")
  }
  self.advance() |> ignore
}

///|
pub fn parse_program(src : String) -> Array[Stmt] raise LangError {
  let p : Parser = {
    toks: tokenize(src),
    pos: 0,
    pipe_rhs: false,
    in_derive: false,
  }
  let out : Array[Stmt] = []
  for ;; {
    while p.peek() == TNewline || p.is_op(";") {
      p.advance() |> ignore
    }
    if p.peek() == TEof {
      break
    }
    let line = p.toks[p.pos].line
    let kind = p.parse_statement()
    let mut silent = false
    if p.is_op(";") {
      silent = true
      p.advance() |> ignore
    } else if p.peek() != TNewline && p.peek() != TEof {
      raise p.fail("unexpected input")
    }
    out.push({ kind, silent, line })
  }
  out
}

///|
fn Parser::parse_statement(self : Parser) -> StmtKind raise LangError {
  match (self.peek(), self.peek_at(1), self.peek_at(2)) {
    (TIdent("derive"), next, _) if starts_keyword_form(next) =>
      return self.parse_derive(None)
    (TIdent(name), TOp("="), TIdent("derive")) if !(self.peek_at(3)
      is (TOp("=" | ":=" | ";") | TNewline | TEof)) => {
      if !assignable_locally(name) {
        raise self.fail("cannot assign to the constant '\{name}'")
      }
      self.advance() |> ignore
      self.advance() |> ignore
      return self.parse_derive(Some(name))
    }
    (TIdent("goal"), next, _) if starts_keyword_form(next) => {
      self.advance() |> ignore
      let e = self.parse_expr()
      guard e is ABin(op, _, _) && derive_rels.contains(op) else {
        raise self.fail(
          "goal expects a relation, as in goal sin(2x) = 2 sin(x) cos(x)",
        )
      }
      return Goal(e)
    }
    (TIdent("assume"), next, _) if starts_keyword_form(next) => {
      self.advance() |> ignore
      let facts = [self.parse_expr()]
      while self.is_op(",") {
        self.advance() |> ignore
        facts.push(self.parse_expr())
      }
      return Assume(facts)
    }
    _ => ()
  }
  let start = self.pos
  let e = match (self.peek(), self.peek_at(1)) {
    (TIdent(_), TOp("->")) => self.parse_expr()
    _ => {
      let lhs = self.parse_additive()
      if self.is_op(":=") || self.is_op("=") || self.at_compound() {
        lhs
      } else {
        self.pos = start
        self.parse_expr()
      }
    }
  }
  // [a, b] = [b, a + b]
  if self.is_op("=") && e is AList(items) && items.length() > 0 &&
    items.iter().all(x => x is AIdent(_)) {
    self.advance() |> ignore
    let names = items.map(x => if x is AIdent(n) { n } else { "" })
    for n in names {
      if !assignable_locally(n) {
        raise self.fail("cannot assign to the constant '\{n}'")
      }
    }
    return ExprStmt(AUnpack(names, self.parse_expr()))
  }
  // x += 1, xs[k] = v, m[i, j] *= 2
  if self.at_compound() || (self.is_op("=") && e is AIndex(_, _)) {
    let op = match self.advance() {
      TOp(o) => o
      _ => "="
    }
    let rhs = self.parse_expr()
    let value = if op == "=" {
      rhs
    } else {
      let bin = match op {
        "+=" => "+"
        "-=" => "-"
        "*=" => "*"
        _ => "/"
      }
      ABin(bin, e, rhs)
    }
    return match e {
      AIdent(name) => Assign(name, value)
      AIndex(_, _) =>
        match index_target(e) {
          Some((name, idx)) => Assign(name, replace_at(AIdent(name), idx, value))
          None => raise self.fail("cannot assign to this expression")
        }
      _ => raise self.fail("cannot assign to this expression")
    }
  }
  // append(xs, x) as a statement assigns xs.
  if e is AAssign(name, rhs) && !self.is_op("=") && !self.is_op(":=") {
    return Assign(name, rhs)
  }
  let assign = self.is_op(":=") ||
    (self.is_op("=") &&
    (match e {
      AIdent(_) => true
      ACall(_, args) => args.iter().all(a => a is AIdent(_))
      _ => false
    }))
  if assign {
    self.advance() |> ignore
    let rhs = self.parse_expr()
    match e {
      AIdent(name) => Assign(name, rhs)
      ACall(name, args) => {
        let params = args.map(a => match a {
          AIdent(s) => s
          _ => ""
        })
        if params.contains("") {
          raise self.fail("function parameters must be names")
        }
        FnDef(name, params, rhs)
      }
      _ => raise self.fail("cannot assign to this expression")
    }
  } else {
    ExprStmt(e)
  }
}

///|
/// Whether the token after `derive`, `goal` or `assume` makes it the start
/// of that statement rather than a name: `derive = 3` assigns a variable.
fn starts_keyword_form(next : Tok) -> Bool {
  !(next
  is (TOp("=" | ":=" | ";" | "+=" | "-=" | "*=" | "/=" | ")" | ",")
  | TNewline
  | TEof))
}

///|
/// The relations a derivation's steps may use.
let derive_rels : Array[String] = ["=", "<", "<=", ">", ">=", "<=>"]

///|
/// derive e
///   = e' by hint
///   = e''
///
/// The first line may hold a relation, as in `derive a = b`, which is
/// read as the start `a` and a first step `= b`, unless the steps that
/// follow use <=>: then it is an equation and the start of the chain.
fn Parser::parse_derive(
  self : Parser,
  name : String?,
) -> StmtKind raise LangError {
  let first_line = self.toks[self.pos].line
  self.advance() |> ignore
  self.in_derive = true
  let first = self.parse_expr()
  let first_hint = self.parse_hint()
  let steps : Array[DStep] = []
  for ;; {
    let save = self.pos
    while self.peek() == TNewline {
      self.advance() |> ignore
    }
    let line = self.toks[self.pos].line
    match self.peek() {
      TOp(op) if derive_rels.contains(op) || op == "==" => {
        self.advance() |> ignore
        let e = self.parse_expr()
        let rel = if op == "==" { "=" } else { op }
        // `= b = c` on one line: two steps.
        let (e, more) = match e {
          ABin(r, l, x) if rel != "<=>" && derive_rels.contains(r) =>
            (l, Some((r, x)))
          _ => (e, None)
        }
        match more {
          Some((r, x)) => {
            steps.push({ rel, expr: e, hint: None, line, })
            steps.push({ rel: r, expr: x, hint: self.parse_hint(), line, })
          }
          None => steps.push({ rel, expr: e, hint: self.parse_hint(), line, })
        }
      }
      _ => {
        self.pos = save
        break
      }
    }
  }
  self.in_derive = false
  let equations = steps.length() > 0 && steps[0].rel == "<=>"
  let start = match first {
    ABin(op, l, r) if !equations && derive_rels.contains(op) && op != "<=>" => {
      steps.insert(0, { rel: op, expr: r, hint: first_hint, line: first_line, })
      l
    }
    _ => {
      if first_hint is Some(_) {
        raise self.fail("`by` goes after a step, as in = (x + 1)^2 by factor")
      }
      first
    }
  }
  if steps.is_empty() {
    raise self.fail(
      "derive expects steps, each on its own line starting with =, as in\n  derive (x + 1)^2\n    = x^2 + 2x + 1",
    )
  }
  Derive(name, start, steps)
}

///|
/// `by hint` after a step, if there is one.
fn Parser::parse_hint(self : Parser) -> Ast? raise LangError {
  if self.peek() == TIdent("by") {
    self.advance() |> ignore
    Some(self.parse_postfix())
  } else {
    None
  }
}

///|
fn Parser::at_compound(self : Parser) -> Bool {
  self.peek() is TOp("+=" | "-=" | "*=" | "/=")
}

///|
/// append(xs, x) and prepend(xs, x) change the variable xs (or the element
/// xs[k] of one): they are xs = appended(xs, x). On anything else, such as
/// a list written out, they give the new list.
fn mutating_call(name : String, args : Array[Ast]) -> Ast {
  guard name is ("append" | "prepend") && args.length() == 2 else {
    return ACall(name, args)
  }
  let pure = ACall(name + "ed", args)
  match index_target(args[0]) {
    Some((target, [])) => AAssign(target, pure)
    Some((target, idx)) => AAssign(target, replace_at(AIdent(target), idx, pure))
    None => pure
  }
}

///|
/// The variable and indices of `xs[i][j]`.
fn index_target(e : Ast) -> (String, Array[Ast])? {
  match e {
    AIdent(name) => Some((name, []))
    AIndex(a, i) =>
      match index_target(a) {
        Some((name, idx)) => Some((name, [..idx, i]))
        None => None
      }
    _ => None
  }
}

///|
/// `target` with the element at the indices replaced by `value`.
fn replace_at(target : Ast, idx : Array[Ast], value : Ast) -> Ast {
  if idx.length() == 1 {
    return ACall("replace_at", [target, idx[0], value])
  }
  let inner = AIndex(target, idx[0])
  ACall("replace_at", [
    target,
    idx[0],
    replace_at(inner, idx[1:].to_owned(), value),
  ])
}

///|
fn Parser::parse_expr(self : Parser) -> Ast raise LangError {
  // Lambda: x -> body
  match (self.peek(), self.peek_at(1)) {
    (TIdent(name), TOp("->")) => {
      self.advance() |> ignore
      self.advance() |> ignore
      return ALambda([name], self.parse_expr())
    }
    _ => ()
  }
  let mut lhs = self.parse_or()
  // x |> f(a): pipes, from the left; also a method call on a new line.
  let mut piped = false
  for ;; {
    if self.is_op(chain_dot) || (piped && self.is_op(".")) {
      lhs = self.parse_method(lhs)
      continue
    }
    if !self.is_op("|>") {
      break
    }
    self.advance() |> ignore
    piped = true
    self.pipe_rhs = true
    let rhs = match (self.peek(), self.peek_at(1)) {
      // x |> t -> t^2 |> g: the lambda's body stops at the next pipe.
      (TIdent(name), TOp("->")) => {
        self.advance() |> ignore
        self.advance() |> ignore
        ALambda([name], self.parse_or())
      }
      _ => self.parse_or()
    }
    lhs = self.pipe_into(lhs, rhs)
  }
  lhs
}

///|
fn count_placeholders(a : Ast) -> Int {
  match a {
    AIdent("_") => 1
    ANum(_) | AStr(_) | AIdent(_) => 0
    ACall(_, xs) | AList(xs) =>
      xs.iter().fold(init=0, (k, x) => k + count_placeholders(x))
    ABin(_, x, y) | AIndex(x, y) => count_placeholders(x) + count_placeholders(y)
    ANeg(x) | APostfix(_, x) => count_placeholders(x)
    // A lambda's own `_` is its business.
    ALambda(ps, body) => if ps.contains("_") { 0 } else { count_placeholders(body) }
    ABlock(stmts, _) => {
      // Up to a binding of `_`, as made by an inner pipe.
      let mut k = 0
      for st in stmts {
        k += count_placeholders(st)
        if st is AAssign("_", _) {
          return k
        }
      }
      k
    }
    AAssign(_, x) | AUnpack(_, x) | AReturn(x) | AYield(x) =>
      count_placeholders(x)
    AFor(_, x, y) | AWhile(x, y) => count_placeholders(x) + count_placeholders(y)
    AComp(body, clauses, _) =>
      clauses.iter().fold(init=count_placeholders(body), (k, c) => match c {
        CFor(_, x) | CIf(x) => k + count_placeholders(x)
      })
    ABreak | AContinue => 0
  }
}

///|
/// The syntax `x |> rhs` stands for: rhs(x) for a function name, f(x, a)
/// for a call f(a), the body with x in place of `_` when `_` appears, and
/// the body of a one-parameter lambda with x for the parameter.
fn Parser::pipe_into(self : Parser, x : Ast, rhs : Ast) -> Ast raise LangError {
  // `_` in rhs: a local variable holding x.
  if count_placeholders(rhs) > 0 {
    return ABlock([AAssign("_", x), rhs], true)
  }
  match rhs {
    AIdent(f) => ACall(f, [x])
    ACall(f, args) => mutating_call(f, [x, ..args])
    ALambda([p], body) => ABlock([AAssign(p, x), body], true)
    ALambda(_, _) =>
      raise self.fail("only a function of one argument can take a piped value")
    _ =>
      raise self.fail(
        "the right side of |> must be a function, a call, or an expression in _",
      )
  }
}

///|
/// `a or b`, `a and b` and `not a`, below the relations: `x > 0 and x < 1`.
/// The function forms and(a, b), or(a, b) and not(a) remain.
fn Parser::parse_or(self : Parser) -> Ast raise LangError {
  let mut lhs = self.parse_and()
  while self.peek() == TIdent("or") {
    self.advance() |> ignore
    lhs = ACall("or", [lhs, self.parse_and()])
  }
  lhs
}

///|
fn Parser::parse_and(self : Parser) -> Ast raise LangError {
  let mut lhs = self.parse_not()
  while self.peek() == TIdent("and") {
    self.advance() |> ignore
    lhs = ACall("and", [lhs, self.parse_not()])
  }
  lhs
}

///|
fn Parser::parse_not(self : Parser) -> Ast raise LangError {
  // `not x > 1`; not(…) followed by more is a call, as in not(a) or b.
  // A bare `not`, as in help(not), is the name.
  if self.peek() == TIdent("not") &&
    !(self.peek_at(1) is (TOp("(" | ")" | "," | "]" | ";") | TEof | TNewline)) {
    self.advance() |> ignore
    return ACall("not", [self.parse_not()])
  }
  self.parse_relation()
}

///|
let rel_ops : Array[String] = ["=", "==", "!=", "<", "<=", ">", ">="]

///|
fn Parser::parse_relation(self : Parser) -> Ast raise LangError {
  let lhs = self.parse_range()
  match self.peek() {
    TOp(op) if rel_ops.contains(op) => {
      self.advance() |> ignore
      let rhs = self.parse_range()
      ABin(if op == "==" { "=" } else { op }, lhs, rhs)
    }
    // x in xs: membership.
    TIdent("in") => {
      self.advance() |> ignore
      ACall("member", [lhs, self.parse_range()])
    }
    _ => lhs
  }
}

///|
/// a..b: the integers from a to b, as range(a, b).
fn Parser::parse_range(self : Parser) -> Ast raise LangError {
  let lhs = self.parse_additive()
  if self.is_op("..") {
    self.advance() |> ignore
    return ACall("range", [lhs, self.parse_additive()])
  }
  lhs
}

///|
fn Parser::parse_additive(self : Parser) -> Ast raise LangError {
  let mut lhs = self.parse_multiplicative()
  for ;; {
    if self.is_op("+") || self.is_op("-") {
      let op = match self.advance() {
        TOp(o) => o
        _ => "+"
      }
      let rhs = self.parse_multiplicative()
      lhs = ABin(op, lhs, rhs)
    } else {
      break
    }
  }
  lhs
}

///|
fn Parser::starts_implicit(self : Parser) -> Bool {
  // `and` and `or` between two operands are operators, not factors, and
  // keywords are not factors either: [k^2 for k in xs if k > 1].
  if self.peek() is TIdent("and" | "or" | "if" | "for" | "in" | "else") {
    return false
  }
  if self.in_derive && self.peek() is TIdent("by") {
    return false
  }
  match (self.prev(), self.peek()) {
    (TNum(_) | TOp(")"), TIdent(_) | TOp("(")) => true
    // `v[k] x`, `v[1] (x + 1)`: an indexed value times what follows.
    (TOp("]"), TIdent(_) | TOp("(")) => true
    // `z (z - 1)`: a name followed by a spaced parenthesis.
    (TIdent(_), TOp("(")) => true
    // `x y` multiplies two names.
    (TIdent(_), TIdent(_)) => true
    // `n! (n + 1)`, `(2k)! x`, `3! 2`: a factorial times what follows.
    (TOp("!"), TIdent(_) | TOp("(") | TNum(_)) => true
    _ => false
  }
}

///|
fn Parser::parse_multiplicative(self : Parser) -> Ast raise LangError {
  let mut lhs = self.parse_unary()
  for ;; {
    if self.is_op("*") || self.is_op("/") {
      let op = match self.advance() {
        TOp(o) => o
        _ => "*"
      }
      let rhs = self.parse_unary()
      lhs = ABin(op, lhs, rhs)
    } else if self.starts_implicit() {
      let rhs = self.parse_power()
      lhs = ABin("*", lhs, rhs)
    } else {
      break
    }
  }
  lhs
}

///|
fn Parser::parse_unary(self : Parser) -> Ast raise LangError {
  if self.is_op("-") {
    self.advance() |> ignore
    return ANeg(self.parse_unary())
  }
  if self.is_op("+") {
    self.advance() |> ignore
    return self.parse_unary()
  }
  self.parse_power()
}

///|
fn Parser::parse_power(self : Parser) -> Ast raise LangError {
  let base = self.parse_postfix()
  if self.is_op("^") {
    self.advance() |> ignore
    // Right associative; the exponent may carry a sign: 2^-1.
    let ex = self.parse_unary()
    return ABin("^", base, ex)
  }
  base
}

///|
fn Parser::parse_postfix(self : Parser) -> Ast raise LangError {
  let first_in_pipe = self.pipe_rhs
  self.pipe_rhs = false
  let mut e = self.parse_primary()
  // `_.f` in a pipe is f of the piped value.
  let methods = !first_in_pipe || e is AIdent("_")
  for ;; {
    if self.is_op("!") && !(self.peek_at(1) == TOp("=")) {
      self.advance() |> ignore
      e = APostfix("!", e)
    } else if self.is_op("'") {
      self.advance() |> ignore
      e = APostfix("'", e)
    } else if self.is_op(".") && methods {
      e = self.parse_method(e)
    } else if self.is_op("[") {
      self.advance() |> ignore
      let mut idx = self.parse_expr()
      // xs[a..b] is a slice.
      if idx is ACall("range", [a, b]) {
        idx = ACall("span", [a, b])
      }
      e = AIndex(e, idx)
      // m[i, j] is m[i][j]
      while self.is_op(",") {
        self.advance() |> ignore
        e = AIndex(e, self.parse_expr())
      }
      self.expect("]")
    } else {
      break
    }
  }
  e
}

///|
/// `.f(a)` or `.f` after `e`: f(e, a) or f(e).
fn Parser::parse_method(self : Parser, e : Ast) -> Ast raise LangError {
  self.advance() |> ignore
  let id_tok = self.toks[self.pos]
  guard self.advance() is TIdent(name) else {
    self.pos -= 1
    raise self.fail("expected a function name after '.'")
  }
  let paren = self.toks[self.pos]
  let adjacent = paren.line == id_tok.line &&
    paren.col == id_tok.col + name.to_array().length()
  let call = if self.is_op("(") && adjacent {
    self.advance() |> ignore
    ACall(name, self.parse_args(")"))
  } else {
    AIdent(name)
  }
  self.pipe_into(e, call)
}

///|
fn Parser::parse_args(self : Parser, close : String) -> Array[Ast] raise LangError {
  let args : Array[Ast] = []
  if self.is_op(close) {
    self.advance() |> ignore
    return args
  }
  for ;; {
    args.push(self.parse_expr())
    if self.is_op(",") {
      self.advance() |> ignore
      continue
    }
    self.expect(close)
    break
  }
  args
}

///|
fn Parser::parse_primary(self : Parser) -> Ast raise LangError {
  match self.peek() {
    TNum(s) => {
      self.advance() |> ignore
      ANum(s)
    }
    TStr(s) => {
      self.advance() |> ignore
      AStr(s)
    }
    TIdent("for") => self.parse_for()
    TIdent("break") => {
      self.advance() |> ignore
      ABreak
    }
    TIdent("continue") => {
      self.advance() |> ignore
      AContinue
    }
    TIdent("return") => {
      self.advance() |> ignore
      if self.peek() is (TNewline | TEof | TOp(";" | "}")) {
        AReturn(AStr(""))
      } else {
        AReturn(self.parse_expr())
      }
    }
    TIdent("yield") => {
      self.advance() |> ignore
      AYield(self.parse_expr())
    }
    TIdent("if") if self.keyword_form() => self.parse_if()
    TIdent("while") if self.keyword_form() => {
      self.advance() |> ignore
      let cond = self.parse_expr()
      AWhile(cond, self.parse_body())
    }
    TIdent(name) if is_keyword(name) => raise self.fail("unexpected '\{name}'")
    TIdent(name) => {
      let id_tok = self.toks[self.pos]
      self.advance() |> ignore
      // `f(x)` is a call; `z (z - 1)`, with a space, is a product, except
      // for builtin functions such as `sin (x)`.
      let paren = self.toks[self.pos]
      let adjacent = paren.line == id_tok.line &&
        paren.col == id_tok.col + name.to_array().length()
      if self.is_op("(") && (adjacent || is_call_name(name)) {
        self.advance() |> ignore
        mutating_call(name, self.parse_args(")"))
      } else {
        AIdent(name)
      }
    }
    TOp("(") => {
      self.advance() |> ignore
      // (x, y) -> body
      let save = self.pos
      let names : Array[String] = []
      let mut ok = true
      for ;; {
        match self.peek() {
          TIdent(n) => {
            names.push(n)
            self.advance() |> ignore
          }
          _ => {
            ok = false
            break
          }
        }
        if self.is_op(",") {
          self.advance() |> ignore
          continue
        }
        break
      }
      if ok && self.is_op(")") && self.peek_at(1) == TOp("->") {
        self.advance() |> ignore
        self.advance() |> ignore
        return ALambda(names, self.parse_expr())
      }
      self.pos = save
      let e = self.parse_expr()
      self.expect(")")
      e
    }
    TOp("[") => {
      self.advance() |> ignore
      if self.is_op("]") {
        self.advance() |> ignore
        return AList([])
      }
      let first = self.parse_expr()
      if self.peek() == TIdent("for") {
        let clauses = self.parse_clauses()
        self.expect("]")
        return AComp(first, clauses, false)
      }
      let items = [first]
      while self.is_op(",") {
        self.advance() |> ignore
        if self.is_op("]") {
          break
        }
        items.push(self.parse_expr())
      }
      self.expect("]")
      AList(items)
    }
    TOp("{") => self.parse_braces()
    TEof => raise self.fail("unexpected end of input")
    TNewline => raise self.fail("unexpected end of line")
    TOp(op) => raise self.fail("unexpected '\{op}'")
  }
}

///|
/// Whether `if` or `while` here starts a statement, `if c { … }`, rather
/// than a call, `if(c, a, b)`, or the bare name, as in help(if).
fn Parser::keyword_form(self : Parser) -> Bool {
  let p = self.pos + 1
  match self.toks[p].tok {
    TOp("(") => {
      // if (c) { … }: a parenthesis followed by a brace.
      let mut depth = 0
      let mut i = p
      while i < self.toks.length() {
        match self.toks[i].tok {
          TOp("(" | "[" | "{") => depth += 1
          TOp(")" | "]" | "}") => {
            depth -= 1
            if depth == 0 {
              break
            }
          }
          TEof => return false
          _ => ()
        }
        i += 1
      }
      i + 1 < self.toks.length() && self.toks[i + 1].tok == TOp("{")
    }
    TOp(")" | "," | "]" | ";") | TEof | TNewline => false
    _ => true
  }
}

///|
/// if c { … } else if d { … } else { … }: the if function, with bodies that
/// share the scope around them.
fn Parser::parse_if(self : Parser) -> Ast raise LangError {
  self.advance() |> ignore
  let cond = self.parse_expr()
  let then = self.parse_body()
  // `else` may start the next line.
  let save = self.pos
  while self.peek() == TNewline {
    self.advance() |> ignore
  }
  if self.peek() != TIdent("else") {
    self.pos = save
    return ACall("if", [cond, then])
  }
  self.advance() |> ignore
  let other = if self.peek() == TIdent("if") {
    self.parse_if()
  } else {
    self.parse_body()
  }
  ACall("if", [cond, then, other])
}

///|
/// The names a for binds: x, or [a, b], (a, b) or a, b for the elements
/// of a list of pairs.
fn Parser::parse_loop_vars(self : Parser) -> Array[String] raise LangError {
  let close = match self.peek() {
    TOp("[") => "]"
    TOp("(") => ")"
    _ => ""
  }
  if close != "" {
    self.advance() |> ignore
  }
  let names : Array[String] = []
  for ;; {
    match self.advance() {
      TIdent(n) if !is_keyword(n) => names.push(n)
      _ => {
        self.pos -= 1
        raise self.fail("expected a variable name after 'for'")
      }
    }
    if self.is_op(",") {
      self.advance() |> ignore
      continue
    }
    break
  }
  if close != "" {
    self.expect(close)
  }
  if self.peek() != TIdent("in") {
    raise self.fail("expected 'in' after the variable of 'for'")
  }
  self.advance() |> ignore
  names
}

///|
/// for x in xs { … }
fn Parser::parse_for(self : Parser) -> Ast raise LangError {
  self.advance() |> ignore
  let vars = self.parse_loop_vars()
  let iter = self.parse_expr()
  AFor(vars, iter, self.parse_body())
}

///|
/// The clauses of a comprehension: for x in xs, if c, in any order.
fn Parser::parse_clauses(self : Parser) -> Array[Clause] raise LangError {
  let out : Array[Clause] = []
  for ;; {
    match self.peek() {
      TIdent("for") => {
        self.advance() |> ignore
        let vars = self.parse_loop_vars()
        out.push(CFor(vars, self.parse_expr()))
      }
      TIdent("if") => {
        self.advance() |> ignore
        out.push(CIf(self.parse_expr()))
      }
      _ => break
    }
  }
  out
}

///|
/// A statement of a block, as syntax.
fn Parser::parse_block_stmt(self : Parser) -> Ast raise LangError {
  let bind = fn(name : String, rhs : Ast) raise LangError {
    if !assignable_locally(name) {
      raise self.fail("cannot assign to the constant '\{name}'")
    }
    AAssign(name, rhs)
  }
  match self.parse_statement() {
    Assign(name, rhs) => bind(name, rhs)
    FnDef(name, params, body) => bind(name, ALambda(params, body))
    ExprStmt(e) => e
    Derive(_, _, _) | Goal(_) | Assume(_) =>
      raise self.fail(
        "derive, goal and assume are statements of a cell, not of a block",
      )
  }
}

///|
/// Statements up to the closing brace (the opening one already read).
fn Parser::parse_stmts(self : Parser, first : Ast?) -> Array[Ast] raise LangError {
  let stmts : Array[Ast] = []
  let mut pending = first
  for ;; {
    match pending {
      Some(st) => {
        stmts.push(st)
        pending = None
      }
      None => {
        while self.peek() == TNewline || self.is_op(";") {
          self.advance() |> ignore
        }
        if self.is_op("}") {
          self.advance() |> ignore
          break
        }
        if self.peek() == TEof {
          raise self.fail("expected '}' to close the block")
        }
        stmts.push(self.parse_block_stmt())
      }
    }
    if self.peek() == TEof {
      raise self.fail("expected '}' to close the block")
    }
    if !(self.peek() == TNewline || self.is_op(";") || self.is_op("}")) {
      raise self.fail("expected a new line, ';' or '}'")
    }
  }
  stmts
}

///|
/// The body of an if, for or while: statements in braces, in the scope
/// around them.
fn Parser::parse_body(self : Parser) -> Ast raise LangError {
  if !self.is_op("{") {
    raise self.fail("expected '{' to start the body")
  }
  self.advance() |> ignore
  ABlock(self.parse_stmts(None), false)
}

///|
/// Braces as a value: a block { stmt; …; result } with its own scope, a
/// set {a, b, c}, or a set comprehension {e for x in xs}. `{}` is the empty
/// set.
fn Parser::parse_braces(self : Parser) -> Ast raise LangError {
  self.expect("{")
  while self.peek() == TNewline || self.is_op(";") {
    self.advance() |> ignore
  }
  if self.is_op("}") {
    self.advance() |> ignore
    return AList([])
  }
  let first = self.parse_block_stmt()
  let skip_lines = () => while self.peek() == TNewline {
    self.advance() |> ignore
  }
  match first {
    AAssign(_, _) => ()
    e =>
      if self.is_op(",") {
        // {a, b, c}: a set, sorted and without repetitions.
        let items = [e]
        while self.is_op(",") {
          self.advance() |> ignore
          skip_lines()
          if self.is_op("}") {
            break
          }
          items.push(self.parse_expr())
          skip_lines()
        }
        self.expect("}")
        return ACall("union", [AList(items)])
      } else if self.peek() == TIdent("for") {
        let clauses = self.parse_clauses()
        skip_lines()
        self.expect("}")
        return AComp(e, clauses, true)
      }
  }
  ABlock(self.parse_stmts(Some(first)), true)
}
