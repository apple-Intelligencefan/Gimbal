// Made by wallpaper-design/port.py out of motifs.js. Do not change it here.
import CoreGraphics
import Foundation

// swiftlint:disable all
extension Pen {
    static let motifs = ["City", "Forest", "Nebula", "Galaxy", "Agate", "Paper Cut", "Low Poly", "Bokeh", "Circuit", "Neon Grid", "Warp", "Mesh", "Signal", "Eclipse", "Snowfall", "Ringed", "Tiles", "Bloom", "Fireworks", "Flow"]

    func draw(_ motif: String) {
        switch motif {
        case "City": drawCity()
        case "Forest": drawForest()
        case "Nebula": drawNebula()
        case "Galaxy": drawGalaxy()
        case "Agate": drawAgate()
        case "Paper Cut": drawPaperCut()
        case "Low Poly": drawLowPoly()
        case "Bokeh": drawBokeh()
        case "Circuit": drawCircuit()
        case "Neon Grid": drawNeonGrid()
        case "Warp": drawWarp()
        case "Mesh": drawMesh()
        case "Signal": drawSignal()
        case "Eclipse": drawEclipse()
        case "Snowfall": drawSnowfall()
        case "Ringed": drawRinged()
        case "Tiles": drawTiles()
        case "Bloom": drawBloom()
        case "Fireworks": drawFireworks()
        case "Flow": drawFlow()
        default: break
        }
    }

    private func drawCity() {
        sky(0.8);
        if (dark) { stars(170, H * 0.5, 0.8); }
        let sx = W * (0.2 + r() * 0.6);
        let sy = H * (0.4 + r() * 0.12);
        shine(sx, sy, H * 0.75, glow.at(0.7), 0.3, glow.at(0.26), glow.at(0));
        dot(sx, sy, H * 0.07, sun.at(0.95));
        each(4, { i in
          let t = i / 3;
          let base = mid.to(glow, 0.5 - t * 0.35).to(near, 0.15 + t * 0.8);
          let low = H * (0.72 - 0.05 * t);
          var x = -r() * H * 0.1;
          while (x < W) {
            let wide = H * (0.05 + r() * 0.07) * (0.8 + t * 0.6);
            let high = H * (0.05 + r() * r() * 0.32) * (1.1 - t * 0.2);
            let y = low - high + t * H * 0.12;
            start(); go(x, H); on(x, y); on(x + wide, y); on(x + wide, H); shut();
            fillBlend(0, y, 0, H, base.at(1), base.to(glow, 0.3 - t * 0.28).at(1));
            if (r() < 0.22) { start(); go(x + wide * 0.5, y); on(x + wide * 0.5, y - H * (0.02 + r() * 0.05)); line(u * 0.22, base.at(1)); }
            let cell = H * (0.0085 + t * 0.003);
            let cols = floor(wide / cell / 1.7);
            let rows = floor((H - y) / cell / 2.1);
            each(cols, { a in each(rows, { b in
              if (r() < 0.05 + t * 0.13) {
                box(x + cell * (0.7 + a * 1.7), y + cell * (1.0 + b * 2.1), cell * 0.8, cell * 1.05, 0, acc.to(white, 0.25).at(0.3 + r() * 0.6));
              }
            }) })
            x += wide * (1.0 + r() * 0.14);
          }
        })
        cover2(0, H * 0.72, 0, H * 1.02, near.at(0), near.at(0.92));
    }

    private func drawForest() {
        sky(0.75);
        if (dark) { stars(150, H * 0.45, 0.7); }
        let sx = W * (0.25 + r() * 0.5);
        shine(sx, H * 0.36, H * 0.7, glow.at(0.65), 0.3, glow.at(0.25), glow.at(0));
        dot(sx, H * 0.36, H * 0.05, sun.at(0.92));
        each(6, { i in
          let t = i / 5;
          let f = waves(3, 0.5);
          let y = H * (0.5 + 0.42 * t);
          let c = mid.to(glow, 0.55 - 0.4 * t).to(near, pow(t, 0.75));
          hill(y, H * 0.05, f);
          fill(c.at(1));
          let count = floor(105 - t * 68);
          each(count, { k in
            let x = (k + r()) / count;
            let high = H * (0.05 + 0.13 * t) * (0.65 + r() * 0.7);
            let foot = y + f(x) * H * 0.05 + H * 0.012;
            let wide = high * (0.2 + r() * 0.06);
            let px = x * W;
            start();
            go(px, foot - high);
            each(5, { s in
              let q = (s + 1) / 5;
              on(px + wide * q, foot - high * (1 - q) * 0.92);
              on(px + wide * q * 0.55, foot - high * (1 - q) * 0.92 - high * 0.02);
            })
            on(px, foot);
            each(5, { s in
              let q = (5 - s) / 5;
              on(px - wide * q * 0.55, foot - high * (1 - q) * 0.92 - high * 0.02);
              on(px - wide * q, foot - high * (1 - q) * 0.92);
            })
            shut();
            fill(c.at(1));
          })
          cover3(0, y - H * 0.02, 0, y + H * 0.2, glow.at(0), 0.6, mid.to(glow, 0.6).at(0.2 - t * 0.17), mid.to(glow, 0.6).at(0));
        })
    }

