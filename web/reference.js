// The reference manual: one Markdown file per topic in web/reference/, with
// a page per function. Shared by the notebook's Help panel, the REPL (?name)
// and scripts/reference.mjs, which runs every example and checks its output.
//
// A topic file:
//
//   # Calculus                        the topic, then an overview (a guide)
//   Overview paragraphs…
//
//   ## diff                           a page; its name is a builtin's
//   `diff(f, x)` gives the derivative…  usage lines
//   ### Details                       sections: Details, Examples, See also
//   - bullet with $math$
//   ### Examples
//   #### Basic examples               example groups
//   Caption for the example below:
//   ```
//   > diff(x^3, x)                    an input
//   3*x^2                             its output, as kernel_eval's text
//   ```
//   ### See also
//   integrate, series
//
// Each fenced block runs in a fresh session, its inputs in order. An output
// is the text of each result, "Error: message" for an error, or
// "(plot …)" for a plot; an input with no result has no output lines.

export const TOPICS = [
  'algebra', 'polynomials', 'calculus', 'equations', 'linear-algebra', 'decompositions',
  'number-theory', 'combinatorics', 'complex-analysis', 'elementary-functions', 'numbers', 'random', 'statistics', 'special-functions', 'lists', 'sets', 'plots',
  'derivations', 'programming', 'constants',
];

// Parses a topic file into { title, intro, pages }, where intro and each
// page's body are lists of nodes:
//   { kind: 'text', md }          Markdown (paragraphs, lists, $math$)
//   { kind: 'heading', level, text }
//   { kind: 'example', items: [{ input, output: [lines] }] }
export function parseTopic(src, file = '') {
  const lines = src.replace(/\r\n/g, '\n').split('\n');
  const topic = { file, title: '', intro: [], pages: [] };
  let nodes = topic.intro;
  let text = [];
  const flush = () => {
    while (text.length && !text[text.length - 1].trim()) text.pop();
    while (text.length && !text[0].trim()) text.shift();
    if (text.length) nodes.push({ kind: 'text', md: text.join('\n') });
    text = [];
  };
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    let m;
    if ((m = line.match(/^# (.+)$/)) && !topic.title) { topic.title = m[1].trim(); continue; }
    if ((m = line.match(/^## (.+)$/))) {
      flush();
      const page = { name: m[1].trim(), body: [], line: i + 1 };
      topic.pages.push(page);
      nodes = page.body;
      continue;
    }
    if ((m = line.match(/^(#{3,4}) (.+)$/))) {
      flush();
      nodes.push({ kind: 'heading', level: m[1].length, text: m[2].trim() });
      continue;
    }
    if (line.startsWith('```')) {
      flush();
      const items = [];
      const start = i + 1;
      for (i++; i < lines.length && !lines[i].startsWith('```'); i++) {
        const l = lines[i];
        if (l.startsWith('> ')) items.push({ input: l.slice(2), output: [] });
        // `| …` continues the input above it, for code on several lines.
        else if ((l.startsWith('| ') || l === '|') && items.length && !items[items.length - 1].output.length)
          items[items.length - 1].input += '\n' + l.slice(2);
        else if (items.length) items[items.length - 1].output.push(l);
        else if (l.trim()) throw new Error(`${file}:${i + 1}: an example block starts with an input line "> …"`);
      }
      for (const it of items) while (it.output.length && !it.output[it.output.length - 1].trim()) it.output.pop();
      nodes.push({ kind: 'example', items, line: start });
      continue;
    }
    text.push(line);
  }
  flush();
  return topic;
}

// The nodes of a page between a `### title` heading and the next one.
export function section(page, title) {
  const out = [];
  let inside = false;
  for (const n of page.body) {
    if (n.kind === 'heading' && n.level === 3) { inside = n.text === title; continue; }
    if (inside) out.push(n);
  }
  return out;
}

// The usage lines: the text before the first section.
export function usage(page) {
  const out = [];
  for (const n of page.body) {
    if (n.kind === 'heading') break;
    out.push(n);
  }
  return out;
}

// The names in a page's "See also" section.
export function seeAlso(page) {
  return section(page, 'See also')
    .filter((n) => n.kind === 'text')
    .flatMap((n) => n.md.split(/[,\s]+/))
    .map((s) => s.replace(/`/g, '').trim())
    .filter(Boolean);
}

// The text kernel_eval's result stands for, line by line, as recorded in
// the reference.
export function outputLines(res) {
  const out = [];
  for (const o of res.outputs || []) {
    if (o.kind === 'plot') out.push(`(plot of ${o.plot.series.map((s) => s.label).join(', ')})`);
    else if (o.kind === 'cplot') out.push(`(domain colouring of ${o.cplot.fn})`);
    else out.push(...String(o.text).split('\n'));
  }
  if (res.error) out.push(`Error: ${res.error.message}`);
  return out;
}
