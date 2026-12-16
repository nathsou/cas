// Loads the WebAssembly (wasm-gc) build of the kernel, with the same exports
// as kernel.js. Strings cross the boundary as JS strings, through the
// JS String Builtins proposal (Chrome 130+, Firefox 134+, Node 22+); where
// the engine lacks it, importing this module fails and the caller falls
// back to kernel.js.
const url = new URL('./kernel.wasm', import.meta.url);
const bytes = typeof process !== 'undefined' && process.versions?.node
  ? (await import('node:fs')).readFileSync(url)
  : await (await fetch(url)).arrayBuffer();
const mod = await WebAssembly.compile(bytes, { builtins: ['js-string'], importedStringConstants: '_' });
// Big integers are the engine's BigInt (see src/num/big_wasm.mbt).
const bigint = {
  of_int: (i) => BigInt(i),
  add: (a, b) => a + b,
  sub: (a, b) => a - b,
  mul: (a, b) => a * b,
  div: (a, b) => a / b,
  neg: (a) => -a,
  compare: (a, b) => (a < b ? -1 : a > b ? 1 : 0),
  is_even: (a) => (a & 1n) === 0n,
  to_int: (a) => Number(BigInt.asIntN(32, a)),
  to_double: (a) => Number(a),
  to_string: (a) => a.toString(),
  bit_length: (a) => (a < 0n ? -a : a).toString(2).length - (a === 0n ? 1 : 0),
  shl: (a, k) => a << BigInt(k),
  shr: (a, k) => a >> BigInt(k),
  powmod: (b, e, m) => {
    let r = 1n;
    b %= m;
    if (b < 0n) b += m;
    for (; e > 0n; e >>= 1n) {
      if (e & 1n) r = (r * b) % m;
      b = (b * b) % m;
    }
    return r;
  },
  hash: (a) => Number(BigInt.asIntN(32, a)),
};
const imports = { bigint };
for (const i of WebAssembly.Module.imports(mod)) {
  if (i.module === 'bigint') continue;
  if (i.module !== '_') throw new Error(`kernel.wasm: unsupported import ${i.module}.${i.name}`);
  // String constants: the import's name is the string itself.
  (imports._ ??= {})[i.name] = i.name;
}
const { exports: K } = await WebAssembly.instantiate(mod, imports);
export const {
  kernel_reset, kernel_analyze, kernel_complete, kernel_docs,
  kernel_doc_types, kernel_preview, kernel_plot, kernel_cplot,
} = K;

// A stack overflow traps out of WebAssembly, so it is caught here rather
// than per statement as in kernel.js; the kernel recovers on the next call.
export function kernel_eval(src) { return guarded(K.kernel_eval, src); }
export function kernel_check(src) { return guarded(K.kernel_check, src); }

function guarded(f, src) {
  try {
    return f(src);
  } catch (e) {
    if (!(e instanceof RangeError)) throw e;
    return JSON.stringify({ ok: false, outputs: [], error: { message: 'recursion too deep: the stack ran out. A function whose recursive call is its last step (a tail call) can recurse without limit, and fold, nest and while loop without recursion.' } });
  }
}