    private func drawNebula() {
        cover2(0, 0, W, H, dark ? near.to(top, 0.6).at(1) : top.at(1), dark ? near.at(1) : mid.at(1));
        let a0 = r() * 6.283;
        let f = waves(3, 0.6);
        add(dark);
        each(110, { i in
          let t = r();
          let x = W * (0.5 + (t - 0.5) * 1.2);
          let y = H * (0.5 + sin(a0) * (t - 0.5) * 0.9 + f(t) * 0.2 + (r() - 0.5) * 0.34);
          let R = H * (0.07 + r() * r() * 0.4);
          let pick = r();
          let c = pick < 0.45 ? (dark ? glow : acc) : (pick < 0.75 ? mid.to(dark ? glow : acc, 0.35) : (dark ? acc.to(glow, 0.35) : near.to(acc, 0.5)));
          shine(x, y, R, c.at((dark ? 0.16 : 0.2) * (0.4 + r())), 0.45, c.at(0.06), c.at(0));
        })
        add(false);
        each(26, { i in
          let t = r();
          let x = W * t;
          let y = H * (0.5 + sin(a0) * (t - 0.5) * 0.9 + f(t) * 0.2 + (r() - 0.5) * 0.12);
          let R = H * (0.04 + r() * 0.13);
          shine(x, y, R, near.at(dark ? 0.34 : 0.07), 0.5, near.at(dark ? 0.12 : 0.03), near.at(0));
        })
        stars(620, H * 1.0, 0.9);
        each(9, { i in
          let x = r() * W;
          let y = r() * H;
          let s = u * (0.7 + r() * 1.3);
          let c = dark ? white : near;
          shine(x, y, s * 3.2, c.at(0.6), 0.25, acc.at(0.16), acc.at(0));
          start(); go(x - s * 3.4, y); on(x, y - s * 0.12); on(x + s * 3.4, y); on(x, y + s * 0.12); shut(); fill(c.at(0.85));
          start(); go(x, y - s * 3.4); on(x + s * 0.12, y); on(x, y + s * 3.4); on(x - s * 0.12, y); shut(); fill(c.at(0.85));
        })
    }

    private func drawGalaxy() {
        cover2(0, 0, W, H, dark ? near.to(top, 0.5).at(1) : top.at(1), dark ? near.at(1) : mid.at(1));
        stars(360, H * 1.0, 0.7);
        let cx = W * (0.4 + r() * 0.2);
        let cy = H * (0.45 + r() * 0.1);
        let lean = (r() - 0.5) * 1.3;
        let flat = 0.34 + r() * 0.24;
        let R = H * 0.72;
        shine(cx, cy, H * 0.72, glow.at(0.4), 0.35, mid.to(glow, 0.4).at(0.22), mid.at(0));
        push(cx, cy, lean);
        add(dark);
        each(5200, { i in
          let t = pow(r(), 0.75);
          let arm = floor(r() * 2) * 3.1416;
          let loose = (r() + r() + r() - 1.5) * (0.35 + 0.35 * (1 - t));
          let a = arm + t * 7.2 + loose;
          let x = cos(a) * t * R;
          let y = sin(a) * t * R * flat;
          let s = u * (0.05 + r() * r() * 0.26);
          let c = r() < 0.35 ? (dark ? acc.to(white, 0.4) : near) : (dark ? glow : near).to(acc, r() * 0.7);
          dot(x, y, s, c.at((1 - t * 0.72) * (0.25 + r() * 0.7)));
        })
        each(70, { i in
          let t = 0.15 + r() * 0.75;
          let a = floor(r() * 2) * 3.1416 + t * 7.2 + (r() - 0.5) * 0.3;
          let c = r() < 0.5 ? (dark ? glow : acc) : mid.to(dark ? glow : near, 0.5);
          shine(cos(a) * t * R, sin(a) * t * R * flat, H * (0.04 + r() * 0.07), c.at(0.17), 0.5, c.at(0.06), c.at(0));
        })
        shine(0, 0, H * 0.2, sun.at(1), 0.2, acc.to(glow, 0.3).at(0.55), glow.at(0));
        add(false);
        pop();
    }

