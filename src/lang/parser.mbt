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
fn is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

///|
let two_char_ops : Array[String] = [
  ":=", "==", "!=", "<=", ">=", "->", "**", "..",
]

///|
pub fn tokenize(src : String) -> Array[Token] raise LangError {
  let chars = src.iter().collect()
  let toks : Array[Token] = []
  let mut i = 0
  let mut line = 1
  let mut col = 1
  let mut depth = 0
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
          op != ")" && op != "]" && op != "!" && op != "'" && op != ";"
        _ => false
      }
      if depth == 0 && !cont {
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
        // Stop before a second dot, and before `..` (as in xs[2..5]).
        if chars[i] == '.' &&
          (sb.to_string().contains(".") || (i + 1 < n && chars[i + 1] == '.')) {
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
      '(' | '[' => depth += 1
      ')' | ']' => depth = Int::max(0, depth - 1)
      _ => ()
    }
    if "+-*/^()[],;=<>!'".contains_char(c) {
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
} derive(Eq, Hash)

///|
pub(all) enum StmtKind {
  Assign(String, Ast)
  FnDef(String, Array[String], Ast)
  ExprStmt(Ast)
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
  let p : Parser = { toks: tokenize(src), pos: 0 }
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
  let start = self.pos
  let e = match (self.peek(), self.peek_at(1)) {
    (TIdent(_), TOp("->")) => self.parse_expr()
    _ => {
      let lhs = self.parse_additive()
      if self.is_op(":=") || self.is_op("=") {
        lhs
      } else {
        self.pos = start
        self.parse_expr()
      }
    }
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
  self.parse_or()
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
  let lhs = self.parse_additive()
  match self.peek() {
    TOp(op) if rel_ops.contains(op) => {
      self.advance() |> ignore
      let rhs = self.parse_additive()
      ABin(if op == "==" { "=" } else { op }, lhs, rhs)
    }
    _ => lhs
  }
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
  // `and` and `or` between two operands are operators, not factors.
  if self.peek() is TIdent("and" | "or") {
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
  let mut e = self.parse_primary()
  for ;; {
    if self.is_op("!") && !(self.peek_at(1) == TOp("=")) {
      self.advance() |> ignore
      e = APostfix("!", e)
    } else if self.is_op("'") {
      self.advance() |> ignore
      e = APostfix("'", e)
    } else if self.is_op("[") {
      self.advance() |> ignore
      let mut idx = self.parse_expr()
      // xs[a..b] is a slice.
      if self.is_op("..") {
        self.advance() |> ignore
        idx = ACall("span", [idx, self.parse_expr()])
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
        ACall(name, self.parse_args(")"))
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
      AList(self.parse_args("]"))
    }
    TEof => raise self.fail("unexpected end of input")
    TNewline => raise self.fail("unexpected end of line")
    TOp(op) => raise self.fail("unexpected '\{op}'")
  }
}
