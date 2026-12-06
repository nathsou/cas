// Canvas function plots: axes with readable ticks, pan (drag), zoom (wheel),
// reset (double-click) and a hover readout. Resampling over a new range is
// delegated to `resample(x0, x1)`, which resolves to fresh plot data.

const PALETTE = ['#2a6fdb', '#d9480f', '#2b8a3e', '#9c36b5', '#c2255c', '#0b7285', '#e67700'];

function niceStep(span, target) {
  const raw = span / target;
  const mag = Math.pow(10, Math.floor(Math.log10(raw)));
  const r = raw / mag;
  const m = r < 1.5 ? 1 : r < 3 ? 2 : r < 7 ? 5 : 10;
  return m * mag;
}

function fmtTick(v, step) {
  if (Math.abs(v) < step * 1e-9) return '0';
  const digits = Math.max(0, -Math.floor(Math.log10(step) + 1e-9));
  if (Math.abs(v) >= 1e6 || (Math.abs(v) < 1e-4 && v !== 0)) return v.toExponential(1);
  return v.toFixed(Math.min(digits, 10));
}

function fmtValue(v) {
  if (v === null || !isFinite(v)) return '—';
  const a = Math.abs(v);
  if (a !== 0 && (a >= 1e6 || a < 1e-4)) return v.toExponential(4);
  return String(Number(v.toPrecision(6)));
}

/** Robust y-range: ignores spikes near poles. */
function autoRange(series) {
  const vals = [];
  for (const s of series) {
    if (s.points) { for (const [, y] of s.points) if (y !== null && isFinite(y)) vals.push(y); }
    else for (const y of s.ys) if (y !== null && isFinite(y)) vals.push(y);
  }
  if (vals.length === 0) return [-1, 1];
  vals.sort((a, b) => a - b);
  const q = (p) => vals[Math.min(vals.length - 1, Math.max(0, Math.floor(p * (vals.length - 1))))];
  let lo = vals[0], hi = vals[vals.length - 1];
  const qlo = q(0.03), qhi = q(0.97);
  if (hi - lo > 6 * (qhi - qlo) && qhi > qlo) { lo = qlo; hi = qhi; }
  if (hi - lo < 1e-12) { lo -= 1; hi += 1; }
  const pad = (hi - lo) * 0.08;
  return [lo - pad, hi + pad];
}

export class Plot {
  constructor(container, data, resample) {
    this.data = data;
    this.resample = resample;
    this.home = { x0: data.x0, x1: data.x1 };
    const [y0, y1] = autoRange(data.series);
    this.view = { x0: data.x0, x1: data.x1, y0, y1 };
    this.homeY = [y0, y1];
    this.hover = null;
    this.pending = 0;

    this.root = document.createElement('div');
    this.root.className = 'plot';
    this.canvas = document.createElement('canvas');
    this.canvas.setAttribute('role', 'img');
    this.canvas.setAttribute('aria-label', 'Plot of ' + data.series.map((s) => s.label).join(', '));
    this.readout = document.createElement('div');
    this.readout.className = 'plot-readout';
    this.legend = document.createElement('div');
    this.legend.className = 'plot-legend';
    data.series.forEach((s, i) => {
      const item = document.createElement('span');
      item.className = 'plot-key';
      item.innerHTML = `<i style="background:${PALETTE[i % PALETTE.length]}"></i>${s.mathml}`;
      this.legend.appendChild(item);
    });
    if (data.series.length === 1 && data.series[0].points) this.legend.replaceChildren();
    const hint = document.createElement('span');
    hint.className = 'plot-hint';
    hint.textContent = 'drag to pan · scroll to zoom · double-click to reset';
    this.legend.appendChild(hint);
    this.root.append(this.canvas, this.readout, this.legend);
    container.appendChild(this.root);

    this.bind();
    this.ro = new ResizeObserver(() => this.draw());
    this.ro.observe(this.root);
  }

  bind() {
    const c = this.canvas;
    let drag = null;
    c.addEventListener('pointerdown', (e) => {
      drag = { x: e.clientX, y: e.clientY, view: { ...this.view } };
      c.setPointerCapture(e.pointerId);
    });
    c.addEventListener('pointermove', (e) => {
      const r = c.getBoundingClientRect();
      if (drag) {
        const dx = ((e.clientX - drag.x) / r.width) * (drag.view.x1 - drag.view.x0);
        const dy = ((e.clientY - drag.y) / r.height) * (drag.view.y1 - drag.view.y0);
        this.view = { x0: drag.view.x0 - dx, x1: drag.view.x1 - dx, y0: drag.view.y0 + dy, y1: drag.view.y1 + dy };
        this.scheduleResample();
      }
      this.hover = { px: e.clientX - r.left, py: e.clientY - r.top };
      this.draw();
    });
    c.addEventListener('pointerup', () => { drag = null; });
    c.addEventListener('pointerleave', () => { this.hover = null; this.draw(); });
    c.addEventListener('wheel', (e) => {
      e.preventDefault();
      const r = c.getBoundingClientRect();
      const fx = (e.clientX - r.left) / r.width, fy = (e.clientY - r.top) / r.height;
      const k = Math.exp(Math.sign(e.deltaY) * Math.min(Math.abs(e.deltaY), 100) * 0.0025);
      const v = this.view;
      const cx = v.x0 + fx * (v.x1 - v.x0), cy = v.y1 - fy * (v.y1 - v.y0);
      const zoomY = !e.altKey, zoomX = !e.shiftKey;
      this.view = {
        x0: zoomX ? cx - (cx - v.x0) * k : v.x0,
        x1: zoomX ? cx + (v.x1 - cx) * k : v.x1,
        y0: zoomY ? cy - (cy - v.y0) * k : v.y0,
        y1: zoomY ? cy + (v.y1 - cy) * k : v.y1,
      };
      this.scheduleResample();
      this.draw();
    }, { passive: false });
    c.addEventListener('dblclick', () => {
      this.view = { ...this.home, y0: this.homeY[0], y1: this.homeY[1] };
      this.scheduleResample();
      this.draw();
    });
  }