    private func drawAgate() {
        cover2(0, 0, W, H, top.at(1), mid.at(1));
        let cx = W * (0.3 + r() * 0.4);
        let cy = H * (0.35 + r() * 0.3);
        let f = waves(2, 0.5);
        let q = waves(4, 0.6);
        let count = 34.0;
        each(count, { i in
          let t = i / count;
          let R = H * 1.35 * pow(1 - t, 1.05) + H * 0.03;
          start();
          each(241, { k in
            let a = k / 240 * 6.2832;
            let round = 0.5 + 0.5 * cos(a);
            let side = 0.5 + 0.5 * sin(a);
            let wob = f(round * 0.5 + t * 0.12) * 0.2 + q(side * 0.4 + t * 0.2) * 0.085;
            let d = R * (1 + wob);
            if (k < 0.5) { go(cx + cos(a) * d * 1.25, cy + sin(a) * d); } else { on(cx + cos(a) * d * 1.25, cy + sin(a) * d); }
          })
          shut();
          let v = 0.5 + 0.5 * sin(i * 1.9 + hash(i, 3) * 2.4);
          let base = v < 0.5 ? near.to(mid, v * 2) : mid.to(glow, (v - 0.5) * 2);
          fill(base.to(acc, hash(i, 7) < 0.16 ? 0.7 : 0.0).at(1));
          line(u * (0.08 + hash(i, 5) * 0.3), acc.to(white, 0.3).at(0.12 + hash(i, 9) * 0.4));
        })
        shine(cx, cy, H * 0.5, white.at(dark ? 0.12 : 0.3), 0.5, white.at(0.04), white.at(0));
        cover2(0, 0, W, H, white.at(0.07), near.at(dark ? 0.35 : 0.05));
    }

    private func drawPaperCut() {
        cover2(0, 0, W * 0.3, H, glow.to(white, dark ? 0.12 : 0.4).at(1), glow.to(acc, 0.5).at(1));
        dot(W * (0.35 + r() * 0.3), H * (0.26 + r() * 0.1), H * 0.1, sun.at(0.9));
        each(8, { i in
          let t = i / 7;
          let f = waves(3, 0.42);
          let y = H * (0.36 + 0.58 * t);
          let c = glow.to(mid, min(1.0, t * 1.7)).to(near, max(0.0, t - 0.5) * 1.7);
          each(9, { s in
            hill(y - H * 0.0028 * (s + 1), H * 0.1, f);
            fill(black.at(dark ? 0.052 : 0.024));
          })
          hill(y, H * 0.1, f);
          fillBlend(0, y - H * 0.1, 0, y + H * 0.24, c.to(white, 0.09).at(1), c.to(near, 0.2).at(1));
          crest(y, H * 0.1, f);
          line(u * 0.1, white.at(0.2));
        })
    }

    private func drawLowPoly() {
        let f = waves(3, 0.55);
        let q = waves(3, 0.55);
        let size = H / 9.5;
        let cols = floor(W / size) + 3;
        let rows = floor(H / size) + 3;
        each(rows, { j in each(cols, { i in each(2, { half in
          let flip = hash(i * 3 + 1, j) < 0.5;
          let ax = (i - 1 + 0.72 * hash(i, j)) * size;
          let ay = (j - 1 + 0.72 * hash(j + 40, i)) * size;
          let bx = (i + 0.72 * hash(i + 1, j)) * size;
          let by = (j - 1 + 0.72 * hash(j + 40, i + 1)) * size;
          let cx = (i + 0.72 * hash(i + 1, j + 1)) * size;
          let cy = (j + 0.72 * hash(j + 41, i + 1)) * size;
          let dx = (i - 1 + 0.72 * hash(i, j + 1)) * size;
          let dy = (j + 0.72 * hash(j + 41, i)) * size;
          let one = half < 0.5;
          let own = flip || one;
          let p1x = own ? ax : bx;
          let p1y = own ? ay : by;
          let p2x = one ? bx : cx;
          let p2y = one ? by : cy;
          let last = flip && one;
          let p3x = last ? cx : dx;
          let p3y = last ? cy : dy;
          let mx = (p1x + p2x + p3x) / 3;
          let my = (p1y + p2y + p3y) / 3;
          let wave = my / H * 2.6 + f(mx / W) * 1.5 + q(my / H * 0.7) * 1.2;
          let lit = 0.5 + 0.5 * sin(wave + 0.6);
          let v = min(1.0, max(0.0, lit + (hash(i * 7 + half, j * 5) - 0.5) * 0.24));
          let low = (dark ? near : mid).to(mid.to(glow, dark ? 0.0 : 0.3), v / 0.45);
          let high = mid.to(glow, (v - 0.45) / 0.55).to(acc, max(0.0, v - 0.78) * 1.8);
          let c = v < 0.45 ? low : high;
          start(); go(p1x, p1y); on(p2x, p2y); on(p3x, p3y); shut();
          fill(c.at(1));
          line(u * 0.06, c.to(white, 0.12).at(0.9));
        }) }) })
    }

