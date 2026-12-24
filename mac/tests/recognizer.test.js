// The same recognizer in JavaScript, line for line, so it can be tested without a Mac.
const LOW = 0.70, SPAN = 0.16;
const LINE = 0.92, BASE = 0.32, GROW = 0.10;
const N = 48, hyp = Math.hypot;
const len = p => p.slice(1).reduce((s, q, i) => s + hyp(q[0] - p[i][0], q[1] - p[i][1]), 0);
function resample(p, n = N) {
  const total = len(p); if (!total) return p;
  const gap = total / (n - 1), out = [p[0]]; let prev = p[0], carried = 0, i = 1;
  while (i < p.length && out.length < n) {
    const q = p[i], d = hyp(q[0] - prev[0], q[1] - prev[1]);
    if (d > 0 && carried + d >= gap) {
      const t = (gap - carried) / d; prev = [prev[0] + t * (q[0] - prev[0]), prev[1] + t * (q[1] - prev[1])];
      out.push(prev); carried = 0;
    } else { carried += d; prev = q; i++; }
  }
  while (out.length < n) out.push(p[p.length - 1]);
  return out;
}
// Which way the finger goes at every point, measured over a few points so trembling does not count.
function headings(p, closed) {
  return p.map((_, i) => {
    const a = closed ? p[(i - 3 + N) % N] : p[Math.max(0, i - 3)], b = closed ? p[(i + 3) % N] : p[Math.min(N - 1, i + 3)];
    const x = b[0] - a[0], y = b[1] - a[1], l = Math.max(hyp(x, y), 1e-6); return [x / l, y / l];
  });
}
// Takes the trembling out of a stroke. The first and last point stay where they are.
function calm(p) {
  return p.map((q, i) => { const w = Math.min(2, i, p.length - 1 - i); let x = 0, y = 0; for (let k = i - w; k <= i + w; k++) { x += p[k][0]; y += p[k][1]; } return [x / (2 * w + 1), y / (2 * w + 1)]; });
}
function prepare(raw) {
  if (raw.length <= 3 || len(raw) <= 0.01) return null;
  const p = calm(resample(raw)), xs = p.map(q => q[0]), ys = p.map(q => q[1]);
  const w = Math.max(...xs) - Math.min(...xs), h = Math.max(...ys) - Math.min(...ys), size = Math.max(w, h);
  const cx = xs.reduce((a, b) => a + b) / N, cy = ys.reduce((a, b) => a + b) / N;
  const pts = p.map(q => [(q[0] - cx) / size, (q[1] - cy) / size]);
  const ends = hyp(pts[0][0] - pts[N - 1][0], pts[0][1] - pts[N - 1][1]);
  const closed = ends < 0.3 && Math.min(w, h) / size > 0.45;
  return { pts, closed, dirs: headings(pts, closed), long: len(pts) };
}
// 0 is the same place and heading everywhere. A heading straight the other way counts most.
const dist = (a, ad, b, bd, s) => { let t = 0; for (let i = 0; i < N; i++) { const k = (i + s) % N, p = a[k], q = b[i], u = ad[k], v = bd[i]; t += hyp(p[0] - q[0], p[1] - q[1]) + 0.16 * (1 - (u[0] * v[0] + u[1] * v[1])); } return t / N; };
function score(a, b) {
  if (a.closed !== b.closed) return 0;
  const ratio = Math.min(a.long, b.long) / Math.max(a.long, b.long);
  // A straight line has to be really straight. A long, winding shape gets more room.
  if (ratio < (Math.min(a.long, b.long) < 1.3 ? LINE : 0.68)) return 0;
  let best = Infinity;
  for (let d = -14; d <= 14; d += 7) {
    const c = Math.cos(d * Math.PI / 180), s = Math.sin(d * Math.PI / 180), turn = p => [p[0] * c - p[1] * s, p[0] * s + p[1] * c];
    const t = a.pts.map(turn), h = a.dirs.map(turn);
    if (a.closed) { const r = [...t].reverse(), g = [...h].reverse().map(v => [-v[0], -v[1]]); for (let k = 0; k < N; k += 2) best = Math.min(best, dist(t, h, b.pts, b.dirs, k), dist(r, g, b.pts, b.dirs, k)); }
    else best = Math.min(best, dist(t, h, b.pts, b.dirs, 0));
  }
  return Math.max(0, 1 - best / (BASE + GROW * Math.min(b.long, 4)));
}
function match(stroke, T, strict) {
  const m = prepare(stroke); if (!m) return null;
  const r = T.map(t => [t.name, score(m, t.p)]).sort((a, b) => b[1] - a[1]);
  if (r[0][1] < LOW + SPAN * strict) return null;
  if (r[0][1] - r[1][1] < 0.03 + 0.05 * strict) return null;
  return r[0][0];
}
const path = c => { const o = []; for (let i = 1; i < c.length; i++) for (let s = 0; s < 12; s++) { const t = s / 12; o.push([c[i - 1][0] + (c[i][0] - c[i - 1][0]) * t, c[i - 1][1] + (c[i][1] - c[i - 1][1]) * t]); } o.push(c[c.length - 1]); return o; };
const S = {
  Circle: Array.from({ length: 41 }, (_, i) => { const a = i / 40 * 2 * Math.PI + Math.PI / 2; return [.5 + .4 * Math.cos(a), .5 + .4 * Math.sin(a)]; }),
  'Line Up': path([[.5, .1], [.5, .9]]), 'Line Down': path([[.5, .9], [.5, .1]]), 'Line Left': path([[.9, .5], [.1, .5]]), 'Line Right': path([[.1, .5], [.9, .5]]),
  Check: path([[.1, .45], [.35, .15], [.9, .9]]), Peak: path([[.1, .1], [.5, .9], [.9, .1]]), Corner: path([[.2, .9], [.2, .1], [.8, .1]]), Zigzag: path([[.1, .9], [.9, .9], [.1, .1], [.9, .1]]),
};
const T = Object.entries(S).map(([name, p]) => ({ name, p: prepare(p) }));
let seed = 7; const rnd = (a, b) => { seed = (seed * 1103515245 + 12345) % 2147483648; return a + (b - a) * seed / 2147483648; };
function sloppy(p, amount) {
  const turn = rnd(-.16, .16) * amount, sx = rnd(.25, .9), sy = sx * rnd(1 - .18 * amount, 1 + .2 * amount), bow = rnd(-.09, .09) * amount * sx, j = .003 * amount;
  const spin = rnd(0, 1), flip = rnd(0, 1) < .5;
  let q = p; if (p === S.Circle) { const k = Math.floor(spin * 40), r = p.slice(0, 40); q = [...r.slice(k), ...r.slice(0, k)]; if (flip) q.reverse(); q = q.slice(0, 40 - Math.floor(rnd(0, 3) * amount)); }
  return q.map((v, i) => { const x = (v[0] - .5) * sx, y = (v[1] - .5) * sy, b = Math.sin(i / q.length * Math.PI) * bow; return [x * Math.cos(turn) - y * Math.sin(turn) + b + rnd(-j, j), x * Math.sin(turn) + y * Math.cos(turn) + b + rnd(-j, j)]; });
}
let bad = 0; const mix = {};
for (const strict of [0, .5, 1]) for (const amount of [1, 1.6]) {
  let ok = 0, wrong = 0, n = 0; const per = {};
  for (const [name, p] of Object.entries(S)) for (let i = 0; i < 400; i++) { const m = match(sloppy(p, amount), T, strict); n++; if (m === name) { ok++; per[name] = (per[name] || 0) + 1; } else if (m) { wrong++; mix[name + '>' + m] = (mix[name + '>' + m] || 0) + 1; } }
  bad += wrong;
  console.log(`strict ${strict} sloppiness ${amount}: right ${(ok / n * 100).toFixed(1)}%  wrong ${wrong}  nothing ${n - ok - wrong}  weakest ${Object.entries(per).sort((a, b) => a[1] - b[1])[0].join(' ')}/400`);
}
let fired = 0; const by = {}; for (let i = 0; i < 2000; i++) { let x = 0, y = 0, a = rnd(0, 6.28); const p = []; for (let k = 0; k < 40; k++) { a += rnd(-.9, .9); x += Math.cos(a) * .03; y += Math.sin(a) * .03; p.push([x, y]); } const m = match(p, T, .5); if (m) { fired++; by[m] = (by[m] || 0) + 1; } }
console.log(`random scribbles that ran something at the normal setting: ${fired} of 2000`, JSON.stringify(by));
console.log('mixed up', JSON.stringify(mix));
const names = Object.keys(S); let close = [];
for (let i = 0; i < T.length; i++) for (let k = i + 1; k < T.length; k++) close.push([score(T[i].p, T[k].p).toFixed(2), names[i], names[k]]);
console.log('closest pairs', close.sort((a, b) => b[0] - a[0]).slice(0, 4).map(c => c.join(' ')).join(' | '));
process.exit(bad ? 1 : 0);
