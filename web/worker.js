// Runs the MoonBit kernel off the main thread. Long computations can be
// stopped by terminating this worker.
import * as K from './kernel.js';

const ops = {
  eval: ({ src }) => {
    const t0 = performance.now();
    const res = JSON.parse(K.kernel_eval(src));
    res.ms = performance.now() - t0;
    return res;
  },
  reset: () => (K.kernel_reset(), { ok: true }),
  complete: ({ src }) => JSON.parse(K.kernel_complete(src)),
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

self.postMessage({ id: 0, ready: true });
