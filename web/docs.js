// Language reference for the help panel. Functions and constants are
// documented in the kernel (src/lang/docs.mbt) and come from kernel_docs().

export const LANGUAGE = [
  ['x = 3', 'Assign a value (also x := 3).'],
  ['f(x) = x^2 + 1', 'Define a function.'],
  ['g = t -> sin(t)^2', 'Anonymous function (lambda). It remembers the variables around it: adder(k) = t -> t + k.'],
  ['f(n) = if(n < 2, 1, n f(n - 1))', 'Recursion. A call that is the last step (a tail call) runs as a loop, with no depth limit.'],
  ['x^2 = 4', 'Equations use = inside expressions; == also works.'],
  ['[1, 2, 3]', 'List; v[1] is its first element and v[-1] its last.'],
  ['[[1, 2], [3, 4]]', 'Matrix (a list of rows): * multiplies, ^ powers, \' transposes, M[i, j] is an entry.'],
  ['2x + 3(x + 1)', 'Implicit multiplication.'],
  ['5!', 'Factorial.'],
  ['x^2;', 'A trailing semicolon hides the result.'],
  ['# note', 'Comment.'],
];
