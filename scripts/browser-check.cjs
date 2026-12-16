// Browser check of the notebook (optional; needs a Playwright install):
//   node scripts/browser-check.cjs [js|wasm]   (the kernel build; default: the page's choice)
const { chromium } = require('playwright');
const { spawn } = require('node:child_process');
const path = require('node:path');
const PORT = 8765;
const BASE = `http://localhost:${PORT}/`;
const KERNEL = process.argv[2];
const assert = (c, m) => { if (!c) { console.log('FAIL', m); process.exitCode = 1; } else console.log('ok', m); };
(async () => {
  const server = spawn(process.execPath, [path.join(__dirname, 'serve.mjs'), String(PORT)], { stdio: 'ignore' });
  await new Promise((r) => setTimeout(r, 400));
  const b = await chromium.launch();
  const ctx = await b.newContext({ viewport: { width: 1000, height: 800 } });
  const p = await ctx.newPage();
  const logs = [];
  p.on('pageerror', e => logs.push('pageerror: ' + e.message));
  p.on('console', m => { if (m.type() === 'error') logs.push(m.text()); });
  await p.goto(BASE);
  await p.evaluate(() => localStorage.clear());
  await p.goto(BASE + '?run' + (KERNEL ? '&kernel=' + KERNEL : ''));
  const idle = () => p.waitForFunction(() => document.querySelector('#status').dataset.state === 'idle' && ![...document.querySelectorAll('.cell.code')].some(c => ['queued','running'].includes(c.dataset.status)), null, { timeout: 30000 });
  await idle();
  await p.waitForFunction(() => document.querySelector('#status').dataset.backend, null, { timeout: 10000 });
  const backend = await p.$eval('#status', s => s.dataset.backend);
  assert(!KERNEL || backend === { js: 'JavaScript', wasm: 'WebAssembly' }[KERNEL], 'kernel build: ' + backend);
  // Reactive update: change a = 2 to a = 5.
  const cells = await p.$$('.cell.code');
  let aCell = null;
  for (const c of cells) if ((await c.$eval('textarea', t => t.value)).startsWith('a = 2')) aCell = c;
  const ta = await aCell.$('textarea');
  await ta.click();
  await p.keyboard.press('Control+Home');
  await p.keyboard.press('End');
  await p.keyboard.press('Backspace');
  await p.keyboard.type('5');
  await p.keyboard.press('Control+Enter');
  await idle();
  const eig = await p.$$eval('.cell.code', cs => { const c = cs.find(c => c.querySelector('textarea').value === 'eigenvals(M)'); return c.querySelector('.as-text').textContent; });
  assert(eig === '[6, 4]', 'dependent cell re-ran: ' + eig);
  // Hover documentation and go to definition, on `eigenvals(M)`.
  // Waits for smooth scrolling (go to definition) to end before measuring.
  const settle = () => p.waitForFunction(() => new Promise((r) => { const y = scrollY; requestAnimationFrame(() => requestAnimationFrame(() => r(scrollY === y))); }));
  const tokenCenter = async (src, name) => (await settle(), p.evaluate(([src, name]) => {
    const cell = [...document.querySelectorAll('.cell.code')].find(c => c.querySelector('textarea').value === src);
    const span = [...cell.querySelectorAll('.hl span')].find(s => s.textContent === name);
    const r = span.getBoundingClientRect();
    return { x: r.left + r.width / 2, y: r.top + r.height / 2 };
  }, [src, name]));
  let pt = await tokenCenter('eigenvals(M)', 'eigenvals');
  await p.mouse.move(pt.x, pt.y);
  await p.waitForSelector('.hovertip');
  const tipB = await p.$eval('.hovertip', t => t.textContent);
  assert(tipB.startsWith('eigenvals(M: matrix)') && /Eigenvalues/.test(tipB) && /Example: eigenvals/.test(tipB), 'hover shows builtin docs: ' + tipB);
  pt = await tokenCenter('eigenvals(M)', 'M');
  await p.mouse.move(pt.x, pt.y);
  await p.waitForFunction(() => /M = \[\[a, 1\], \[1, a\]\]/.test(document.querySelector('.hovertip')?.textContent ?? ''));
  const tipU = await p.$eval('.hovertip', t => t.textContent);
  assert(/Defined 1 cell above, line 2/.test(tipU) && /Ctrl-click/.test(tipU), 'hover shows user definition: ' + tipU);
  await p.keyboard.down('Control');
  await p.mouse.move(pt.x + 1, pt.y);
  const linked = await p.$$eval('.hl .tk-link', l => l.map(x => x.textContent));
  assert(linked.length === 1 && linked[0] === 'M', 'Ctrl+hover underlines the name: ' + linked);
  await p.mouse.click(pt.x, pt.y);
  await p.keyboard.up('Control');
  const jumped = await p.evaluate(() => { const t = document.activeElement; return t.value.slice(t.selectionStart, t.selectionEnd) + '@' + t.value.split('\n')[0]; });
  assert(jumped === 'M@a = 5', 'Ctrl+click goes to the definition: ' + jumped);
  // F12 from the caret, and Ctrl+click on a builtin opens its Help entry.
  await p.keyboard.press('Control+Home');
  await p.keyboard.press('ArrowDown');
  await p.keyboard.press('End');
  await p.keyboard.press('ArrowLeft');
  await p.keyboard.press('ArrowLeft');
  await p.keyboard.press('ArrowLeft');
  await p.keyboard.press('F12');
  const f12 = await p.evaluate(() => { const t = document.activeElement; return t.value.slice(t.selectionStart, t.selectionEnd) + '@' + t.selectionStart; });
  assert(f12 === 'a@0', 'F12 goes to the definition of a: ' + f12);
  pt = await tokenCenter('eigenvals(M)', 'eigenvals');
  await p.keyboard.down('Control');
  await p.mouse.click(pt.x, pt.y);
  await p.keyboard.up('Control');
  await p.waitForSelector('body.help-open');
  await p.waitForSelector('#help-body .ref-title');
  const helpTitle = await p.$eval('#help-body .ref-title', d => d.textContent);
  assert(helpTitle === 'eigenvals', 'Ctrl+click on a builtin opens its reference page: ' + helpTitle);
  // The page's examples are run and rendered as math, and formulas as MathML.
  await p.waitForFunction(() => document.querySelector('#help-body .ref-example .ref-out .out math'), null, { timeout: 10000 });
  const refInfo = await p.evaluate(() => ({
    examples: document.querySelectorAll('#help-body .ref-example').length,
    math: document.querySelectorAll('#help-body .ref-text math').length,
    groups: [...document.querySelectorAll('#help-body .ref-group > summary')].map(s => s.textContent),
  }));
  assert(refInfo.examples > 3 && refInfo.math > 0 && refInfo.groups[0] === 'Basic examples', 'reference page: ' + JSON.stringify(refInfo));
  // See also links to another page; Back returns.
  await p.click('#help-body .ref-also a');
  await p.waitForFunction(() => document.querySelector('#help-body .ref-title')?.textContent !== 'eigenvals');
  const other = await p.$eval('#help-body .ref-title', d => d.textContent);
  await p.click('#help-body .ref-nav button');
  await p.waitForFunction(() => document.querySelector('#help-body .ref-title')?.textContent === 'eigenvals');
  assert(true, 'see also opens ' + other + ', Back returns');
  // A topic overview.
  await p.click('#help-body .ref-crumb a');
  await p.waitForFunction(() => document.querySelector('#help-body .ref-crumb')?.textContent === 'Guide');
  const topic = await p.$eval('#help-body .ref-title', d => d.textContent);
  assert(topic === 'Linear algebra', 'topic overview: ' + topic);
  const refW = await p.$eval('#sidebar-right', s => [s.getBoundingClientRect().width, !!s.querySelector('.help.ref-page'), innerWidth]);
  assert(refW[0] >= 400, 'a reference page widens its sidebar: ' + refW);
  await p.fill('#help-filter', '');
  await p.click('#help-close');
  assert(!(await p.$('body.help-open')), 'the close button folds the reference');
  // New cell at end with completion and error.
  const last = (await p.$$('.cell.code')).pop();
  await (await last.$('textarea')).click();
  await p.keyboard.press('Alt+Enter');
  await idle();
  // Suggestions appear while typing, with documentation of the active one.
  await p.keyboard.type('fact');
  await p.waitForSelector('.completion');
  const items = await p.$$eval('.completion li b', l => l.map(x => x.textContent));
  assert(items[0] === 'factor' && items.includes('factorint') && items.includes('factorial'), 'completion lists ' + items.join(','));
  const detail = await p.$eval('.completion-detail', d => d.textContent);
  assert(detail.startsWith('factor(e: expr)') && /Example: factor\(x\^4 - 1\)/.test(detail), 'completion shows documentation: ' + detail);
  await p.keyboard.press('ArrowDown');
  const detail2 = await p.$eval('.completion-detail .sig', d => d.textContent);
  assert(detail2 !== 'factor(e: expr)', 'detail follows the active item: ' + detail2);
  await p.keyboard.press('ArrowUp');
  // The name typed in full keeps its entry and documentation.
  await p.keyboard.type('or');
  const full = await p.$$eval('.completion li b', l => l.map(x => x.textContent)).catch(() => []);
  const fullDetail = await p.$eval('.completion-detail .sig', d => d.textContent).catch(() => null);
  assert(full[0] === 'factor' && fullDetail === 'factor(e: expr)', 'full name stays listed: ' + full.join(',') + ' / ' + fullDetail);
  await p.keyboard.type('(');
  assert(!(await p.$('.completion')), 'an open paren closes the list');
  // Signature help inside the call, with argument types.
  const sig1 = await p.$eval('.sighelp', d => d.textContent).catch(() => null);
  assert(sig1 && sig1.startsWith('factor(e: expr)') && /expr — Any expression/.test(sig1), 'signature help: ' + sig1);
  await p.keyboard.type('x^2 - 4');
  const val = await p.$eval('.cell.focused textarea', t => t.value);
  assert(val === 'factor(x^2 - 4)', 'completion + auto-paren: ' + val);
  await p.keyboard.press('Shift+Enter');
  await idle();
  const out = await p.$$eval('.cell.code', cs => cs.map(c => c.querySelector('.as-text')?.textContent).filter(Boolean));
  assert(out.includes('(x - 2)*(x + 2)'), 'factor result');
  // Active parameter, user-defined functions, Enter, F1 and the help search.
  await p.keyboard.type('series(sin(x), x, ');
  const active = await p.$eval('.sighelp em', e => e.textContent).catch(() => null);
  assert(active === 'a?: expr', 'active parameter of series: ' + active);
  await p.keyboard.type('0, [1, ');
  const active2 = await p.$eval('.sighelp em', e => e.textContent).catch(() => null);
  assert(active2 === 'n?: integer', 'active parameter after a nested list: ' + active2);
  await p.keyboard.press('Control+a');
  await p.keyboard.press('Backspace');
  assert(!(await p.$('.sighelp')), 'signature help hides outside calls');
  await p.keyboard.type('mypoly(t, u) = t^2 + u\nmyp');
  await p.waitForSelector('.completion');
  const mine = await p.$eval('.completion li', l => l.textContent);
  assert(mine.startsWith('mypoly(t, u)') && /yours/.test(mine), 'user functions complete: ' + mine);
  await p.keyboard.press('Tab');
  const sig2 = await p.$eval('.sighelp', d => d.textContent).catch(() => null);
  assert(sig2 && sig2.startsWith('mypoly(t, u)'), 'signature of a user function: ' + sig2);
  // A list that opened by itself leaves Enter to the editor.
  await p.keyboard.press('Control+a');
  await p.keyboard.type('ex');
  await p.waitForSelector('.completion');
  await p.keyboard.press('Enter');
  const nl = await p.$eval('.cell.focused textarea', t => t.value);
  assert(nl === 'ex\n' && !(await p.$('.completion')), 'Enter inserts a newline: ' + JSON.stringify(nl));
  // F1 opens the documentation of the function under the caret.
  await p.keyboard.press('Control+a');
  await p.keyboard.type('integrate(x, x');
  await p.keyboard.press('F1');
  await p.waitForSelector('body.help-open');
  await p.waitForSelector('#help-body .ref-title');
  const exact = await p.$eval('#help-body .ref-title', d => d.textContent);
  assert(exact === 'integrate', 'F1 opens the page of integrate: ' + exact);
  await p.fill('#help-filter', 'eigen');
  const found = await p.$$eval('#help-body dt .sig', l => l.map(x => x.textContent));
  assert(found.includes('eigenvals(M: matrix)') && found.includes('neigenvals(M: matrix)'), 'help search: ' + found.join(', '));
  await p.click('#help-close');
  await (await p.$$('.cell.code textarea')).pop().click();
  await p.keyboard.press('Control+a');
  await p.keyboard.press('Backspace');
  await p.keyboard.type('1 + (2');
  await p.keyboard.press('Delete');
  await p.keyboard.press('Shift+Enter');
  await idle();
  const err = await p.$$eval('.out-error', e => e.map(x => x.textContent));
  assert(err.length === 1 && /Syntax error/.test(err[0]), 'syntax error shown: ' + err[0]);
  // Stop a long computation.
  await p.keyboard.type('f(n) = if(n < 2, n, f(n-1) + f(n-2))\nf(40)');
  await p.keyboard.press('Shift+Enter');
  await p.waitForTimeout(800);
  assert(await p.$eval('#stop', b => !b.disabled), 'stop enabled while busy');
  await p.click('#stop');
  await idle();
  const stopped = await p.$$eval('.out-error', e => e.map(x => x.textContent));
  assert(stopped.some(t => /Stopped/.test(t)), 'computation stopped: ' + stopped.join(' | '));
  const tas = await p.$$('.cell.code textarea');
  await tas[tas.length - 1].click();
  await p.keyboard.type('M');
  await p.keyboard.press('Shift+Enter');
  await idle();
  const restored = await p.$$eval('.cell.code', cs => cs.map(c => c.querySelector('.as-text')?.textContent).filter(Boolean));
  assert(restored.includes('[[5, 1], [1, 5]]'), 'state restored after stop: ' + JSON.stringify(restored.slice(-3)) + JSON.stringify(await p.$$eval('.cell.code textarea', t => t.map(x => x.value).slice(-3))));
  // Share link round trip.
  await ctx.grantPermissions(['clipboard-read', 'clipboard-write']);
  await p.click('#share');
  await p.waitForTimeout(300);
  const url = p.url();
  assert(/#nb=/.test(url), 'share link in URL (' + url.length + ' chars)');
  const p2 = await ctx.newPage();
  await p2.goto(url);
  await p2.waitForSelector('.cell');
  const n1 = await p.$$eval('.cell', c => c.length), n2 = await p2.$$eval('.cell', c => c.length);
  assert(n1 === n2, `shared notebook has ${n2} cells (expected ${n1})`);
  await p2.close();
  // Command palette: functions, then a command.
  await p.keyboard.press('Escape');
  await p.keyboard.press('Control+k');
  await p.waitForSelector('.palette-overlay:not([hidden])');
  await p.keyboard.type('eigenv');
  const first = await p.$eval('.palette-item.active .pi-label', e => e.textContent);
  assert(first.startsWith('eigenvals'), 'palette finds functions: ' + first);
  const tabsBefore = await p.$$eval('.tab', t => t.length);
  await p.fill('.palette-input', '>new notebook');
  await p.keyboard.press('Enter');
  await p.waitForFunction((n) => document.querySelectorAll('.tab').length === n + 1, tabsBefore);
  assert(await p.$eval('#nb-title', t => t.value) === 'Untitled', 'new notebook from the palette');
  // Rename, and each notebook has its own kernel.
  await p.fill('#nb-title', 'Scratch');
  assert(await p.$eval('.tab.active .tab-name', t => t.textContent) === 'Scratch', 'renamed in the tab');
  await (await p.$('.cell.code textarea')).click();
  await p.keyboard.type('[a, M]');
  await p.keyboard.press('Control+Enter');
  await idle();
  const own = await p.$eval('.cell.code .as-text', e => e.textContent);
  assert(own === '[a, M]', 'a new notebook has fresh variables: ' + own);
  await p.keyboard.press('End');
  await p.keyboard.press('Enter');
  await p.keyboard.type('q = 7');
  await p.keyboard.press('Control+Enter');
  await idle();
  await p.waitForFunction(() => [...document.querySelectorAll('.ws-name')].some(n => n.textContent === 'q'));
  assert(true, 'the workspace pane lists q');
  // Back to the first notebook, whose variables are still there.
  await p.click('.tab:first-child .tab-btn');
  const back = await p.$$eval('.cell', c => c.length);
  assert(back === n1, `switching back shows the first notebook (${back} cells)`);
  // Library view.
  await p.click('#library-open');
  const cards = await p.$$eval('.lib-card:not(.lib-blank)', c => c.map(x => x.querySelector('.lib-title').textContent));
  assert(cards.includes('Scratch') && cards.length >= 3, 'library lists the notebooks: ' + cards.join(', '));
  await p.click('.tab:first-child .tab-btn');
  assert(await p.$eval('#library', l => l.hidden), 'a tab leaves the library');
  // Panes: hide and show a sidebar, move a pane, fold one.
  await p.keyboard.press('Escape');
  await p.keyboard.press('Control+b');
  assert(await p.$eval('#sidebar-left', s => s.hidden) && !(await p.$eval('#strip-left', s => s.hidden)), 'Ctrl+B folds the left sidebar to a strip');
  await p.click('#strip-left .strip-open');
  assert(!(await p.$eval('#sidebar-left', s => s.hidden)), 'the strip opens it again');
  await p.hover('[data-pane="workspace"] .pane-head');
  await p.click('[data-pane="workspace"] .pane-menu');
  await p.click('.menu button:has-text("Move to the right sidebar")');
  assert(!!(await p.$('#sidebar-right [data-pane="workspace"]')), 'a pane moves to the other sidebar');
  await p.click('[data-pane="outline"] .pane-toggle');
  assert(await p.$eval('[data-pane="outline"]', s => s.classList.contains('folded')), 'a pane folds');
  await p.evaluate(() => localStorage.removeItem('cas-layout-v1'));
  // Close the extra tab.
  const nTabs = await p.$$eval('.tab', t => t.length);
  await p.click('.tab:last-child .tab-close');
  assert(await p.$$eval('.tab', t => t.length) === nTabs - 1, 'a tab closes');
  // Examples: one opens as a new notebook and runs; its text cells show LaTeX.
  await p.click('#library-open');
  const exItems = await p.$$eval('.lib-example', l => l.map(x => x.dataset.id));
  assert(exItems.length >= 12 && exItems.includes('pi-algorithms'), 'examples in the library: ' + exItems.join(', '));
  const tabsEx = await p.$$eval('.tab', t => t.length);
  await p.click('.lib-example[data-id="calculus"]');
  await p.waitForFunction((n) => document.querySelectorAll('.tab').length === n + 1 && document.querySelectorAll('.cell.code .out').length > 20, tabsEx, { timeout: 30000 });
  await idle();
  const ex = await p.evaluate(() => ({
    title: document.querySelector('#nb-title').value,
    errors: [...document.querySelectorAll('.out-error')].map(e => e.textContent),
    outputs: document.querySelectorAll('.cell.code .out').length,
    math: document.querySelectorAll('.cell.text .rendered math').length,
    fracs: document.querySelectorAll('.cell.text .rendered math mfrac').length,
    raw: [...document.querySelectorAll('.cell.text .rendered code')].map(c => c.textContent).filter(t => t.includes('\\')),
  }));
  assert(ex.title === 'Calculus' && ex.errors.length === 0 && ex.outputs > 20, `calculus example ran in "${ex.title}": ${ex.outputs} outputs, errors ${JSON.stringify(ex.errors)}`);
  assert(ex.math > 10 && ex.fracs > 0 && ex.raw.length === 0, `LaTeX in text cells: ${ex.math} formulas, ${ex.fracs} fractions, unrendered ${JSON.stringify(ex.raw)}`);
  // Opening it again returns to the same notebook.
  await p.click('#library-open');
  await p.click('.lib-example[data-id="calculus"]');
  assert(await p.$$eval('.tab', t => t.length) === tabsEx + 1 && await p.$eval('#nb-title', t => t.value) === 'Calculus', 'an example opened twice is one notebook');
  await p.click('.tab.active .tab-close');
  const p3 = await ctx.newPage();
  p3.on('pageerror', e => logs.push('pageerror: ' + e.message));
  await p3.goto(BASE + (KERNEL ? '?kernel=' + KERNEL : '') + '#example=dynamics');
  await p3.waitForFunction(() => document.querySelectorAll('.out-plot').length > 5, null, { timeout: 60000 });
  await p3.waitForFunction(() => document.querySelector('#status').dataset.state === 'idle' && ![...document.querySelectorAll('.cell.code')].some(c => ['queued','running'].includes(c.dataset.status)), null, { timeout: 60000 });
  const dyn = await p3.evaluate(() => ({
    title: document.querySelector('#nb-title').value,
    hash: location.hash,
    errors: [...document.querySelectorAll('.out-error')].map(e => e.textContent),
    plots: document.querySelectorAll('.out-plot canvas').length,
    outputs: document.querySelectorAll('.cell.code .out').length,
  }));
  assert(dyn.title === 'Iteration and chaos' && dyn.hash === '' && dyn.errors.length === 0 && dyn.plots > 5, `#example=dynamics link loads and runs: ${JSON.stringify(dyn)}`);
  await p3.screenshot({ path: path.join(require('node:os').tmpdir(), 'cas-example.png') });
  await p3.close();
  // Checked derivations: checked as typed, the wrong step underlined, and
  // the suggested fact inserted and run.
  const p4 = await ctx.newPage();
  p4.on('pageerror', e => logs.push('pageerror: ' + e.message));
  await p4.goto(BASE + (KERNEL ? '?kernel=' + KERNEL : '') + '#example=derivations');
  await p4.waitForFunction(() => document.querySelectorAll('.out-derive').length > 10, null, { timeout: 60000 });
  await p4.waitForFunction(() => document.querySelector('#status').dataset.state === 'idle' && ![...document.querySelectorAll('.cell.code')].some(c => ['queued','running'].includes(c.dataset.status)), null, { timeout: 60000 });
  const der = await p4.evaluate(() => ({
    errors: [...document.querySelectorAll('.out-error')].map(e => e.textContent),
    proved: document.querySelectorAll('.d-mark.v-proved').length,
    wrong: document.querySelectorAll('.d-mark.v-wrong').length,
    reached: document.querySelectorAll('.out-goal.g-reached').length,
    outline: document.querySelectorAll('.outline-goal').length,
  }));
  assert(der.errors.length === 0 && der.proved > 20 && der.wrong >= 3 && der.reached >= 3, `derivations example: ${JSON.stringify(der)}`);
  const live = (await p4.$$('.cell.code'))[0];
  const lta = await live.$('textarea');
  await lta.fill('derive sqrt(y^2)\n  = y');
  await p4.waitForFunction((el) => el.querySelector('.d-mark.v-wrong') && el.querySelector('.hl .tk-wrong'), live, { timeout: 10000 });
  assert(/checked as you type/.test(await live.$eval('.cell-foot', f => f.textContent)), 'a derivation is checked as it is typed');
  await live.$eval('.d-detail button', b => b.click());
  await p4.waitForFunction((el) => el.querySelector('textarea').value.startsWith('assume y >= 0') && el.querySelector('.d-mark.v-proved') && !el.querySelector('.d-mark.v-wrong'), live, { timeout: 10000 });
  assert(true, 'the suggested fact is assumed and the step proved');
  await p4.close();
  assert(logs.length === 0, 'no console errors' + (logs.length ? ': ' + logs.join('; ') : ''));
  await b.close();
  server.kill();
})();