    private func drawBokeh() {
        cover3(0, 0, W * 0.4, H, top.at(1), 0.6, mid.at(1), (dark ? near : mid.to(glow, 0.5)).at(1));
        shine(W * (0.3 + r() * 0.4), H * 0.62, H * 0.95, glow.at(0.42), 0.4, glow.at(0.16), glow.at(0));
        let f = waves(2, 0.5);
        each(95, { i in
          let t = i / 95;
          let x = r() * W;
          let y = H * (0.55 + f(x / W) * 0.18 + (r() + r() - 1) * 0.42);
          let R = H * (0.018 + r() * r() * 0.085) * (0.6 + t);
          let c = r() < 0.5 ? glow : (r() < 0.5 ? acc : glow.to(acc, 0.5).to(white, 0.3));
          let a = 0.08 + r() * 0.24;
          dot(x, y, R, c.at(a));
          shine(x, y, R, c.at(0), 0.8, c.at(a * 0.22), c.to(white, 0.3).at(a * 0.9));
          ring(x, y, R, u * 0.12, c.to(white, 0.5).at(a * 1.1));
        })
    }

    private func drawCircuit() {
        cover2(0, 0, W, H, top.at(1), (dark ? near : mid).at(1));
        shine(W * (0.3 + r() * 0.4), H * (0.3 + r() * 0.4), H * 0.9, glow.at(0.24), 0.5, glow.at(0.08), glow.at(0));
        let gap = H / 40;
        let base = dark ? mid.to(glow, 0.35) : mid.to(near, 0.35);
        each(190, { i in
          var x = floor(r() * W / gap) * gap;
          var y = floor(r() * H / gap) * gap;
          var way = floor(r() * 4) * 2;
          let hot = r() < 0.17;
          let c = hot ? glow.to(acc, r() * 0.7).at(0.95) : base.at(0.5);
          let wide = u * (hot ? 0.3 : 0.22);
          let x0 = x;
          let y0 = y;
          start();
          go(x, y);
          let steps = 3.0 + floor(r() * 5);
          each(steps, { s in
            let far = gap * (1 + floor(r() * 5));
            let a = way * 0.785398;
            let long = mod(way, 2) > 0.5 ? 1.41421 : 1.0;
            x += cos(a) * far * long;
            y += sin(a) * far * long;
            on(x, y);
            way = mod(way + (r() < 0.5 ? 1 : 7), 8);
          })
          line(wide, c);
          dot(x0, y0, gap * 0.24, c);
          dot(x0, y0, gap * 0.1, near.at(1));
          if (hot) { shine(x, y, gap * 1.6, acc.at(0.6), 0.3, glow.at(0.22), glow.at(0)); }
          dot(x, y, gap * (hot ? 0.3 : 0.2), c);
        })
        each(5, { i in
          let w = gap * (3 + floor(r() * 4));
          let h = gap * (3 + floor(r() * 3));
          let x = floor(r() * (W - w) / gap) * gap;
          let y = floor(r() * (H - h) / gap) * gap;
          let pins = floor(w / gap * 2);
          each(pins, { k in box(x + (k + 0.3) * gap * 0.5, y - gap * 0.4, gap * 0.2, h + gap * 0.8, 0, base.to(acc, 0.3).at(0.9)); })
          box(x, y, w, h, gap * 0.3, near.to(mid, 0.3).at(1));
          outline(x, y, w, h, gap * 0.3, u * 0.12, glow.at(0.55));
          dot(x + gap * 0.55, y + gap * 0.55, gap * 0.16, glow.at(0.9));
        })
    }

