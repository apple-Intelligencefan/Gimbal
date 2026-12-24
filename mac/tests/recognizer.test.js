// The same recognizer in JavaScript, step for step, so it can be tested without a Mac.
// The drawings are made the way a finger makes them: crooked, oval, not closed or too far, corners cut off, uneven speed.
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
// Takes the trembling out of a stroke. The first and last point stay where they are.
function calm(p) {
  return p.map((q, i) => { const w = Math.min(2, i, p.length - 1 - i); let x = 0, y = 0; for (let k = i - w; k <= i + w; k++) { x += p[k][0]; y += p[k][1]; } return [x / (2 * w + 1), y / (2 * w + 1)]; });
}
const path = c => { const o = []; for (let i = 1; i < c.length; i++) for (let s = 0; s < 12; s++) { const t = s / 12; o.push([c[i - 1][0] + (c[i][0] - c[i - 1][0]) * t, c[i - 1][1] + (c[i][1] - c[i - 1][1]) * t]); } o.push(c[c.length - 1]); return o; };
const S = {
  Circle: Array.from({ length: 41 }, (_, i) => { const a = i / 40 * 2 * Math.PI + Math.PI / 2; return [.5 + .4 * Math.cos(a), .5 + .4 * Math.sin(a)]; }),
  'Line Up': path([[.5, .1], [.5, .9]]), 'Line Down': path([[.5, .9], [.5, .1]]), 'Line Left': path([[.9, .5], [.1, .5]]), 'Line Right': path([[.1, .5], [.9, .5]]),
  Check: path([[.1, .45], [.35, .15], [.9, .9]]), Peak: path([[.1, .1], [.5, .9], [.9, .1]]), Corner: path([[.2, .9], [.2, .1], [.8, .1]]), Zigzag: path([[.1, .9], [.9, .9], [.1, .1], [.9, .1]]),
};
const P = { gap: .65, thin: .25, flat: .28, tail: .22, cut: .02, win: 6, head: .16, base: .32, grow: .10, low: .75, span: .16, lead: .03, leadSpan: .05, stretch: .06, line: .92 };
const box = p => { const xs = p.map(q => q[0]), ys = p.map(q => q[1]); return [Math.max(...xs) - Math.min(...xs), Math.max(...ys) - Math.min(...ys)]; };
const mid = p => [p.reduce((a, b) => a + b[0], 0) / p.length, p.reduce((a, b) => a + b[1], 0) / p.length];
function headings(p, closed) { return p.map((_, i) => { const a = closed ? p[(i - 3 + N) % N] : p[Math.max(0, i - 3)], b = closed ? p[(i + 3) % N] : p[Math.min(N - 1, i + 3)]; const x = b[0] - a[0], y = b[1] - a[1], l = Math.max(hyp(x, y), 1e-6); return [x / l, y / l]; }); }
function form(p, closed) { const [w, h] = box(p), s = Math.max(w, h), c = mid(p); const pts = p.map(q => [(q[0] - c[0]) / s, (q[1] - c[1]) / s]); return { pts, dirs: headings(pts, closed), long: len(pts) + (closed ? hyp(pts[0][0] - pts[N - 1][0], pts[0][1] - pts[N - 1][1]) : 0) }; }
// Makes an oval round and a squeezed shape square, without turning it. Tells how squeezed it was, 1 is not at all.
function even(p) {
  const c = mid(p); let xx = 0, yy = 0, xy = 0; for (const q of p) { const x = q[0] - c[0], y = q[1] - c[1]; xx += x * x; yy += y * y; xy += x * y; }
  const half = (xx + yy) / 2, r = Math.sqrt(((xx - yy) / 2) ** 2 + xy * xy), big = half + r, small = Math.max(half - r, 1e-12), thin = Math.sqrt(small / big);
  if (thin < P.thin) return null;
  const a = .5 * Math.atan2(2 * xy, xx - yy), k = Math.cos(a), s = Math.sin(a), g = 1 / thin - 1; // stretch across the long direction
  return { thin, pts: p.map(q => { const x = q[0] - c[0], y = q[1] - c[1], o = -x * s + y * k; return [x - s * o * g, y + k * o * g]; }) };
}
// The part of a stroke that goes round: without a tail before or after it, and with the last gap closed.
function loop(p) {
  const [w, h] = box(p), size = Math.max(w, h); if (Math.min(w, h) / size < P.flat) return null;
  let best = Infinity, from = 0, to = 0; const third = Math.floor(N * P.tail);
  for (let i = 0; i <= third; i++) for (let j = N - 1; j >= N - 1 - third + i; j--) { const d = hyp(p[i][0] - p[j][0], p[i][1] - p[j][1]) / size + P.cut * (i + N - 1 - j); if (d < best) { best = d; from = i; to = j; } }
  const gap = hyp(p[from][0] - p[to][0], p[from][1] - p[to][1]) / size;
  if (gap > P.gap) return null;
  const q = resample([...p.slice(from, to + 1), p[from]], N + 1).slice(0, N); return q.length === N ? q : null;
}
function prepare(raw, template) {
  if (raw.length <= 3 || len(raw) <= .01) return null;
  const p = calm(resample(raw)); const out = { open: form(p, false) };
  const e = even(p); if (e) { out.openEven = form(e.pts, false); out.thin = e.thin; }
  const l = loop(p); if (l) { const f = even(l); if (f) { out.loop = form(f.pts, true); out.loopThin = f.thin; } }
  if (template) { const a = out.open.pts, ends = hyp(a[0][0] - a[N - 1][0], a[0][1] - a[N - 1][1]); out.closed = !!out.loop && ends < .3; }
  return out;
}
const cost = (a, ad, b, bd, i, k) => hyp(a[k][0] - b[i][0], a[k][1] - b[i][1]) + P.head * (1 - (ad[k][0] * bd[i][0] + ad[k][1] * bd[i][1]));
function plain(a, ad, b, bd, s, stop) { let t = 0; const max = stop * N; for (let i = 0; i < N; i++) { t += cost(a, ad, b, bd, i, (i + s) % N); if (t > max) return Infinity; } return t / N; }
// The same, but a corner may come a bit earlier or later.
function bend(a, ad, b, bd) {
  let was = new Array(N).fill(Infinity); 
  for (let i = 0; i < N; i++) { const now = new Array(N).fill(Infinity); for (let k = Math.max(0, i - P.win); k <= Math.min(N - 1, i + P.win); k++) { const c = cost(a, ad, b, bd, i, k); if (!i && !k) { now[k] = 2 * c; continue; } let m = Infinity; if (i && k) m = was[k - 1] + 2 * c; if (i) m = Math.min(m, was[k] + c); if (k) m = Math.min(m, now[k - 1] + c); now[k] = m; } was = now; }
  return was[N - 1] / (2 * N);
}
const turned = (p, d) => { const c = Math.cos(d * Math.PI / 180), s = Math.sin(d * Math.PI / 180); return p.map(v => [v[0] * c - v[1] * s, v[0] * s + v[1] * c]); };
function compare(a, b, closed) {
  const ratio = Math.min(a.long, b.long) / Math.max(a.long, b.long); if (ratio < (b.long < 1.1 ? P.line : .6)) return 0;
  let best = Infinity;
  for (let d = -14; d <= 14; d += 7) {
    const t = turned(a.pts, d), h = turned(a.dirs, d);
    if (closed) { const r = [...t].reverse(), g = [...h].reverse().map(v => [-v[0], -v[1]]); for (let k = 0; k < N; k += 2) { best = Math.min(best, plain(t, h, b.pts, b.dirs, k, best)); best = Math.min(best, plain(r, g, b.pts, b.dirs, k, best)); } }
    else best = Math.min(best, bend(t, h, b.pts, b.dirs));
  }
  return Math.max(0, 1 - best / (P.base + P.grow * Math.min(b.long, 4)));
}
function score(a, t) {
  if (t.closed) return a.loop ? compare(a.loop, t.loop, true) - P.stretch * Math.abs(Math.log(a.loopThin / t.loopThin)) : 0;
  let s = compare(a.open, t.open, false);
  if (a.openEven && t.openEven) s = Math.max(s, compare(a.openEven, t.openEven, false) - P.stretch * Math.abs(Math.log(a.thin / t.thin)));
  return s;
}
function ranks(p, T) { const m = prepare(p); return m ? T.map(t => [t.name, score(m, t.p)]).sort((a, b) => b[1] - a[1]) : []; }
function match(p, T, strict) { const r = ranks(p, T); if (!r.length || r[0][1] < P.low + P.span * strict) return null; if (r[1] && r[0][1] - r[1][1] < P.lead + P.leadSpan * strict) return null; return r[0][0]; }

