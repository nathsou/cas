// Runs the MoonBit kernel off the main thread. Long computations can be
// stopped by terminating this worker.
import { loadKernel } from './load-kernel.js';

const { K, backend } = await loadKernel(new URL(import.meta.url).searchParams.get('kernel'));
// A new seed for each session, so random() differs from one to the next.
K.kernel_eval(`seed(${crypto.getRandomValues(new Uint32Array(2)).join('')})`);

const ops = {
  eval: ({ src }) => {
    const t0 = performance.now();
    const res = JSON.parse(K.kernel_eval(src));
    res.ms = performance.now() - t0;
    return res;
  },
  // Derivations checked as they are typed: changes nothing in the session.
  check: ({ src }) => JSON.parse(K.kernel_check(src)),
  reset: () => (K.kernel_reset(), { ok: true }),
  plot: ({ fns, v, x0, x1 }) => JSON.parse(K.kernel_plot(fns.join('\n'), v, x0, x1)),
  cplot: ({ fn, v, re0, re1, im0, im1, w, h }) => JSON.parse(K.kernel_cplot(fn, v, re0, re1, im0, im1, w, h)),
};

self.onmessage = (ev) => {
  const { id, op } = ev.data;
  let res;
  try {
    res = ops[op](ev.data);
  } catch (e) {
    res = { ok: false, outputs: [], error: { message: 'internal error: ' + (e && e.message ? e.message : String(e)) } };
  }
  self.postMessage({ id, res });
};

self.postMessage({ id: 0, ready: true, backend });