  scheduleResample() {
    clearTimeout(this.timer);
    if (this.data.series.some((s) => s.points)) return;
    this.timer = setTimeout(async () => {
      const { x0, x1 } = this.view;
      if (x0 >= this.data.x0 && x1 <= this.data.x1 && (x1 - x0) > 0.6 * (this.data.x1 - this.data.x0)) return;
      const ticket = ++this.pending;
      // Sample a bit beyond the view so that small pans need no new data.
      const w = x1 - x0;
      const fresh = await this.resample(x0 - 0.25 * w, x1 + 0.25 * w);
      if (ticket !== this.pending || !fresh || fresh.error) return;
      this.data = fresh;
      this.draw();
    }, 90);
  }

  draw() {
    const c = this.canvas, dpr = window.devicePixelRatio || 1;
    const W = this.root.clientWidth, H = Math.round(Math.min(360, Math.max(220, W * 0.55)));
    if (W === 0) return;
    if (c.width !== Math.round(W * dpr) || c.height !== Math.round(H * dpr)) {
      c.width = Math.round(W * dpr); c.height = Math.round(H * dpr);
      c.style.width = W + 'px'; c.style.height = H + 'px';
    }
    const g = c.getContext('2d');
    g.setTransform(dpr, 0, 0, dpr, 0, 0);
    const css = getComputedStyle(this.root);
    const fg = css.getPropertyValue('--fg').trim() || '#222';
    const grid = css.getPropertyValue('--grid').trim() || '#e5e5e5';
    const muted = css.getPropertyValue('--muted').trim() || '#888';
    g.clearRect(0, 0, W, H);
    const { x0, x1, y0, y1 } = this.view;
    const X = (x) => ((x - x0) / (x1 - x0)) * W;
    const Y = (y) => H - ((y - y0) / (y1 - y0)) * H;

    // Grid and ticks.
    g.font = '11px system-ui, sans-serif';
    g.lineWidth = 1;
    const sx = niceStep(x1 - x0, Math.max(3, W / 90)), sy = niceStep(y1 - y0, Math.max(3, H / 60));
    g.strokeStyle = grid;
    g.beginPath();
    for (let t = Math.ceil(x0 / sx) * sx; t <= x1; t += sx) { const p = Math.round(X(t)) + 0.5; g.moveTo(p, 0); g.lineTo(p, H); }
    for (let t = Math.ceil(y0 / sy) * sy; t <= y1; t += sy) { const p = Math.round(Y(t)) + 0.5; g.moveTo(0, p); g.lineTo(W, p); }
    g.stroke();
    // Axes, pinned to the edges when the origin is out of view.
    const ax = Math.min(H - 1, Math.max(0, Y(0))), ay = Math.min(W - 1, Math.max(0, X(0)));
    g.strokeStyle = muted;
    g.beginPath();
    g.moveTo(0, Math.round(ax) + 0.5); g.lineTo(W, Math.round(ax) + 0.5);
    g.moveTo(Math.round(ay) + 0.5, 0); g.lineTo(Math.round(ay) + 0.5, H);
    g.stroke();
    g.fillStyle = muted;
    g.textAlign = 'center'; g.textBaseline = ax > H - 16 ? 'bottom' : 'top';
    for (let t = Math.ceil(x0 / sx) * sx; t <= x1; t += sx) {
      if (Math.abs(t) < sx * 1e-9) continue;
      g.fillText(fmtTick(t, sx), X(t), ax > H - 16 ? ax - 3 : ax + 3);
    }
    g.textAlign = ay > W - 40 ? 'right' : 'left'; g.textBaseline = 'middle';
    for (let t = Math.ceil(y0 / sy) * sy; t <= y1; t += sy) {
      if (Math.abs(t) < sy * 1e-9) continue;
      g.fillText(fmtTick(t, sy), ay > W - 40 ? ay - 4 : ay + 4, Y(t));
    }

    // Curves.
    const d = this.data;
    const curves = d.series.filter((s) => !s.points);
    const n = curves.length ? curves[0].ys.length - 1 : 0;
    const span = y1 - y0;
    g.lineWidth = 2; g.lineJoin = 'round';
    d.series.forEach((s, i) => {
      if (s.points) {
        g.fillStyle = PALETTE[i % PALETTE.length];
        const r = s.points.length > 400 ? 1.6 : 3;
        for (const [px, py] of s.points) {
          if (px === null || py === null) continue;
          g.beginPath(); g.arc(X(px), Y(py), r, 0, 2 * Math.PI); g.fill();
        }
        return;
      }
      g.strokeStyle = PALETTE[i % PALETTE.length];
      g.beginPath();
      let pen = false, prev = null;
      for (let k = 0; k <= n; k++) {
        const y = s.ys[k];
        if (y === null || !isFinite(y)) { pen = false; prev = null; continue; }
        const x = d.x0 + ((d.x1 - d.x0) * k) / n;
        // Break the line across poles: a huge jump that crosses the view.
        if (prev !== null && Math.abs(y - prev) > 2 * span &&
            ((y > y1 && prev < y0) || (y < y0 && prev > y1))) pen = false;
        const py = Math.max(-1e4, Math.min(1e4, Y(y)));
        if (pen) g.lineTo(X(x), py); else g.moveTo(X(x), py);
        pen = true; prev = y;
      }
      g.stroke();
    });

    // Hover readout.
    if (this.hover && n === 0 && d.series.some((s) => s.points)) {
      // Nearest point under the cursor.
      let best = null, bd = 144;
      for (const s of d.series) for (const [px, py] of s.points || []) {
        const dd = (X(px) - this.hover.px) ** 2 + (Y(py) - this.hover.py) ** 2;
        if (dd < bd) { bd = dd; best = [px, py]; }
      }
      this.readout.innerHTML = best ? `(${fmtValue(best[0])}, ${fmtValue(best[1])})` : '';
      this.readout.style.visibility = best ? 'visible' : 'hidden';
    } else if (this.hover && n > 0) {
      const xv = x0 + (this.hover.px / W) * (x1 - x0);
      const k = Math.round(((xv - d.x0) / (d.x1 - d.x0)) * n);
      g.strokeStyle = muted; g.setLineDash([3, 3]); g.lineWidth = 1;
      g.beginPath(); g.moveTo(this.hover.px + 0.5, 0); g.lineTo(this.hover.px + 0.5, H); g.stroke();
      g.setLineDash([]);
      const parts = [`${d.var} = ${fmtValue(xv)}`];
      curves.forEach((s, i) => {
        const y = k >= 0 && k <= n ? s.ys[k] : null;
        parts.push(`<span style="color:${PALETTE[i % PALETTE.length]}">●</span> ${fmtValue(y)}`);
        if (y !== null && isFinite(y) && y >= y0 && y <= y1) {
          g.fillStyle = PALETTE[i % PALETTE.length];
          g.beginPath(); g.arc(this.hover.px, Y(y), 3.5, 0, 2 * Math.PI); g.fill();
        }
      });
      this.readout.innerHTML = parts.join('&nbsp;&nbsp;');
      this.readout.style.visibility = 'visible';
    } else {
      this.readout.style.visibility = 'hidden';
    }
    g.fillStyle = fg;
  }
}