let seed = 11; const rnd = (a, b) => { seed = (seed * 1103515245 + 12345) % 2147483648; return a + (b - a) * seed / 2147483648; };
const gauss = s => { let t = 0; for (let i = 0; i < 6; i++) t += rnd(-1, 1); return t / 1.414 * s; };
const C = { 'Line Up': [[.5, .1], [.5, .9]], 'Line Down': [[.5, .9], [.5, .1]], 'Line Left': [[.9, .5], [.1, .5]], 'Line Right': [[.1, .5], [.9, .5]],
  Check: [[.1, .45], [.35, .15], [.9, .9]], Peak: [[.1, .1], [.5, .9], [.9, .1]], Corner: [[.2, .9], [.2, .1], [.8, .1]], Zigzag: [[.1, .9], [.9, .9], [.1, .1], [.9, .1]] };
function finish(p, k) { // turn, size, uneven speed, trembling, a hook
  const t = gauss(.11 * k), size = rnd(.22, .75), c = Math.cos(t), s = Math.sin(t);
  let q = p.map(v => { const x = (v[0] - .5) * size, y = (v[1] - .5) * size; return [x * c - y * s, x * s + y * c]; });
  if (rnd(0, 1) < .25 * k) { const a = q[q.length - 1], b = q[q.length - 5], h = rnd(0, 6.28), l = size * rnd(.02, .07); q.push([a[0] + Math.cos(h) * l * .5, a[1] + Math.sin(h) * l * .5], [a[0] + Math.cos(h) * l, a[1] + Math.sin(h) * l]); }
  const n = q.length, want = Math.round(rnd(22, 110)), out = [], w = rnd(0, 6.28), m = rnd(0, .7);
  let at = 0; for (let i = 0; i < want; i++) { const f = Math.min(n - 1.001, Math.max(0, at)); const i0 = Math.floor(f), g = f - i0; out.push([q[i0][0] + (q[i0 + 1][0] - q[i0][0]) * g + gauss(.0015), q[i0][1] + (q[i0 + 1][1] - q[i0][1]) * g + gauss(.0015)]); at += (n - 1) / (want - 1) * (1 + m * Math.sin(w + i / want * 12)); }
  out.push(q[n - 1]); return out;
}
function circle(k) {
  const turns = 1 + gauss(.11 * k), start = rnd(0, 6.28), dir = rnd(0, 1) < .5 ? 1 : -1, flat = 1 - Math.abs(gauss(.26 * k)), tilt = rnd(0, Math.PI), drift = gauss(.14 * k), egg = gauss(.06 * k), ea = rnd(0, 6.28), p = [];
  for (let i = 0; i <= 90; i++) { const f = i / 90, a = start + dir * f * turns * 2 * Math.PI, r = .45 * (1 + drift * (f - .5) + egg * Math.cos(2 * a + ea) + egg * .5 * Math.cos(3 * a)); const x = r * Math.cos(a), y = r * Math.sin(a) * Math.max(.45, flat); p.push([.5 + x * Math.cos(tilt) - y * Math.sin(tilt), .5 + x * Math.sin(tilt) + y * Math.cos(tilt)]); }
  return finish(p, k * .3);
}
function corners(c, k, line) {
  const wide = Math.exp(gauss(line ? 0 : .2 * k));
  let v = c.map(q => [(q[0] - .5) * wide + .5 + gauss(line ? .01 : .06 * k), q[1] + gauss(line ? .01 : .06 * k)]); let p = [];
  for (let i = 1; i < v.length; i++) { const bow = gauss(.05 * k), a = v[i - 1], b = v[i], dx = b[0] - a[0], dy = b[1] - a[1]; for (let s = 0; s < 30; s++) { const t = s / 30, o = Math.sin(t * Math.PI) * bow; p.push([a[0] + dx * t - dy * o, a[1] + dy * t + dx * o]); } }
  p.push(v[v.length - 1]);
  for (let r = Math.floor(rnd(0, 7) * k); r > 0; r--) p = p.map((q, i) => i && i < p.length - 1 ? [(p[i - 1][0] + q[0] + p[i + 1][0]) / 3, (p[i - 1][1] + q[1] + p[i + 1][1]) / 3] : q);
  return finish(p, k);
}
const draw = (name, k) => name === 'Circle' ? circle(k) : corners(C[name], k, name.startsWith('Line'));
function scribble() { let x = 0, y = 0, a = rnd(0, 6.28); const p = [], n = Math.round(rnd(25, 70)), turn = rnd(.3, 1); for (let i = 0; i < n; i++) { a += rnd(-turn, turn); x += Math.cos(a) * .02; y += Math.sin(a) * .02; p.push([x, y]); } return p; }

