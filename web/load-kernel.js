// Picks the kernel build. The WebAssembly one (kernel-wasm.js) is about
// twice as fast on symbolic work; it needs Wasm GC and the JS String
// Builtins, so engines without them get the JavaScript one (kernel.js).
// `pref` ('js' or 'wasm', from ?kernel= in the page's URL) forces a choice.
export async function loadKernel(pref) {
  if (pref !== 'js') {
    try {
      return { K: await import('./kernel-wasm.js'), backend: 'WebAssembly' };
    } catch (e) {
      if (pref === 'wasm') throw e;
    }
  }
  return { K: await import('./kernel.js'), backend: 'JavaScript' };
}