    private func drawNeonGrid() {
        cover3(0, 0, 0, H * 0.62, (dark ? near.to(top, 0.6) : top).at(1), 0.6, mid.at(1), mid.to(glow, 0.55).at(1));
        if (dark) { stars(190, H * 0.45, 0.8); }
        let line0 = H * 0.62;
        let sx = W * 0.5;
        let R = H * 0.24;
        shine(sx, line0 - R * 0.62, R * 2.6, glow.at(0.6), 0.4, glow.at(0.2), glow.at(0));
        push(0, 0, 0);
        start(); go(0, 0); on(W, 0); on(W, line0); on(0, line0); shut(); clip();
        start(); circle(sx, line0 - R * 0.62, R);
        fillBlend(0, line0 - R * 1.6, 0, line0 + R * 0.1, sun.at(1), glow.at(1));
        push(0, 0, 0);
        start(); circle(sx, line0 - R * 0.62, R * 1.01); clip();
        each(7, { i in
          let t = i / 7;
          box(sx - R * 1.1, line0 - R * 0.86 + R * 0.92 * t, R * 2.2, R * (0.02 + 0.085 * t), 0, mid.to(glow, 0.3 + t * 0.2).at(1));
        })
        pop();
        pop();
        each(2, { i in
          let f = waves(6, 0.6);
          start();
          go(0, line0);
          each(201, { k in
            let x = k / 200;
            let away = abs(x - 0.5) * 2;
            on(W * x, line0 - H * (0.02 + abs(f(x + i)) * 0.26) * pow(away, 0.8) * (1 - i * 0.45));
          })
          on(W, line0);
          shut();
          fill(mid.to(near, 0.4 + i * 0.4).at(1));
          line(u * 0.12, glow.at(0.7));
        })
        start(); go(0, line0); on(W, line0); on(W, H); on(0, H); shut();
        fillBlend(0, line0, 0, H, near.to(mid, 0.5).at(1), near.at(1));
        let c = glow.to(acc, 0.3);
        each(53, { i in
          let k = i - 26;
          start(); go(sx + k * W * 0.022, line0); on(sx + k * W * 0.19, H);
          line(u * 0.55, c.at(0.09)); line(u * 0.14, c.at(0.75));
        })
        each(18, { i in
          let t = (i + 0.4) / 18;
          let y = line0 + (H - line0) * pow(t, 2.3);
          start(); go(0, y); on(W, y);
          line(u * (0.25 + 0.7 * t), c.at(0.1)); line(u * (0.07 + 0.16 * t), c.at(0.35 + 0.5 * t));
        })
        shine(sx, line0, H * 0.5, acc.at(0.3), 0.3, glow.at(0.14), glow.at(0));
    }

    private func drawWarp() {
        cover2(0, 0, W, H, (dark ? near.to(top, 0.5) : top).at(1), (dark ? near : mid).at(1));
        let cx = W * (0.42 + r() * 0.16);
        let cy = H * (0.42 + r() * 0.16);
        shine(cx, cy, H * 0.95, glow.at(0.55), 0.3, mid.to(glow, 0.5).at(0.32), mid.at(0));
        add(dark);
        each(1150, { i in
          let a = r() * 6.2832;
          let near0 = pow(r(), 0.6);
          let from = H * (0.04 + near0 * 1.1);
          let long = from * (0.08 + r() * 0.34);
          let tone = r() < 0.4 ? (dark ? white : near) : (r() < 0.6 ? (dark ? glow : near).to(acc, 0.5) : acc);
          let thick = u * (0.03 + near0 * 0.2 * r());
          let x0 = cx + cos(a) * from;
          let y0 = cy + sin(a) * from;
          let x1 = cx + cos(a) * (from + long);
          let y1 = cy + sin(a) * (from + long);
          let nx = -sin(a) * thick;
          let ny = cos(a) * thick;
          start(); go(x0, y0); on(x1 + nx, y1 + ny); on(x1 - nx, y1 - ny); shut();
          fillBlend(x0, y0, x1, y1, tone.at(0), tone.at(0.25 + r() * 0.75));
        })
        add(false);
        shine(cx, cy, H * 0.16, sun.at(0.95), 0.25, acc.at(0.4), glow.at(0));
    }

    private func drawMesh() {
        cover2(0, 0, W, H, top.to(mid, 0.4).at(1), mid.at(1));
        each(13, { i in
          let x = W * (r() * 1.2 - 0.1);
          let y = H * (r() * 1.2 - 0.1);
          let R = H * (0.45 + r() * 0.6);
          let k = mod(i, 5);
          let c = k < 0.5 ? glow : (k < 1.5 ? near : (k < 2.5 ? acc : (k < 3.5 ? mid : glow.to(mid, 0.5))));
          let a = (k > 0.5 && k < 1.5) ? (dark ? 0.75 : 0.2) : 0.75;
          shine(x, y, R * 1.25, c.at(a), 0.42, c.at(a * 0.36), c.at(0));
          shine(x, y, R * 0.8, c.at(a * 0.3), 0.5, c.at(a * 0.1), c.at(0));
        })
    }