const T = Object.entries(S).map(([name, p]) => ({ name, p: prepare(p, true) }));
let bad = 0;
for (const [rough, least, worst] of [[.6, 99, 97], [1, 97, 93], [1.4, 91, 80]]) {
  let ok = 0, wrong = 0, low = 100; const row = [], names = Object.keys(S);
  for (const name of names) { let good = 0; for (let i = 0; i < 100; i++) { const m = match(draw(name, rough), T, .5); if (m === name) good++; else if (m) wrong++; } ok += good; low = Math.min(low, good); row.push(name + ' ' + good); }
  const right = ok / names.length, fine = right >= least && low >= worst && wrong <= names.length; if (!fine) bad++;
  console.log(`${fine ? 'ok    ' : 'FAILED'} roughness ${rough}: right ${right.toFixed(1)}%, wrong ${wrong} of ${names.length * 100} | ${row.join(', ')}`);
}
let fired = 0; for (let i = 0; i < 600; i++) if (match(scribble(), T, .5)) fired++;
if (fired > 120) bad++; console.log(`${fired > 120 ? 'FAILED' : 'ok    '} scribbles that ran something: ${fired} of 600`);

// The ready made drawings, read from the app itself, with "the closest one wins".
const text = require('fs').readFileSync(__dirname + '/../Shared/ShapeLibrary.swift', 'utf8').split('LIBRARY START')[1].split('LIBRARY END')[0];
function recipe(r) {
  const o = [], w = r.split(' '); const go = p => { const f = o[o.length - 1]; if (!f) { o.push(p); return; } if (hyp(p[0] - f[0], p[1] - f[1]) <= .001) return; for (let s = 1; s <= 12; s++) o.push([f[0] + (p[0] - f[0]) * s / 12, f[1] + (p[1] - f[1]) * s / 12]); };
  for (let i = 0; i < w.length;) { if (w[i] === 'a') { const n = w.slice(i + 1, i + 7).map(Number); for (let s = 0; s <= 24; s++) { const a = (n[4] + (n[5] - n[4]) * s / 24) * Math.PI / 180, p = [n[0] + n[2] * Math.cos(a), n[1] + n[3] * Math.sin(a)]; if (s) o.push(p); else go(p); } i += 7; } else { go(w[i].split(',').map(Number)); i++; } }
  return o;
}
const L = [...text.matchAll(/\("([^"]+)", "([^"]+)"\)/g)].map(m => ({ name: m[1], pts: recipe(m[2]) }));
const near = (p, T, strict) => { const r = ranks(p, T); return r.length && r[0][1] >= .5 + .3 * strict ? r[0][0] : null; };
// Drawn wider or narrower, bent a little, crooked, with corners cut off.
function sloppy(pts, k) {
  const wide = Math.exp(gauss(.18 * k)), sx = gauss(.05 * k), sy = gauss(.05 * k), a = rnd(0, 6.28), b = rnd(0, 6.28); const r = resample(pts, 90);
  let p = r.map((q, i) => [(q[0] - .5) * wide + .5 + sx * Math.sin(a + i / 14), q[1] + sy * Math.sin(b + i / 14)]);
  for (let n = Math.floor(rnd(0, 6) * k); n > 0; n--) p = p.map((q, i) => i && i < p.length - 1 ? [(p[i - 1][0] + q[0] + p[i + 1][0]) / 3, (p[i - 1][1] + q[1] + p[i + 1][1]) / 3] : q);
  return finish(p, k);
}
for (const [title, set, least, worst] of [['letters', L.filter(l => l.name.length === 1), 95, 80], ['the whole library', L, 93, 70]]) {
  const T2 = set.map(l => ({ name: l.name, p: prepare(l.pts, true) })), wrongs = {}; let ok = 0, low = 100, who = '';
  for (const l of set) { let good = 0; for (let i = 0; i < 60; i++) { const m = near(sloppy(l.pts, 1), T2, .5); if (m === l.name) good++; else { const w = l.name + '→' + m; wrongs[w] = (wrongs[w] || 0) + 1; } } good = good / .6; ok += good; if (good < low) { low = good; who = l.name; } }
  const right = ok / set.length, fine = right >= least && low >= worst; if (!fine) bad++;
  console.log(`${fine ? 'ok    ' : 'FAILED'} ${title}, closest wins: right ${right.toFixed(1)}%, worst ${who} ${low.toFixed(0)}% | ${Object.entries(wrongs).sort((a, b) => b[1] - a[1]).slice(0, 14).map(e => e.join(' ')).join(', ')}`);
}
let loose = 0; const TL = L.filter(l => l.name.length === 1).map(l => ({ name: l.name, p: prepare(l.pts, true) })); for (let i = 0; i < 300; i++) if (near(scribble(), TL, .5)) loose++;
console.log(`       scribbles that became a letter: ${loose} of 300`);
process.exit(bad ? 1 : 0);
