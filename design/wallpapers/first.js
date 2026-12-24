//# Ridges
{
  sky(0.66);
  if (dark) { stars(150, H * 0.5, 0.8); }
  const sx = W * (0.25 + r() * 0.5);
  const sy = H * (0.46 + r() * 0.1);
  shine(sx, sy, H * 0.7, glow.at(0.75), 0.25, glow.at(0.32), glow.at(0));
  dot(sx, sy, H * 0.032, sun.at(0.97));
  each(7, i => {
    const t = i / 6;
    const f = sharp(waves(7, 0.62), 1.5);
    const y = H * (0.55 + 0.4 * t);
    hill(y, H * (0.10 - 0.03 * t), f);
    fillBlend(0, y - H * 0.12, 0, y + H * 0.25, mid.to(glow, 0.62).to(near, pow(t, 0.8)).at(1), mid.to(glow, 0.8).to(near, pow(t, 0.9) * 0.94).at(1));
  })
}
//# Dunes
{
  sky(0.55);
  shine(W * (0.2 + r() * 0.6), H * 0.4, H * 0.8, glow.at(0.6), 0.5, glow.at(0.3), glow.at(0));
  if (dark) { stars(110, H * 0.4, 0.7); }
  each(6, i => {
    const t = i / 5;
    const f = waves(2, 0.35);
    const y = H * (0.48 + 0.46 * t);
    const size = H * (0.07 + 0.05 * t);
    hill(y, size, f);
    fillShineLine(0, y - H * 0.1, W * 0.25, y + H * 0.32, glow.to(acc, 0.35).to(near, t * 0.55).at(1), 0.32, mid.to(near, 0.25 + t * 0.45).at(1), mid.to(near, 0.5 + t * 0.5).at(1));
    crest(y, size, f);
    line(u * 0.18, acc.to(white, 0.3).at(0.5 - 0.05 * i));
  })
}
//# Ocean
{
  const far = H * (0.42 + r() * 0.1);
  sky(far / H);
  if (dark) { stars(130, far * 0.8, 0.8); }
  const sx = W * (0.3 + r() * 0.4);
  shine(sx, far, H * 0.62, glow.at(0.85), 0.3, glow.at(0.3), glow.at(0));
  dot(sx, far - H * 0.012, H * 0.06, sun.at(1));
  start(); go(0, far); on(W, far); on(W, H); on(0, H); shut();
  fillShineLine(0, far, 0, H, mid.to(glow, 0.45).at(1), 0.3, mid.to(near, 0.35).at(1), near.at(1));
  const lit0 = dark ? acc.to(white, 0.45) : white;
  each(1300, i => {
    const t = pow(r(), 1.6);
    const y = far + t * (H - far);
    const away = (r() + r() + r() - 1.5) * W * (0.03 + t * 0.22);
    const beside = away / (W * (0.03 + t * 0.12));
    const lit = exp(-beside * beside);
    const inPath = r() < 0.55;
    const x = inPath ? sx + away : r() * W;
    const alpha = inPath ? 0.10 + 0.5 * lit * r() : 0.05 * r();
    const wide = W * (0.02 + t * 0.16) * 0.16 * (0.4 + r());
    oval(x, y, wide, u * (0.03 + t * 0.16), 0, lit0.at(alpha));
  })
}
//# Aurora
{
  cover3(0, 0, 0, H, top.at(1), 0.75, top.to(mid, 0.8).at(1), mid.to(glow, 0.3).at(1));
  if (dark) { stars(220, H * 0.8, 0.85); }
  each(3, b => {
    const f = waves(4, 0.5);
    const c = b < 0.5 ? glow : (b < 1.5 ? glow.to(acc, 0.6) : glow.to(mid, 0.3));
    const base = H * (0.40 + b * 0.13);
    each(420, i => {
      const x = i / 420;
      const wave = f(x);
      const y = base + wave * H * 0.14;
      const high = H * (0.30 + 0.16 * sin(x * 21 + b * 2) + 0.08 * sin(x * 57 + b));
      const beam = 0.45 + 0.55 * abs(sin(x * 33 + b * 1.7 + wave * 3));
      const alpha = (dark ? 0.5 : 0.3) * beam;
      const left = floor(W * x);
      const right = floor(W * (i + 1) / 420);
      start(); go(left, y - high); on(right, y - high); on(right, y); on(left, y); shut();
      fillShineLine(0, y - high, 0, y, c.at(0), 0.75, c.at(alpha * 0.5), c.to(white, 0.25).at(alpha));
    })
  })
  const low = dark ? near : mid;
  each(3, i => {
    hill(H * (0.80 + i * 0.07), H * 0.07, sharp(waves(8, 0.62), 1.6));
    fill(low.to(mid, 0.35).to(near, 0.3 + i * 0.35).at(1));
  })
}
//# Moonrise
{
  sky(0.8);
  if (dark) { stars(260, H * 0.75, 0.9); }
  const x = W * (0.3 + r() * 0.4);
  const y = H * (0.30 + r() * 0.14);
  const R = H * (0.11 + r() * 0.05);
  const halo = dark ? acc : glow;
  shine(x, y, R * 4.6, halo.at(0.5), 0.25, halo.at(0.22), halo.at(0));
  push(0, 0, 0);
  circle(x, y, R);
  fillShine(x - R * 0.35, y - R * 0.4, R * 1.9, acc.to(white, 0.8).at(1), 0.6, acc.to(white, 0.35).at(1), acc.to(mid, 0.5).at(1));
  clip();
  each(22, i => {
    const a = r() * 6.2832;
    const away = sqrt(r()) * R * 0.9;
    dot(x + cos(a) * away, y + sin(a) * away, R * (0.04 + r() * r() * 0.24), acc.to(mid, 0.55).at(0.16));
  })
  pop();
  each(5, i => {
    const t = i / 4;
    const yy = H * (0.70 + 0.24 * t);
    hill(yy, H * 0.07, sharp(waves(6, 0.55), 1.3));
    fillBlend(0, yy - H * 0.08, 0, yy + H * 0.2, mid.to(glow, 0.3).to(near, t).at(1), mid.to(glow, 0.5).to(near, t * 0.9).at(1));
  })
}
//# Orbit
{
  cover2(0, 0, W * 0.4, H, (dark ? near.to(top, 0.5) : top).at(1), (dark ? near : mid).at(1));
  stars(dark ? 420 : 60, H * 1.0, 0.9);
  const R = H * (1.5 + r() * 0.7);
  const x = W * (0.25 + r() * 0.5);
  const y = H * (0.60 + r() * 0.12) + R;
  each(26, i => {
    const t = i / 26;
    dot(x, y, R * (1.16 - 0.16 * t), glow.to(white, t * 0.35).at(0.012 + 0.17 * pow(t, 3.2)));
  })
  push(0, 0, 0);
  circle(x, y, R);
  fillShine(x, y, R, near.at(1), 0.8, near.to(mid, 0.3).at(1), mid.to(glow, 0.45).at(1));
  clip();
  each(16, i => { ring(x, y, R * (1 - i * 0.0012), R * 0.0022, glow.to(white, 0.25).at(0.75 - i * 0.045)); })
  each(60, i => {
    const a = -1.5708 + (r() - 0.5) * 1.4;
    const away = R * (0.72 + r() * 0.26);
    const c = acc.to(white, 0.3).at(0.04 + r() * 0.10);
    const wide = u * (0.3 + r() * 1.6);
    start(); arc(x, y, away, a, a + 0.02 + r() * 0.12);
    line(wide, c);
  })
  pop();
  dot(W * (0.15 + r() * 0.7), H * (0.18 + r() * 0.2), u * 0.9, acc.to(white, 0.5).at(1));
}
//# Launch
{
  sky(0.86);
  if (dark) { stars(240, H * 0.8, 0.85); }
  const x0 = W * (0.2 + r() * 0.2);
  const y0 = H * 0.88;
  const x1 = W * (0.72 + r() * 0.2);
  const y1 = H * 0.1;
  const cx = x0 + W * 0.02;
  const cy = H * 0.12;
  shine(x0, y0, H * 0.55, glow.at(0.85), 0.3, glow.at(0.3), glow.at(0));
  each(4, l => {
    const wide = l < 0.5 ? 7.0 : (l < 1.5 ? 3.2 : (l < 2.5 ? 1.3 : 0.5));
    const alpha = l < 0.5 ? 0.035 : (l < 1.5 ? 0.08 : (l < 2.5 ? 0.3 : 1.0));
    const c = l < 1.5 ? glow : (l < 2.5 ? acc.to(glow, 0.4) : (dark ? acc.to(white, 0.6) : white));
    each(220, i => {
      const t = i / 220;
      const n = (i + 1) / 220;
      const a = (1 - t) * (1 - t);
      const b = 2 * (1 - t) * t;
      const a2 = (1 - n) * (1 - n);
      const b2 = 2 * (1 - n) * n;
      start();
      go(a * x0 + b * cx + t * t * x1, a * y0 + b * cy + t * t * y1);
      on(a2 * x0 + b2 * cx + n * n * x1, a2 * y0 + b2 * cy + n * n * y1);
      line(u * wide * (1 - t * 0.72), c.at(min(1.0, alpha * (1.15 - t * 0.85))));
    })
  })
  each(26, i => {
    const side = r() - 0.5;
    const size = H * (0.02 + r() * 0.055);
    shine(x0 + side * W * 0.17, y0 - r() * H * 0.03, size * 1.6, acc.to(white, 0.35).at(0.30), 0.5, acc.to(glow, 0.5).at(0.14), glow.at(0));
  })
  hill(H * 0.90, H * 0.015, waves(5, 0.5));
  fill(near.at(1));
  box(x0 - W * 0.018, H * 0.78, u * 0.7, H * 0.12, 0, near.at(1));
  box(x0 - W * 0.018 - u * 0.6, H * 0.80, u * 1.9, u * 0.4, 0, near.at(1));
}
//# Dot Matrix
{
  cover2(0, 0, W, H, top.at(1), (dark ? near : mid).at(1));
  const f = waves(3, 0.6);
  const q = waves(3, 0.6);
  const gap = H / 46;
  const calm = mid.to(glow, dark ? 0.18 : 0.35);
  each(46, j => { each(floor(W / gap) + 1, i => {
    const X = (i + 0.5) * gap / W;
    const Y = (j + 0.5) / 46;
    const phase = Y * 2.2 + f(X) * 0.9 + q(Y * 0.6 + X * 0.3) * 0.7;
    const v = pow(0.5 + 0.5 * sin(phase * 5.3407), 2.6);
    dot(X * W, Y * H, gap * (0.10 + 0.34 * v), calm.to(glow.to(acc, v * 0.7), v).at(0.35 + 0.65 * v));
  }) })
}
//# Silk
{
  cover3(0, 0, W, H, top.at(1), 0.6, mid.at(1), (dark ? near : mid.to(glow, 0.5)).at(1));
  each(3, b => {
    const f = waves(3, 0.45);
    const z = waves(3, 0.45);
    const y = H * (0.25 + b * 0.25);
    const c = b < 0.5 ? glow : (b < 1.5 ? acc : glow.to(mid, 0.4));
    each(150, i => {
      const t = i / 150;
      const bow = sin(t * 3.14159);
      start();
      each(121, k => {
        const x = k / 120;
        const spread = z(x * 0.8 + 0.1) * H * 0.26 + H * 0.04;
        on(W * x, y + f(x) * H * 0.22 + spread * (t - 0.5) * 2);
      })
      line(u * 0.13, c.to(white, 0.25 * bow).at((dark ? 0.22 : 0.3) * pow(max(0.0, bow), 1.5)));
    })
  })
}
//# Glass
{
  cover3(0, 0, W, H, top.to(glow, 0.35).at(1), 0.5, mid.at(1), near.at(1));
  shine(W * (0.2 + r() * 0.6), H * (0.2 + r() * 0.4), H * 0.7, glow.at(0.85), 0.5, glow.at(0.42), glow.at(0));
  shine(W * r(), H * (0.7 + r() * 0.3), H * 0.6, acc.at(0.45), 0.5, acc.at(0.22), acc.at(0));
  each(9, i => {
    const w = H * (0.34 + r() * 0.5);
    const x = W * (0.06 + r() * 0.88);
    const y = H * (0.08 + r() * 0.84);
    const a = (r() - 0.5) * 1.1;
    const h = w * (0.32 + r() * 0.5);
    push(x, y, a);
    pane(w, h, h * 0.32, white.at(dark ? 0.20 : 0.42), glow.at(0.10), near.at(dark ? 0.28 : 0.12), u * 0.16);
    pop();
  })
}