    private func drawSignal() {
        let back = dark ? near.to(top, 0.5) : top.to(mid, 0.2);
        cover2(0, 0, 0, H, back.at(1), back.at(1));
        let rows = 58.0;
        each(rows, { j in
          let t = j / rows;
          let f = waves(6, 0.72);
          let peak = 0.36 + r() * 0.28;
          let y = H * (0.2 + 0.68 * t);
          start();
          each(301, { k in
            let x = k / 300;
            let d = (x - peak) / 0.15;
            let m = (x - 0.5) / 0.24;
            let tall = exp(-d * d) * 0.7 + exp(-m * m) * 0.55;
            let v = y - H * (abs(f(x * 2.2)) * 0.15 * tall + 0.0022 * f(x * 9));
            if (k < 0.5) { go(W * x, v); } else { on(W * x, v); }
          })
          fillDown(y + H * 0.05, back.at(1));
          line(u * 0.2, (dark ? glow : near).to(acc, dark ? t : 1 - t).to(white, dark ? 0.12 : 0.0).at(0.95));
        })
    }

    private func drawEclipse() {
        cover2(0, 0, 0, H, (dark ? near : top).at(1), (dark ? near.to(mid, 0.5) : mid).at(1));
        stars(dark ? 420 : 40, H * 1.0, 0.85);
        let x = W * (0.36 + r() * 0.28);
        let y = H * 0.44;
        let R = H * 0.2;
        shine(x, y, R * 4.4, glow.at(0.7), 0.3, glow.at(0.24), glow.at(0));
        shine(x, y, R * 2.1, acc.at(0.95), 0.52, acc.to(glow, 0.4).at(0.6), glow.at(0));
        let f = waves(6, 0.75);
        each(420, { i in
          let a = i / 420 * 6.2832;
          let long = R * (1.25 + 1.15 * pow(abs(f(i / 420 * 2)), 0.8) + r() * 0.3);
          start(); go(x + cos(a - 0.012) * R * 0.98, y + sin(a - 0.012) * R * 0.98);
          on(x + cos(a) * long, y + sin(a) * long);
          on(x + cos(a + 0.012) * R * 0.98, y + sin(a + 0.012) * R * 0.98); shut();
          fillBlend(x + cos(a) * R, y + sin(a) * R, x + cos(a) * long, y + sin(a) * long, acc.to(white, 0.5).at(0.42), glow.at(0));
        })
        dot(x, y, R * 1.012, sun.at(1));
        dot(x, y, R, near.at(1));
        let b = -0.9 + r() * 0.5;
        let bx = x + cos(b) * R;
        let by = y + sin(b) * R;
        shine(bx, by, R * 0.85, white.at(1), 0.14, acc.to(white, 0.5).at(0.55), glow.at(0));
        each(3, { i in
          let f2 = waves(6, 0.6);
          hill(H * (0.84 + i * 0.055), H * 0.05, sharp(f2, 1.5));
          fill(mid.to(near, 0.5 + i * 0.25).at(1));
        })
    }

    private func drawSnowfall() {
        sky(0.85);
        if (dark) { stars(150, H * 0.5, 0.8); }
        let mx = W * (0.2 + r() * 0.6);
        shine(mx, H * 0.26, H * 0.6, acc.at(0.5), 0.3, acc.at(0.16), acc.at(0));
        dot(mx, H * 0.26, H * 0.06, sun.at(0.95));
        let snow = white.to(glow, dark ? 0.2 : 0.04);
        each(5, { i in
          let t = i / 4;
          let f = waves(3, 0.45);
          let y = H * (0.58 + 0.33 * t);
          let c = mid.to(snow, 0.25 + t * 0.62);
          each(floor(26 - t * 14), { k in
            let x = r();
            let high = H * (0.06 + 0.1 * t) * (0.7 + r() * 0.6);
            let foot = y + f(x) * H * 0.07 + H * 0.01;
            let px = x * W;
            each(4, { s in
              let q = 1 - s / 4;
              let ty = foot - high * (0.1 + s * 0.22);
              let w = high * 0.27 * (0.35 + q * 0.65);
              start(); go(px - w, ty); on(px, ty - high * 0.36); on(px + w, ty); shut();
              fill(mid.to(near, 0.4 + t * 0.4).at(1));
              start(); go(px - w * 0.62, ty - high * 0.137); on(px, ty - high * 0.36); on(px + w * 0.5, ty - high * 0.18); on(px + w * 0.12, ty - high * 0.14); on(px - w * 0.2, ty - high * 0.19); shut();
              fill(snow.at(0.92));
            })
          })
          hill(y, H * 0.07, f);
          fillBlend(0, y - H * 0.07, W * 0.2, y + H * 0.22, c.at(1), c.to(mid, 0.5).at(1));
        })
        each(420, { i in
          let s = u * (0.08 + r() * r() * 0.55);
          dot(r() * W, r() * H, s, white.at(0.25 + r() * 0.65));
        })
    }

