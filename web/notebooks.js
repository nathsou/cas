// The example notebooks (web/notebooks/<id>.md), shared by the notebook's
// Examples menu and the checker (scripts/notebooks.mjs).
//
// A notebook file is Markdown: each fenced block marked `cas` is a code
// cell, and the text between code cells is a text cell. In text, $…$ is a
// formula, written in the input language (x^2/2) or in LaTeX (\frac{x^2}{2}).

export const NOTEBOOKS = [
  { id: 'calculus', title: 'Calculus', summary: 'Limits, derivatives, Taylor series, integrals and the fundamental theorem.' },
  { id: 'linear-algebra', title: 'Linear algebra', summary: 'Systems, determinants, eigenvalues, diagonalization, Markov chains and least squares.' },
  { id: 'complex-analysis', title: 'Complex analysis', summary: 'Complex numbers, analytic functions, domain colouring, residues and real integrals.' },
  { id: 'complex-from-scratch', title: 'Complex analysis from scratch', summary: 'From pairs of reals to rotations, Euler\'s formula, the fundamental theorem of algebra, Cauchy–Riemann, Cauchy\'s theorem and residues.' },
  { id: 'root-finding', title: 'Finding roots numerically', summary: 'Bisection, Newton, secant and fixed-point iteration, and how fast they converge.' },
  { id: 'pi-geometry', title: 'π by geometry', summary: 'Archimedes\' polygons, counting lattice points, areas, Monte Carlo and Buffon\'s needle.' },
  { id: 'pi-algorithms', title: 'π by algorithms', summary: 'Series, products, Machin\'s formula, Ramanujan, Chudnovsky and the Gauss–Legendre iteration, to 100 digits.' },
  { id: 'number-theory', title: 'Primes and cryptography', summary: 'Primes, modular arithmetic, Fermat\'s little theorem and a working RSA.' },
  { id: 'probability', title: 'Probability and Monte Carlo', summary: 'Dice, the birthday problem, random walks, the law of large numbers and the central limit theorem.' },
  { id: 'differential-equations', title: 'Differential equations', summary: 'Euler and Runge–Kutta methods, error orders, the pendulum and linear systems with matrix exponentials.' },
  { id: 'fourier', title: 'Fourier series', summary: 'Coefficients by integration, the square wave, the Gibbs phenomenon and Parseval\'s identity.' },
  { id: 'derivations', title: 'Checked derivations', summary: 'Derivations checked step by step: goals, assumptions, integrals by parts, sums, inequalities and equations.' },
  { id: 'dynamics', title: 'Iteration and chaos', summary: 'Fixed points, the logistic map, continued fractions, Fibonacci and Collatz.' },
];

/** The cells of a notebook file: [{ type: 'text' | 'code', src }]. */
export function parseNotebook(src) {
  const cells = [];
  const lines = src.replace(/\r\n/g, '\n').split('\n');
  let text = [];
  const flush = () => {
    const t = text.join('\n').trim();
    if (t) cells.push({ type: 'text', src: t });
    text = [];
  };
  for (let i = 0; i < lines.length; i++) {
    if (/^```cas\s*$/.test(lines[i])) {
      flush();
      const code = [];
      for (i++; i < lines.length && !/^```\s*$/.test(lines[i]); i++) code.push(lines[i]);
      cells.push({ type: 'code', src: code.join('\n') });
    } else {
      text.push(lines[i]);
    }
  }
  flush();
  return cells;
}

/** The title of a notebook from its id. */
export const notebookTitle = (id) => NOTEBOOKS.find((n) => n.id === id)?.title ?? id;