/** Plain-text plot for terminals (used by the REPL). */
export function asciiPlot(data, width = 64, height = 18) {
  const [y0, y1] = autoRange(data.series);
  const rows = Array.from({ length: height }, () => Array(width).fill(' '));
  const marks = ['*', '+', 'o', 'x', '#', '%', '@'];
  const zr = Math.round(((y1 - 0) / (y1 - y0)) * (height - 1));
  if (zr >= 0 && zr < height) rows[zr].fill('-');
  const zc = Math.round(((0 - data.x0) / (data.x1 - data.x0)) * (width - 1));
  if (zc >= 0 && zc < width) for (const r of rows) r[zc] = r[zc] === '-' ? '+' : '|';
  data.series.forEach((s, i) => {
    if (s.points) {
      for (const [x, y] of s.points) {
        if (y === null || y < y0 || y > y1) continue;
        const c = Math.round(((x - data.x0) / (data.x1 - data.x0)) * (width - 1));
        const r = Math.round(((y1 - y) / (y1 - y0)) * (height - 1));
        if (c >= 0 && c < width) rows[r][c] = marks[i % marks.length];
      }
      return;
    }
    const n = s.ys.length - 1;
    for (let c = 0; c < width; c++) {
      const y = s.ys[Math.round((c / (width - 1)) * n)];
      if (y === null || !isFinite(y) || y < y0 || y > y1) continue;
      const r = Math.round(((y1 - y) / (y1 - y0)) * (height - 1));
      rows[r][c] = marks[i % marks.length];
    }
  });
  const lines = rows.map((r) => '  │' + r.join(''));
  lines.unshift(`  ${fmtValue(y1)}`);
  lines.push(`  ${fmtValue(y0)}  (${data.var} from ${fmtValue(data.x0)} to ${fmtValue(data.x1)})`);
  data.series.forEach((s, i) => lines.push(`  ${marks[i % marks.length]} ${s.label}`));
  return lines.join('\n');
}