    private func drawRinged() {
        cover2(0, 0, W * 0.5, H, (dark ? near.to(top, 0.4) : top).at(1), (dark ? near : mid).at(1));
        stars(dark ? 460 : 50, H * 1.0, 0.9);
        let cx = W * (0.42 + r() * 0.16);
        let cy = H * 0.5;
        let R = H * (0.2 + r() * 0.05);
        let lean = -0.42 + r() * 0.24;
        shine(cx, cy, R * 3.4, glow.at(0.3), 0.4, glow.at(0.1), glow.at(0));
        push(cx, cy, lean);
        each(2, { side in
          if (side > 0.5) {
            start(); circle(0, 0, R);
            fillShine(-R * 0.45, -R * 0.4, R * 1.75, glow.to(white, 0.5).at(1), 0.45, mid.to(glow, 0.7).at(1), near.at(1));
            push(0, 0, 0);
            start(); circle(0, 0, R); clip();
            each(12, { k in
              let y = R * (-0.92 + k * 0.16 + r() * 0.05);
              let hgh = R * (0.02 + r() * 0.07);
              oval(0, y, R * 1.05, hgh, 0, (r() < 0.5 ? acc : near).at(0.08 + r() * 0.12));
            })
            oval(R * 0.2, R * 0.24, R * 1.5, R * 0.2, 0, near.at(0.35));
            pop();
          }
          each(44, { k in
            let q = k / 44;
            let d = R * (1.28 + q * 1.02);
            let gap = (q > 0.56 && q < 0.63) ? 0.0 : 1.0;
            let v = 0.5 + 0.5 * sin(q * 31 + hash(k, 2) * 3);
            start();
            each(61, { s in
              let a = (side < 0.5 ? 3.14159 : 0.0) + s / 60 * 3.14159;
              if (s < 0.5) { go(cos(a) * d, sin(a) * d * 0.27); } else { on(cos(a) * d, sin(a) * d * 0.27); }
            })
            line(R * 0.026, glow.to(acc, v).to(white, 0.2 * v).at(gap * (0.25 + 0.6 * v)));
          })
        })
        pop();
        dot(W * (0.12 + r() * 0.1), H * (0.2 + r() * 0.12), H * 0.018, acc.to(white, 0.4).at(1));
        dot(W * (0.8 + r() * 0.1), H * (0.72 + r() * 0.12), H * 0.03, mid.to(glow, 0.6).at(1));
    }

    private func drawTiles() {
        cover2(0, 0, W, H, top.at(1), mid.at(1));
        let size = H / 7;
        let cols = floor(W / size) + 2;
        each(8, { j in each(cols, { i in
          let x = i * size;
          let y = j * size;
          let pick = r();
          let c = pick < 0.24 ? glow : (pick < 0.44 ? acc : (pick < 0.7 ? mid : (pick < 0.88 ? near : glow.to(mid, 0.5))));
          let p2 = r();
          let d = p2 < 0.3 ? near : (p2 < 0.55 ? mid.to(glow, 0.25) : (p2 < 0.8 ? top : mid));
          let kind = floor(r() * 6);
          let spin = floor(r() * 4);
          box(x - 0.5, y - 0.5, size + 1, size + 1, 0, d.at(1));
          push(x + size / 2, y + size / 2, spin * 1.570796);
          let h = size / 2;
          if (kind < 0.5) { start(); go(-h, -h); arc(-h, -h, size, 0, 1.570796); shut(); fill(c.at(1)); }
          else if (kind < 1.5) { dot(0, 0, h * 0.72, c.at(1)); dot(0, 0, h * 0.3, d.at(1)); }
          else if (kind < 2.5) { start(); go(-h, -h); on(h, -h); on(-h, h); shut(); fill(c.at(1)); }
          else if (kind < 3.5) { start(); arc(0, -h, h, 0, 3.14159); shut(); fill(c.at(1)); start(); arc(0, 0, h, 0, 3.14159); shut(); fill(c.to(d, 0.45).at(1)); }
          else if (kind < 4.5) { each(4, { k in start(); arc(-h, -h, size * (0.95 - k * 0.24), 0, 1.570796); on(-h, -h); shut(); fill(mod(k, 2) < 0.5 ? c.at(1) : d.at(1)); }) }
          else { each(4, { k in box(-h, -h + (k + 0.25) * size / 4, size, size / 8, 0, c.at(1)); }) }
          pop();
        }) })
        cover2(0, 0, W, H, white.at(0.05), near.at(dark ? 0.4 : 0.08));
    }

    private func drawBloom() {
        cover3(0, 0, W, H, (dark ? near.to(top, 0.6) : top).at(1), 0.55, (dark ? top.to(mid, 0.5) : mid.to(top, 0.5)).at(1), (dark ? near : mid).at(1));
        let cx = W * (0.44 + r() * 0.12);
        let cy = H * 0.54;
        let a0 = r() * 6.283;
        shine(cx, cy, H * 0.95, glow.at(0.5), 0.4, glow.at(0.17), glow.at(0));
        each(4, { l in
          let t = l / 3;
          let count = 15 - l * 2;
          let long = H * (0.56 - 0.13 * l);
          let c0 = mid.to(glow, 0.35 + t * 0.6);
          let c1 = glow.to(acc, 0.25 + t * 0.7);
          each(count, { i in
            push(cx, cy, a0 + l * 0.33 + i / count * 6.2832 + (hash(i, l) - 0.5) * 0.12);
            let L = long * (0.86 + hash(i + 9, l) * 0.24);
            let w = L * 0.24;
            start(); go(0, 0); curve(L * 0.32, -w * 1.25, L * 0.8, -w * 0.72); curve(L * 1.04, -w * 0.4, L, 0); curve(L * 1.04, w * 0.55, L * 0.78, w * 0.8); curve(L * 0.3, w * 1.05, 0, 0); shut();
            fillBlend(0, -w, L, w, c0.to(near, dark ? 0.35 : 0.12).at(0.93), c1.at(0.93));
            line(u * 0.13, white.at(0.3));
            start(); go(0, 0); curve(L * 0.45, -w * 0.12, L * 0.95, 0);
            line(u * 0.1, white.at(0.13));
            pop();
          })
        })
        shine(cx, cy, H * 0.13, sun.at(1), 0.35, acc.at(0.55), acc.at(0));
    }

    private func drawFireworks() {
        sky(0.95);
        if (dark) { stars(140, H * 0.6, 0.6); }
        each(7, { b in
          let x = W * (0.1 + 0.8 * (b + r()) / 7);
          let y = H * (0.14 + r() * 0.38);
          let R = H * (0.13 + r() * 0.2);
          let c = mod(b, 3) < 0.5 ? (dark ? glow : near) : (mod(b, 3) < 1.5 ? acc : (dark ? glow.to(white, 0.45) : near.to(acc, 0.5)));
          shine(x, y, R * 1.7, c.at(0.32), 0.4, c.at(0.1), c.at(0));
          start(); go(x + R * 0.1, H * 0.86); curve(x - R * 0.05, H * 0.6, x, y); line(u * 0.1, c.at(0.22));
          let arms = 44.0 + floor(r() * 30);
          each(arms, { i in
            let a = i / arms * 6.2832 + r() * 0.1;
            let far = R * (0.72 + r() * 0.32);
            let steps = 17.0;
            each(steps, { k in
              let t = (k + 1) / steps;
              let px = x + cos(a) * far * t;
              let py = y + sin(a) * far * t + R * 0.26 * t * t;
              dot(px, py, u * (0.09 + 0.17 * t), c.to(white, dark ? 0.55 - t * 0.35 : 0.0).at((0.14 + 0.86 * t * t) * (0.6 + 0.4 * r())));
            })
          })
          dot(x, y, u * 0.5, white.at(0.9));
        })
        each(3, { i in
          let t = i / 2;
          var x = -r() * H * 0.05;
          let c = mid.to(near, 0.45 + t * 0.55);
          start(); go(-10, H); on(-10, H * 0.9);
          while (x < W) {
            let wide = H * (0.03 + r() * 0.05);
            let y = H * (0.9 + t * 0.035 - r() * r() * 0.13);
            on(x, y); on(x + wide, y);
            x += wide;
          }
          on(W + 10, H); shut();
          fill(c.at(1));
        })
    }

    private func drawFlow() {
        cover3(0, 0, W, H, (dark ? near.to(top, 0.7) : top).at(1), 0.5, (dark ? top : top.to(mid, 0.5)).at(1), (dark ? near : mid).at(1));
        let f = waves(2, 0.5);
        let q = waves(2, 0.5);
        let z = waves(2, 0.5);
        each(1500, { i in
          var x = r() * 1.3 - 0.15;
          var y = r() * 1.3 - 0.15;
          let v = 0.5 + 0.5 * z(x * 0.5 + y * 0.35);
          let c = (v < 0.5 ? mid.to(dark ? glow : near, v * 2) : (dark ? glow : near).to(acc, (v - 0.5) * 2)).to(white, r() * 0.12);
          let wide = u * (0.08 + r() * r() * 0.55);
          let steps = 26.0 + floor(r() * 40);
          start();
          go(x * W, y * H);
          each(steps, { k in
            let a = (f(x * 0.55) + q(y * 0.6) + 0.5 * f(y * 0.4 + x * 0.3)) * 2.1;
            x += cos(a) * 0.0052 * H / W * 1.6;
            y += sin(a) * 0.0052 * 1.6;
            on(x * W, y * H);
          })
          line(wide, c.at(0.2 + r() * 0.6));
        })
    }
}
