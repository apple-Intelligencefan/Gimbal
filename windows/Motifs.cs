// Made by wallpaper-design/port.py out of motifs.js. Do not change it here.
namespace Gimbal {
    sealed partial class Sketch {
        public static readonly string[] Motifs = { "Ridges", "Dunes", "Ocean", "Aurora", "Moonrise", "Orbit", "Launch", "Dot Matrix", "Silk", "Glass", "City", "Forest", "Nebula", "Galaxy", "Agate", "Paper Cut", "Low Poly", "Bokeh", "Circuit", "Neon Grid", "Warp", "Mesh", "Signal", "Eclipse", "Snowfall", "Ringed", "Tiles", "Bloom", "Fireworks", "Flow" };

        public void Draw(string motif) {
            switch (motif) {
                case "Ridges": drawRidges(); break;
                case "Dunes": drawDunes(); break;
                case "Ocean": drawOcean(); break;
                case "Aurora": drawAurora(); break;
                case "Moonrise": drawMoonrise(); break;
                case "Orbit": drawOrbit(); break;
                case "Launch": drawLaunch(); break;
                case "Dot Matrix": drawDotMatrix(); break;
                case "Silk": drawSilk(); break;
                case "Glass": drawGlass(); break;
                case "City": drawCity(); break;
                case "Forest": drawForest(); break;
                case "Nebula": drawNebula(); break;
                case "Galaxy": drawGalaxy(); break;
                case "Agate": drawAgate(); break;
                case "Paper Cut": drawPaperCut(); break;
                case "Low Poly": drawLowPoly(); break;
                case "Bokeh": drawBokeh(); break;
                case "Circuit": drawCircuit(); break;
                case "Neon Grid": drawNeonGrid(); break;
                case "Warp": drawWarp(); break;
                case "Mesh": drawMesh(); break;
                case "Signal": drawSignal(); break;
                case "Eclipse": drawEclipse(); break;
                case "Snowfall": drawSnowfall(); break;
                case "Ringed": drawRinged(); break;
                case "Tiles": drawTiles(); break;
                case "Bloom": drawBloom(); break;
                case "Fireworks": drawFireworks(); break;
                case "Flow": drawFlow(); break;
            }
        }

        void drawRidges() {
            sky(0.66);
            if (dark) { stars(150, H * 0.5, 0.8); }
            var sx = W * (0.25 + r() * 0.5);
            var sy = H * (0.46 + r() * 0.1);
            shine(sx, sy, H * 0.7, glow.at(0.75), 0.25, glow.at(0.32), glow.at(0));
            dot(sx, sy, H * 0.032, sun.at(0.97));
            each(7, i => {
              var t = i / 6;
              var f = sharp(waves(7, 0.62), 1.5);
              var y = H * (0.55 + 0.4 * t);
              hill(y, H * (0.10 - 0.03 * t), f);
              fillBlend(0, y - H * 0.12, 0, y + H * 0.25, mid.to(glow, 0.62).to(near, pow(t, 0.8)).at(1), mid.to(glow, 0.8).to(near, pow(t, 0.9) * 0.94).at(1));
            });
        }

        void drawDunes() {
            sky(0.55);
            shine(W * (0.2 + r() * 0.6), H * 0.4, H * 0.8, glow.at(0.6), 0.5, glow.at(0.3), glow.at(0));
            if (dark) { stars(110, H * 0.4, 0.7); }
            each(6, i => {
              var t = i / 5;
              var f = waves(2, 0.35);
              var y = H * (0.48 + 0.46 * t);
              var size = H * (0.07 + 0.05 * t);
              hill(y, size, f);
              fillShineLine(0, y - H * 0.1, W * 0.25, y + H * 0.32, glow.to(acc, 0.35).to(near, t * 0.55).at(1), 0.32, mid.to(near, 0.25 + t * 0.45).at(1), mid.to(near, 0.5 + t * 0.5).at(1));
              crest(y, size, f);
              line(u * 0.18, acc.to(white, 0.3).at(0.5 - 0.05 * i));
            });
        }

        void drawOcean() {
            var far = H * (0.42 + r() * 0.1);
            sky(far / H);
            if (dark) { stars(130, far * 0.8, 0.8); }
            var sx = W * (0.3 + r() * 0.4);
            shine(sx, far, H * 0.62, glow.at(0.85), 0.3, glow.at(0.3), glow.at(0));
            dot(sx, far - H * 0.012, H * 0.06, sun.at(1));
            start(); go(0, far); on(W, far); on(W, H); on(0, H); shut();
            fillShineLine(0, far, 0, H, mid.to(glow, 0.45).at(1), 0.3, mid.to(near, 0.35).at(1), near.at(1));
            var lit0 = dark ? acc.to(white, 0.45) : white;
            each(1300, i => {
              var t = pow(r(), 1.6);
              var y = far + t * (H - far);
              var away = (r() + r() + r() - 1.5) * W * (0.03 + t * 0.22);
              var beside = away / (W * (0.03 + t * 0.12));
              var lit = exp(-beside * beside);
              var inPath = r() < 0.55;
              var x = inPath ? sx + away : r() * W;
              var alpha = inPath ? 0.10 + 0.5 * lit * r() : 0.05 * r();
              var wide = W * (0.02 + t * 0.16) * 0.16 * (0.4 + r());
              oval(x, y, wide, u * (0.03 + t * 0.16), 0, lit0.at(alpha));
            });
        }

        void drawAurora() {
            cover3(0, 0, 0, H, top.at(1), 0.75, top.to(mid, 0.8).at(1), mid.to(glow, 0.3).at(1));
            if (dark) { stars(220, H * 0.8, 0.85); }
            each(3, b => {
              var f = waves(4, 0.5);
              var c = b < 0.5 ? glow : (b < 1.5 ? glow.to(acc, 0.6) : glow.to(mid, 0.3));
              var ground = H * (0.40 + b * 0.13);
              each(420, i => {
                var x = i / 420;
                var wave = f(x);
                var y = ground + wave * H * 0.14;
                var high = H * (0.30 + 0.16 * sin(x * 21 + b * 2) + 0.08 * sin(x * 57 + b));
                var beam = 0.45 + 0.55 * abs(sin(x * 33 + b * 1.7 + wave * 3));
                var alpha = (dark ? 0.5 : 0.3) * beam;
                var left = floor(W * x);
                var right = floor(W * (i + 1) / 420);
                start(); go(left, y - high); on(right, y - high); on(right, y); on(left, y); shut();
                fillShineLine(0, y - high, 0, y, c.at(0), 0.75, c.at(alpha * 0.5), c.to(white, 0.25).at(alpha));
              });
            });
            var low = dark ? near : mid;
            each(3, i => {
              hill(H * (0.80 + i * 0.07), H * 0.07, sharp(waves(8, 0.62), 1.6));
              fill(low.to(mid, 0.35).to(near, 0.3 + i * 0.35).at(1));
            });
        }

        void drawMoonrise() {
            sky(0.8);
            if (dark) { stars(260, H * 0.75, 0.9); }
            var x = W * (0.3 + r() * 0.4);
            var y = H * (0.30 + r() * 0.14);
            var R = H * (0.11 + r() * 0.05);
            var halo = dark ? acc : glow;
            shine(x, y, R * 4.6, halo.at(0.5), 0.25, halo.at(0.22), halo.at(0));
            push(0, 0, 0);
            circle(x, y, R);
            fillShine(x - R * 0.35, y - R * 0.4, R * 1.9, acc.to(white, 0.8).at(1), 0.6, acc.to(white, 0.35).at(1), acc.to(mid, 0.5).at(1));
            clip();
            each(22, i => {
              var a = r() * 6.2832;
              var away = sqrt(r()) * R * 0.9;
              dot(x + cos(a) * away, y + sin(a) * away, R * (0.04 + r() * r() * 0.24), acc.to(mid, 0.55).at(0.16));
            });
            pop();
            each(5, i => {
              var t = i / 4;
              var yy = H * (0.70 + 0.24 * t);
              hill(yy, H * 0.07, sharp(waves(6, 0.55), 1.3));
              fillBlend(0, yy - H * 0.08, 0, yy + H * 0.2, mid.to(glow, 0.3).to(near, t).at(1), mid.to(glow, 0.5).to(near, t * 0.9).at(1));
            });
        }

        void drawOrbit() {
            cover2(0, 0, W * 0.4, H, (dark ? near.to(top, 0.5) : top).at(1), (dark ? near : mid).at(1));
            stars(dark ? 420 : 60, H * 1.0, 0.9);
            var R = H * (1.5 + r() * 0.7);
            var x = W * (0.25 + r() * 0.5);
            var y = H * (0.60 + r() * 0.12) + R;
            each(26, i => {
              var t = i / 26;
              dot(x, y, R * (1.16 - 0.16 * t), glow.to(white, t * 0.35).at(0.012 + 0.17 * pow(t, 3.2)));
            });
            push(0, 0, 0);
            circle(x, y, R);
            fillShine(x, y, R, near.at(1), 0.8, near.to(mid, 0.3).at(1), mid.to(glow, 0.45).at(1));
            clip();
            each(16, i => { ring(x, y, R * (1 - i * 0.0012), R * 0.0022, glow.to(white, 0.25).at(0.75 - i * 0.045)); });
            each(60, i => {
              var a = -1.5708 + (r() - 0.5) * 1.4;
              var away = R * (0.72 + r() * 0.26);
              var c = acc.to(white, 0.3).at(0.04 + r() * 0.10);
              var wide = u * (0.3 + r() * 1.6);
              start(); arc(x, y, away, a, a + 0.02 + r() * 0.12);
              line(wide, c);
            });
            pop();
            dot(W * (0.15 + r() * 0.7), H * (0.18 + r() * 0.2), u * 0.9, acc.to(white, 0.5).at(1));
        }

        void drawLaunch() {
            sky(0.86);
            if (dark) { stars(240, H * 0.8, 0.85); }
            var x0 = W * (0.2 + r() * 0.2);
            var y0 = H * 0.88;
            var x1 = W * (0.72 + r() * 0.2);
            var y1 = H * 0.1;
            var cx = x0 + W * 0.02;
            var cy = H * 0.12;
            shine(x0, y0, H * 0.55, glow.at(0.85), 0.3, glow.at(0.3), glow.at(0));
            each(4, l => {
              var wide = l < 0.5 ? 7.0 : (l < 1.5 ? 3.2 : (l < 2.5 ? 1.3 : 0.5));
              var alpha = l < 0.5 ? 0.035 : (l < 1.5 ? 0.08 : (l < 2.5 ? 0.3 : 1.0));
              var c = l < 1.5 ? glow : (l < 2.5 ? acc.to(glow, 0.4) : (dark ? acc.to(white, 0.6) : white));
              each(220, i => {
                var t = i / 220;
                var n = (i + 1) / 220;
                var a = (1 - t) * (1 - t);
                var b = 2 * (1 - t) * t;
                var a2 = (1 - n) * (1 - n);
                var b2 = 2 * (1 - n) * n;
                start();
                go(a * x0 + b * cx + t * t * x1, a * y0 + b * cy + t * t * y1);
                on(a2 * x0 + b2 * cx + n * n * x1, a2 * y0 + b2 * cy + n * n * y1);
                line(u * wide * (1 - t * 0.72), c.at(min(1.0, alpha * (1.15 - t * 0.85))));
              });
            });
            each(26, i => {
              var side = r() - 0.5;
              var size = H * (0.02 + r() * 0.055);
              shine(x0 + side * W * 0.17, y0 - r() * H * 0.03, size * 1.6, acc.to(white, 0.35).at(0.30), 0.5, acc.to(glow, 0.5).at(0.14), glow.at(0));
            });
            hill(H * 0.90, H * 0.015, waves(5, 0.5));
            fill(near.at(1));
            box(x0 - W * 0.018, H * 0.78, u * 0.7, H * 0.12, 0, near.at(1));
            box(x0 - W * 0.018 - u * 0.6, H * 0.80, u * 1.9, u * 0.4, 0, near.at(1));
        }

        void drawDotMatrix() {
            cover2(0, 0, W, H, top.at(1), (dark ? near : mid).at(1));
            var f = waves(3, 0.6);
            var q = waves(3, 0.6);
            var gap = H / 46;
            var calm = mid.to(glow, dark ? 0.18 : 0.35);
            each(46, j => { each(floor(W / gap) + 1, i => {
              var X = (i + 0.5) * gap / W;
              var Y = (j + 0.5) / 46;
              var phase = Y * 2.2 + f(X) * 0.9 + q(Y * 0.6 + X * 0.3) * 0.7;
              var v = pow(0.5 + 0.5 * sin(phase * 5.3407), 2.6);
              dot(X * W, Y * H, gap * (0.10 + 0.34 * v), calm.to(glow.to(acc, v * 0.7), v).at(0.35 + 0.65 * v));
            }); });
        }

        void drawSilk() {
            cover3(0, 0, W, H, top.at(1), 0.6, mid.at(1), (dark ? near : mid.to(glow, 0.5)).at(1));
            each(3, b => {
              var f = waves(3, 0.45);
              var z = waves(3, 0.45);
              var y = H * (0.25 + b * 0.25);
              var c = b < 0.5 ? glow : (b < 1.5 ? acc : glow.to(mid, 0.4));
              each(150, i => {
                var t = i / 150;
                var bow = sin(t * 3.14159);
                start();
                each(121, k => {
                  var x = k / 120;
                  var spread = z(x * 0.8 + 0.1) * H * 0.26 + H * 0.04;
                  on(W * x, y + f(x) * H * 0.22 + spread * (t - 0.5) * 2);
                });
                line(u * 0.13, c.to(white, 0.25 * bow).at((dark ? 0.22 : 0.3) * pow(max(0.0, bow), 1.5)));
              });
            });
        }

        void drawGlass() {
            cover3(0, 0, W, H, top.to(glow, 0.35).at(1), 0.5, mid.at(1), near.at(1));
            shine(W * (0.2 + r() * 0.6), H * (0.2 + r() * 0.4), H * 0.7, glow.at(0.85), 0.5, glow.at(0.42), glow.at(0));
            shine(W * r(), H * (0.7 + r() * 0.3), H * 0.6, acc.at(0.45), 0.5, acc.at(0.22), acc.at(0));
            each(9, i => {
              var w = H * (0.34 + r() * 0.5);
              var x = W * (0.06 + r() * 0.88);
              var y = H * (0.08 + r() * 0.84);
              var a = (r() - 0.5) * 1.1;
              var h = w * (0.32 + r() * 0.5);
              push(x, y, a);
              pane(w, h, h * 0.32, white.at(dark ? 0.20 : 0.42), glow.at(0.10), near.at(dark ? 0.28 : 0.12), u * 0.16);
              pop();
            });
        }

        void drawCity() {
            sky(0.8);
            if (dark) { stars(170, H * 0.5, 0.8); }
            var sx = W * (0.2 + r() * 0.6);
            var sy = H * (0.4 + r() * 0.12);
            shine(sx, sy, H * 0.75, glow.at(0.7), 0.3, glow.at(0.26), glow.at(0));
            dot(sx, sy, H * 0.07, sun.at(0.95));
            each(4, i => {
              var t = i / 3;
              var ground = mid.to(glow, 0.5 - t * 0.35).to(near, 0.15 + t * 0.8);
              var low = H * (0.72 - 0.05 * t);
              var x = -r() * H * 0.1;
              while (x < W) {
                var wide = H * (0.05 + r() * 0.07) * (0.8 + t * 0.6);
                var high = H * (0.05 + r() * r() * 0.32) * (1.1 - t * 0.2);
                var y = low - high + t * H * 0.12;
                start(); go(x, H); on(x, y); on(x + wide, y); on(x + wide, H); shut();
                fillBlend(0, y, 0, H, ground.at(1), ground.to(glow, 0.3 - t * 0.28).at(1));
                if (r() < 0.22) { start(); go(x + wide * 0.5, y); on(x + wide * 0.5, y - H * (0.02 + r() * 0.05)); line(u * 0.22, ground.at(1)); }
                var cell = H * (0.0085 + t * 0.003);
                var cols = floor(wide / cell / 1.7);
                var rows = floor((H - y) / cell / 2.1);
                each(cols, a => { each(rows, b => {
                  if (r() < 0.05 + t * 0.13) {
                    box(x + cell * (0.7 + a * 1.7), y + cell * (1.0 + b * 2.1), cell * 0.8, cell * 1.05, 0, acc.to(white, 0.25).at(0.3 + r() * 0.6));
                  }
                }); });
                x += wide * (1.0 + r() * 0.14);
              }
            });
            cover2(0, H * 0.72, 0, H * 1.02, near.at(0), near.at(0.92));
        }

        void drawForest() {
            sky(0.75);
            if (dark) { stars(150, H * 0.45, 0.7); }
            var sx = W * (0.25 + r() * 0.5);
            shine(sx, H * 0.36, H * 0.7, glow.at(0.65), 0.3, glow.at(0.25), glow.at(0));
            dot(sx, H * 0.36, H * 0.05, sun.at(0.92));
            each(6, i => {
              var t = i / 5;
              var f = waves(3, 0.5);
              var y = H * (0.5 + 0.42 * t);
              var c = mid.to(glow, 0.55 - 0.4 * t).to(near, pow(t, 0.75));
              hill(y, H * 0.05, f);
              fill(c.at(1));
              var count = floor(105 - t * 68);
              each(count, k => {
                var x = (k + r()) / count;
                var high = H * (0.05 + 0.13 * t) * (0.65 + r() * 0.7);
                var foot = y + f(x) * H * 0.05 + H * 0.012;
                var wide = high * (0.2 + r() * 0.06);
                var px = x * W;
                start();
                go(px, foot - high);
                each(5, s => {
                  var q = (s + 1) / 5;
                  on(px + wide * q, foot - high * (1 - q) * 0.92);
                  on(px + wide * q * 0.55, foot - high * (1 - q) * 0.92 - high * 0.02);
                });
                on(px, foot);
                each(5, s => {
                  var q = (5 - s) / 5;
                  on(px - wide * q * 0.55, foot - high * (1 - q) * 0.92 - high * 0.02);
                  on(px - wide * q, foot - high * (1 - q) * 0.92);
                });
                shut();
                fill(c.at(1));
              });
              cover3(0, y - H * 0.02, 0, y + H * 0.2, glow.at(0), 0.6, mid.to(glow, 0.6).at(0.2 - t * 0.17), mid.to(glow, 0.6).at(0));
            });
        }

        void drawNebula() {
            cover2(0, 0, W, H, dark ? near.to(top, 0.6).at(1) : top.at(1), dark ? near.at(1) : mid.at(1));
            var a0 = r() * 6.283;
            var f = waves(3, 0.6);
            add(dark);
            each(110, i => {
              var t = r();
              var x = W * (0.5 + (t - 0.5) * 1.2);
              var y = H * (0.5 + sin(a0) * (t - 0.5) * 0.9 + f(t) * 0.2 + (r() - 0.5) * 0.34);
              var R = H * (0.07 + r() * r() * 0.4);
              var pick = r();
              var c = pick < 0.45 ? (dark ? glow : acc) : (pick < 0.75 ? mid.to(dark ? glow : acc, 0.35) : (dark ? acc.to(glow, 0.35) : near.to(acc, 0.5)));
              shine(x, y, R, c.at((dark ? 0.16 : 0.2) * (0.4 + r())), 0.45, c.at(0.06), c.at(0));
            });
            add(false);
            each(26, i => {
              var t = r();
              var x = W * t;
              var y = H * (0.5 + sin(a0) * (t - 0.5) * 0.9 + f(t) * 0.2 + (r() - 0.5) * 0.12);
              var R = H * (0.04 + r() * 0.13);
              shine(x, y, R, near.at(dark ? 0.34 : 0.07), 0.5, near.at(dark ? 0.12 : 0.03), near.at(0));
            });
            stars(620, H * 1.0, 0.9);
            each(9, i => {
              var x = r() * W;
              var y = r() * H;
              var s = u * (0.7 + r() * 1.3);
              var c = dark ? white : near;
              shine(x, y, s * 3.2, c.at(0.6), 0.25, acc.at(0.16), acc.at(0));
              start(); go(x - s * 3.4, y); on(x, y - s * 0.12); on(x + s * 3.4, y); on(x, y + s * 0.12); shut(); fill(c.at(0.85));
              start(); go(x, y - s * 3.4); on(x + s * 0.12, y); on(x, y + s * 3.4); on(x - s * 0.12, y); shut(); fill(c.at(0.85));
            });
        }

        void drawGalaxy() {
            cover2(0, 0, W, H, dark ? near.to(top, 0.5).at(1) : top.at(1), dark ? near.at(1) : mid.at(1));
            stars(360, H * 1.0, 0.7);
            var cx = W * (0.4 + r() * 0.2);
            var cy = H * (0.45 + r() * 0.1);
            var lean = (r() - 0.5) * 1.3;
            var flat = 0.34 + r() * 0.24;
            var R = H * 0.72;
            shine(cx, cy, H * 0.72, glow.at(0.4), 0.35, mid.to(glow, 0.4).at(0.22), mid.at(0));
            push(cx, cy, lean);
            add(dark);
            each(5200, i => {
              var t = pow(r(), 0.75);
              var arm = floor(r() * 2) * 3.1416;
              var loose = (r() + r() + r() - 1.5) * (0.35 + 0.35 * (1 - t));
              var a = arm + t * 7.2 + loose;
              var x = cos(a) * t * R;
              var y = sin(a) * t * R * flat;
              var s = u * (0.05 + r() * r() * 0.26);
              var c = r() < 0.35 ? (dark ? acc.to(white, 0.4) : near) : (dark ? glow : near).to(acc, r() * 0.7);
              dot(x, y, s, c.at((1 - t * 0.72) * (0.25 + r() * 0.7)));
            });
            each(70, i => {
              var t = 0.15 + r() * 0.75;
              var a = floor(r() * 2) * 3.1416 + t * 7.2 + (r() - 0.5) * 0.3;
              var c = r() < 0.5 ? (dark ? glow : acc) : mid.to(dark ? glow : near, 0.5);
              shine(cos(a) * t * R, sin(a) * t * R * flat, H * (0.04 + r() * 0.07), c.at(0.17), 0.5, c.at(0.06), c.at(0));
            });
            shine(0, 0, H * 0.2, sun.at(1), 0.2, acc.to(glow, 0.3).at(0.55), glow.at(0));
            add(false);
            pop();
        }

        void drawAgate() {
            cover2(0, 0, W, H, top.at(1), mid.at(1));
            var cx = W * (0.3 + r() * 0.4);
            var cy = H * (0.35 + r() * 0.3);
            var f = waves(2, 0.5);
            var q = waves(4, 0.6);
            var count = 34.0;
            each(count, i => {
              var t = i / count;
              var R = H * 1.35 * pow(1 - t, 1.05) + H * 0.03;
              start();
              each(241, k => {
                var a = k / 240 * 6.2832;
                var round = 0.5 + 0.5 * cos(a);
                var side = 0.5 + 0.5 * sin(a);
                var wob = f(round * 0.5 + t * 0.12) * 0.2 + q(side * 0.4 + t * 0.2) * 0.085;
                var d = R * (1 + wob);
                if (k < 0.5) { go(cx + cos(a) * d * 1.25, cy + sin(a) * d); } else { on(cx + cos(a) * d * 1.25, cy + sin(a) * d); }
              });
              shut();
              var v = 0.5 + 0.5 * sin(i * 1.9 + hash(i, 3) * 2.4);
              var ground = v < 0.5 ? near.to(mid, v * 2) : mid.to(glow, (v - 0.5) * 2);
              fill(ground.to(acc, hash(i, 7) < 0.16 ? 0.7 : 0.0).at(1));
              line(u * (0.08 + hash(i, 5) * 0.3), acc.to(white, 0.3).at(0.12 + hash(i, 9) * 0.4));
            });
            shine(cx, cy, H * 0.5, white.at(dark ? 0.12 : 0.3), 0.5, white.at(0.04), white.at(0));
            cover2(0, 0, W, H, white.at(0.07), near.at(dark ? 0.35 : 0.05));
        }

        void drawPaperCut() {
            cover2(0, 0, W * 0.3, H, glow.to(white, dark ? 0.12 : 0.4).at(1), glow.to(acc, 0.5).at(1));
            dot(W * (0.35 + r() * 0.3), H * (0.26 + r() * 0.1), H * 0.1, sun.at(0.9));
            each(8, i => {
              var t = i / 7;
              var f = waves(3, 0.42);
              var y = H * (0.36 + 0.58 * t);
              var c = glow.to(mid, min(1.0, t * 1.7)).to(near, max(0.0, t - 0.5) * 1.7);
              each(9, s => {
                hill(y - H * 0.0028 * (s + 1), H * 0.1, f);
                fill(black.at(dark ? 0.052 : 0.024));
              });
              hill(y, H * 0.1, f);
              fillBlend(0, y - H * 0.1, 0, y + H * 0.24, c.to(white, 0.09).at(1), c.to(near, 0.2).at(1));
              crest(y, H * 0.1, f);
              line(u * 0.1, white.at(0.2));
            });
        }

        void drawLowPoly() {
            var f = waves(3, 0.55);
            var q = waves(3, 0.55);
            var size = H / 9.5;
            var cols = floor(W / size) + 3;
            var rows = floor(H / size) + 3;
            each(rows, j => { each(cols, i => { each(2, half => {
              var flip = hash(i * 3 + 1, j) < 0.5;
              var ax = (i - 1 + 0.72 * hash(i, j)) * size;
              var ay = (j - 1 + 0.72 * hash(j + 40, i)) * size;
              var bx = (i + 0.72 * hash(i + 1, j)) * size;
              var by = (j - 1 + 0.72 * hash(j + 40, i + 1)) * size;
              var cx = (i + 0.72 * hash(i + 1, j + 1)) * size;
              var cy = (j + 0.72 * hash(j + 41, i + 1)) * size;
              var dx = (i - 1 + 0.72 * hash(i, j + 1)) * size;
              var dy = (j + 0.72 * hash(j + 41, i)) * size;
              var one = half < 0.5;
              var own = flip || one;
              var p1x = own ? ax : bx;
              var p1y = own ? ay : by;
              var p2x = one ? bx : cx;
              var p2y = one ? by : cy;
              var last = flip && one;
              var p3x = last ? cx : dx;
              var p3y = last ? cy : dy;
              var mx = (p1x + p2x + p3x) / 3;
              var my = (p1y + p2y + p3y) / 3;
              var wave = my / H * 2.6 + f(mx / W) * 1.5 + q(my / H * 0.7) * 1.2;
              var lit = 0.5 + 0.5 * sin(wave + 0.6);
              var v = min(1.0, max(0.0, lit + (hash(i * 7 + half, j * 5) - 0.5) * 0.24));
              var low = (dark ? near : mid).to(mid.to(glow, dark ? 0.0 : 0.3), v / 0.45);
              var high = mid.to(glow, (v - 0.45) / 0.55).to(acc, max(0.0, v - 0.78) * 1.8);
              var c = v < 0.45 ? low : high;
              start(); go(p1x, p1y); on(p2x, p2y); on(p3x, p3y); shut();
              fill(c.at(1));
              line(u * 0.06, c.to(white, 0.12).at(0.9));
            }); }); });
        }

        void drawBokeh() {
            cover3(0, 0, W * 0.4, H, top.at(1), 0.6, mid.at(1), (dark ? near : mid.to(glow, 0.5)).at(1));
            shine(W * (0.3 + r() * 0.4), H * 0.62, H * 0.95, glow.at(0.42), 0.4, glow.at(0.16), glow.at(0));
            var f = waves(2, 0.5);
            each(95, i => {
              var t = i / 95;
              var x = r() * W;
              var y = H * (0.55 + f(x / W) * 0.18 + (r() + r() - 1) * 0.42);
              var R = H * (0.018 + r() * r() * 0.085) * (0.6 + t);
              var c = r() < 0.5 ? glow : (r() < 0.5 ? acc : glow.to(acc, 0.5).to(white, 0.3));
              var a = 0.08 + r() * 0.24;
              dot(x, y, R, c.at(a));
              shine(x, y, R, c.at(0), 0.8, c.at(a * 0.22), c.to(white, 0.3).at(a * 0.9));
              ring(x, y, R, u * 0.12, c.to(white, 0.5).at(a * 1.1));
            });
        }

        void drawCircuit() {
            cover2(0, 0, W, H, top.at(1), (dark ? near : mid).at(1));
            shine(W * (0.3 + r() * 0.4), H * (0.3 + r() * 0.4), H * 0.9, glow.at(0.24), 0.5, glow.at(0.08), glow.at(0));
            var gap = H / 40;
            var ground = dark ? mid.to(glow, 0.35) : mid.to(near, 0.35);
            each(190, i => {
              var x = floor(r() * W / gap) * gap;
              var y = floor(r() * H / gap) * gap;
              var way = floor(r() * 4) * 2;
              var hot = r() < 0.17;
              var c = hot ? glow.to(acc, r() * 0.7).at(0.95) : ground.at(0.5);
              var wide = u * (hot ? 0.3 : 0.22);
              var x0 = x;
              var y0 = y;
              start();
              go(x, y);
              var steps = 3 + floor(r() * 5);
              each(steps, s => {
                var far = gap * (1 + floor(r() * 5));
                var a = way * 0.785398;
                var far1 = mod(way, 2) > 0.5 ? 1.41421 : 1.0;
                x += cos(a) * far * far1;
                y += sin(a) * far * far1;
                on(x, y);
                way = mod(way + (r() < 0.5 ? 1 : 7), 8);
              });
              line(wide, c);
              dot(x0, y0, gap * 0.24, c);
              dot(x0, y0, gap * 0.1, near.at(1));
              if (hot) { shine(x, y, gap * 1.6, acc.at(0.6), 0.3, glow.at(0.22), glow.at(0)); }
              dot(x, y, gap * (hot ? 0.3 : 0.2), c);
            });
            each(5, i => {
              var w = gap * (3 + floor(r() * 4));
              var h = gap * (3 + floor(r() * 3));
              var x = floor(r() * (W - w) / gap) * gap;
              var y = floor(r() * (H - h) / gap) * gap;
              var pins = floor(w / gap * 2);
              each(pins, k => { box(x + (k + 0.3) * gap * 0.5, y - gap * 0.4, gap * 0.2, h + gap * 0.8, 0, ground.to(acc, 0.3).at(0.9)); });
              box(x, y, w, h, gap * 0.3, near.to(mid, 0.3).at(1));
              outline(x, y, w, h, gap * 0.3, u * 0.12, glow.at(0.55));
              dot(x + gap * 0.55, y + gap * 0.55, gap * 0.16, glow.at(0.9));
            });
        }

        void drawNeonGrid() {
            cover3(0, 0, 0, H * 0.62, (dark ? near.to(top, 0.6) : top).at(1), 0.6, mid.at(1), mid.to(glow, 0.55).at(1));
            if (dark) { stars(190, H * 0.45, 0.8); }
            var line0 = H * 0.62;
            var sx = W * 0.5;
            var R = H * 0.24;
            shine(sx, line0 - R * 0.62, R * 2.6, glow.at(0.6), 0.4, glow.at(0.2), glow.at(0));
            push(0, 0, 0);
            start(); go(0, 0); on(W, 0); on(W, line0); on(0, line0); shut(); clip();
            start(); circle(sx, line0 - R * 0.62, R);
            fillBlend(0, line0 - R * 1.6, 0, line0 + R * 0.1, sun.at(1), glow.at(1));
            push(0, 0, 0);
            start(); circle(sx, line0 - R * 0.62, R * 1.01); clip();
            each(7, i => {
              var t = i / 7;
              box(sx - R * 1.1, line0 - R * 0.86 + R * 0.92 * t, R * 2.2, R * (0.02 + 0.085 * t), 0, mid.to(glow, 0.3 + t * 0.2).at(1));
            });
            pop();
            pop();
            each(2, i => {
              var f = waves(6, 0.6);
              start();
              go(0, line0);
              each(201, k => {
                var x = k / 200;
                var away = abs(x - 0.5) * 2;
                on(W * x, line0 - H * (0.02 + abs(f(x + i)) * 0.26) * pow(away, 0.8) * (1 - i * 0.45));
              });
              on(W, line0);
              shut();
              fill(mid.to(near, 0.4 + i * 0.4).at(1));
              line(u * 0.12, glow.at(0.7));
            });
            start(); go(0, line0); on(W, line0); on(W, H); on(0, H); shut();
            fillBlend(0, line0, 0, H, near.to(mid, 0.5).at(1), near.at(1));
            var c = glow.to(acc, 0.3);
            each(53, i => {
              var k = i - 26;
              start(); go(sx + k * W * 0.022, line0); on(sx + k * W * 0.19, H);
              line(u * 0.55, c.at(0.09)); line(u * 0.14, c.at(0.75));
            });
            each(18, i => {
              var t = (i + 0.4) / 18;
              var y = line0 + (H - line0) * pow(t, 2.3);
              start(); go(0, y); on(W, y);
              line(u * (0.25 + 0.7 * t), c.at(0.1)); line(u * (0.07 + 0.16 * t), c.at(0.35 + 0.5 * t));
            });
            shine(sx, line0, H * 0.5, acc.at(0.3), 0.3, glow.at(0.14), glow.at(0));
        }

        void drawWarp() {
            cover2(0, 0, W, H, (dark ? near.to(top, 0.5) : top).at(1), (dark ? near : mid).at(1));
            var cx = W * (0.42 + r() * 0.16);
            var cy = H * (0.42 + r() * 0.16);
            shine(cx, cy, H * 0.95, glow.at(0.55), 0.3, mid.to(glow, 0.5).at(0.32), mid.at(0));
            add(dark);
            each(1150, i => {
              var a = r() * 6.2832;
              var near0 = pow(r(), 0.6);
              var from = H * (0.04 + near0 * 1.1);
              var far1 = from * (0.08 + r() * 0.34);
              var tone = r() < 0.4 ? (dark ? white : near) : (r() < 0.6 ? (dark ? glow : near).to(acc, 0.5) : acc);
              var thick = u * (0.03 + near0 * 0.2 * r());
              var x0 = cx + cos(a) * from;
              var y0 = cy + sin(a) * from;
              var x1 = cx + cos(a) * (from + far1);
              var y1 = cy + sin(a) * (from + far1);
              var nx = -sin(a) * thick;
              var ny = cos(a) * thick;
              start(); go(x0, y0); on(x1 + nx, y1 + ny); on(x1 - nx, y1 - ny); shut();
              fillBlend(x0, y0, x1, y1, tone.at(0), tone.at(0.25 + r() * 0.75));
            });
            add(false);
            shine(cx, cy, H * 0.16, sun.at(0.95), 0.25, acc.at(0.4), glow.at(0));
        }

        void drawMesh() {
            cover2(0, 0, W, H, top.to(mid, 0.4).at(1), mid.at(1));
            each(13, i => {
              var x = W * (r() * 1.2 - 0.1);
              var y = H * (r() * 1.2 - 0.1);
              var R = H * (0.45 + r() * 0.6);
              var k = mod(i, 5);
              var c = k < 0.5 ? glow : (k < 1.5 ? near : (k < 2.5 ? acc : (k < 3.5 ? mid : glow.to(mid, 0.5))));
              var a = (k > 0.5 && k < 1.5) ? (dark ? 0.75 : 0.2) : 0.75;
              shine(x, y, R * 1.25, c.at(a), 0.42, c.at(a * 0.36), c.at(0));
              shine(x, y, R * 0.8, c.at(a * 0.3), 0.5, c.at(a * 0.1), c.at(0));
            });
        }

        void drawSignal() {
            var back = dark ? near.to(top, 0.5) : top.to(mid, 0.2);
            cover2(0, 0, 0, H, back.at(1), back.at(1));
            var rows = 58.0;
            each(rows, j => {
              var t = j / rows;
              var f = waves(6, 0.72);
              var peak = 0.36 + r() * 0.28;
              var y = H * (0.2 + 0.68 * t);
              start();
              each(301, k => {
                var x = k / 300;
                var d = (x - peak) / 0.15;
                var m = (x - 0.5) / 0.24;
                var tall = exp(-d * d) * 0.7 + exp(-m * m) * 0.55;
                var v = y - H * (abs(f(x * 2.2)) * 0.15 * tall + 0.0022 * f(x * 9));
                if (k < 0.5) { go(W * x, v); } else { on(W * x, v); }
              });
              fillDown(y + H * 0.05, back.at(1));
              line(u * 0.2, (dark ? glow : near).to(acc, dark ? t : 1 - t).to(white, dark ? 0.12 : 0.0).at(0.95));
            });
        }

        void drawEclipse() {
            cover2(0, 0, 0, H, (dark ? near : top).at(1), (dark ? near.to(mid, 0.5) : mid).at(1));
            stars(dark ? 420 : 40, H * 1.0, 0.85);
            var x = W * (0.36 + r() * 0.28);
            var y = H * 0.44;
            var R = H * 0.2;
            shine(x, y, R * 4.4, glow.at(0.7), 0.3, glow.at(0.24), glow.at(0));
            shine(x, y, R * 2.1, acc.at(0.95), 0.52, acc.to(glow, 0.4).at(0.6), glow.at(0));
            var f = waves(6, 0.75);
            each(420, i => {
              var a = i / 420 * 6.2832;
              var far1 = R * (1.25 + 1.15 * pow(abs(f(i / 420 * 2)), 0.8) + r() * 0.3);
              start(); go(x + cos(a - 0.012) * R * 0.98, y + sin(a - 0.012) * R * 0.98);
              on(x + cos(a) * far1, y + sin(a) * far1);
              on(x + cos(a + 0.012) * R * 0.98, y + sin(a + 0.012) * R * 0.98); shut();
              fillBlend(x + cos(a) * R, y + sin(a) * R, x + cos(a) * far1, y + sin(a) * far1, acc.to(white, 0.5).at(0.42), glow.at(0));
            });
            dot(x, y, R * 1.012, sun.at(1));
            dot(x, y, R, near.at(1));
            var b = -0.9 + r() * 0.5;
            var bx = x + cos(b) * R;
            var by = y + sin(b) * R;
            shine(bx, by, R * 0.85, white.at(1), 0.14, acc.to(white, 0.5).at(0.55), glow.at(0));
            each(3, i => {
              var f2 = waves(6, 0.6);
              hill(H * (0.84 + i * 0.055), H * 0.05, sharp(f2, 1.5));
              fill(mid.to(near, 0.5 + i * 0.25).at(1));
            });
        }

        void drawSnowfall() {
            sky(0.85);
            if (dark) { stars(150, H * 0.5, 0.8); }
            var mx = W * (0.2 + r() * 0.6);
            shine(mx, H * 0.26, H * 0.6, acc.at(0.5), 0.3, acc.at(0.16), acc.at(0));
            dot(mx, H * 0.26, H * 0.06, sun.at(0.95));
            var snow = white.to(glow, dark ? 0.2 : 0.04);
            each(5, i => {
              var t = i / 4;
              var f = waves(3, 0.45);
              var y = H * (0.58 + 0.33 * t);
              var c = mid.to(snow, 0.25 + t * 0.62);
              each(floor(26 - t * 14), k => {
                var x = r();
                var high = H * (0.06 + 0.1 * t) * (0.7 + r() * 0.6);
                var foot = y + f(x) * H * 0.07 + H * 0.01;
                var px = x * W;
                each(4, s => {
                  var q = 1 - s / 4;
                  var ty = foot - high * (0.1 + s * 0.22);
                  var w = high * 0.27 * (0.35 + q * 0.65);
                  start(); go(px - w, ty); on(px, ty - high * 0.36); on(px + w, ty); shut();
                  fill(mid.to(near, 0.4 + t * 0.4).at(1));
                  start(); go(px - w * 0.62, ty - high * 0.137); on(px, ty - high * 0.36); on(px + w * 0.5, ty - high * 0.18); on(px + w * 0.12, ty - high * 0.14); on(px - w * 0.2, ty - high * 0.19); shut();
                  fill(snow.at(0.92));
                });
              });
              hill(y, H * 0.07, f);
              fillBlend(0, y - H * 0.07, W * 0.2, y + H * 0.22, c.at(1), c.to(mid, 0.5).at(1));
            });
            each(420, i => {
              var s = u * (0.08 + r() * r() * 0.55);
              dot(r() * W, r() * H, s, white.at(0.25 + r() * 0.65));
            });
        }

        void drawRinged() {
            cover2(0, 0, W * 0.5, H, (dark ? near.to(top, 0.4) : top).at(1), (dark ? near : mid).at(1));
            stars(dark ? 460 : 50, H * 1.0, 0.9);
            var cx = W * (0.42 + r() * 0.16);
            var cy = H * 0.5;
            var R = H * (0.2 + r() * 0.05);
            var lean = -0.42 + r() * 0.24;
            shine(cx, cy, R * 3.4, glow.at(0.3), 0.4, glow.at(0.1), glow.at(0));
            push(cx, cy, lean);
            each(2, side => {
              if (side > 0.5) {
                start(); circle(0, 0, R);
                fillShine(-R * 0.45, -R * 0.4, R * 1.75, glow.to(white, 0.5).at(1), 0.45, mid.to(glow, 0.7).at(1), near.at(1));
                push(0, 0, 0);
                start(); circle(0, 0, R); clip();
                each(12, k => {
                  var y = R * (-0.92 + k * 0.16 + r() * 0.05);
                  var hgh = R * (0.02 + r() * 0.07);
                  oval(0, y, R * 1.05, hgh, 0, (r() < 0.5 ? acc : near).at(0.08 + r() * 0.12));
                });
                oval(R * 0.2, R * 0.24, R * 1.5, R * 0.2, 0, near.at(0.35));
                pop();
              }
              each(44, k => {
                var q = k / 44;
                var d = R * (1.28 + q * 1.02);
                var gap = (q > 0.56 && q < 0.63) ? 0.0 : 1.0;
                var v = 0.5 + 0.5 * sin(q * 31 + hash(k, 2) * 3);
                start();
                each(61, s => {
                  var a = (side < 0.5 ? 3.14159 : 0.0) + s / 60 * 3.14159;
                  if (s < 0.5) { go(cos(a) * d, sin(a) * d * 0.27); } else { on(cos(a) * d, sin(a) * d * 0.27); }
                });
                line(R * 0.026, glow.to(acc, v).to(white, 0.2 * v).at(gap * (0.25 + 0.6 * v)));
              });
            });
            pop();
            dot(W * (0.12 + r() * 0.1), H * (0.2 + r() * 0.12), H * 0.018, acc.to(white, 0.4).at(1));
            dot(W * (0.8 + r() * 0.1), H * (0.72 + r() * 0.12), H * 0.03, mid.to(glow, 0.6).at(1));
        }

        void drawTiles() {
            cover2(0, 0, W, H, top.at(1), mid.at(1));
            var size = H / 7;
            var cols = floor(W / size) + 2;
            each(8, j => { each(cols, i => {
              var x = i * size;
              var y = j * size;
              var pick = r();
              var c = pick < 0.24 ? glow : (pick < 0.44 ? acc : (pick < 0.7 ? mid : (pick < 0.88 ? near : glow.to(mid, 0.5))));
              var p2 = r();
              var d = p2 < 0.3 ? near : (p2 < 0.55 ? mid.to(glow, 0.25) : (p2 < 0.8 ? top : mid));
              var kind = floor(r() * 6);
              var spin = floor(r() * 4);
              box(x - 0.5, y - 0.5, size + 1, size + 1, 0, d.at(1));
              push(x + size / 2, y + size / 2, spin * 1.570796);
              var h = size / 2;
              if (kind < 0.5) { start(); go(-h, -h); arc(-h, -h, size, 0, 1.570796); shut(); fill(c.at(1)); }
              else if (kind < 1.5) { dot(0, 0, h * 0.72, c.at(1)); dot(0, 0, h * 0.3, d.at(1)); }
              else if (kind < 2.5) { start(); go(-h, -h); on(h, -h); on(-h, h); shut(); fill(c.at(1)); }
              else if (kind < 3.5) { start(); arc(0, -h, h, 0, 3.14159); shut(); fill(c.at(1)); start(); arc(0, 0, h, 0, 3.14159); shut(); fill(c.to(d, 0.45).at(1)); }
              else if (kind < 4.5) { each(4, k => { start(); arc(-h, -h, size * (0.95 - k * 0.24), 0, 1.570796); on(-h, -h); shut(); fill(mod(k, 2) < 0.5 ? c.at(1) : d.at(1)); }); }
              else { each(4, k => { box(-h, -h + (k + 0.25) * size / 4, size, size / 8, 0, c.at(1)); }); }
              pop();
            }); });
            cover2(0, 0, W, H, white.at(0.05), near.at(dark ? 0.4 : 0.08));
        }

        void drawBloom() {
            cover3(0, 0, W, H, (dark ? near.to(top, 0.6) : top).at(1), 0.55, (dark ? top.to(mid, 0.5) : mid.to(top, 0.5)).at(1), (dark ? near : mid).at(1));
            var cx = W * (0.44 + r() * 0.12);
            var cy = H * 0.54;
            var a0 = r() * 6.283;
            shine(cx, cy, H * 0.95, glow.at(0.5), 0.4, glow.at(0.17), glow.at(0));
            each(4, l => {
              var t = l / 3;
              var count = 15 - l * 2;
              var far1 = H * (0.56 - 0.13 * l);
              var c0 = mid.to(glow, 0.35 + t * 0.6);
              var c1 = glow.to(acc, 0.25 + t * 0.7);
              each(count, i => {
                push(cx, cy, a0 + l * 0.33 + i / count * 6.2832 + (hash(i, l) - 0.5) * 0.12);
                var L = far1 * (0.86 + hash(i + 9, l) * 0.24);
                var w = L * 0.24;
                start(); go(0, 0); curve(L * 0.32, -w * 1.25, L * 0.8, -w * 0.72); curve(L * 1.04, -w * 0.4, L, 0); curve(L * 1.04, w * 0.55, L * 0.78, w * 0.8); curve(L * 0.3, w * 1.05, 0, 0); shut();
                fillBlend(0, -w, L, w, c0.to(near, dark ? 0.35 : 0.12).at(0.93), c1.at(0.93));
                line(u * 0.13, white.at(0.3));
                start(); go(0, 0); curve(L * 0.45, -w * 0.12, L * 0.95, 0);
                line(u * 0.1, white.at(0.13));
                pop();
              });
            });
            shine(cx, cy, H * 0.13, sun.at(1), 0.35, acc.at(0.55), acc.at(0));
        }

        void drawFireworks() {
            sky(0.95);
            if (dark) { stars(140, H * 0.6, 0.6); }
            each(7, b => {
              var x = W * (0.1 + 0.8 * (b + r()) / 7);
              var y = H * (0.14 + r() * 0.38);
              var R = H * (0.13 + r() * 0.2);
              var c = mod(b, 3) < 0.5 ? (dark ? glow : near) : (mod(b, 3) < 1.5 ? acc : (dark ? glow.to(white, 0.45) : near.to(acc, 0.5)));
              shine(x, y, R * 1.7, c.at(0.32), 0.4, c.at(0.1), c.at(0));
              start(); go(x + R * 0.1, H * 0.86); curve(x - R * 0.05, H * 0.6, x, y); line(u * 0.1, c.at(0.22));
              var arms = 44 + floor(r() * 30);
              each(arms, i => {
                var a = i / arms * 6.2832 + r() * 0.1;
                var far = R * (0.72 + r() * 0.32);
                var steps = 17.0;
                each(steps, k => {
                  var t = (k + 1) / steps;
                  var px = x + cos(a) * far * t;
                  var py = y + sin(a) * far * t + R * 0.26 * t * t;
                  dot(px, py, u * (0.09 + 0.17 * t), c.to(white, dark ? 0.55 - t * 0.35 : 0.0).at((0.14 + 0.86 * t * t) * (0.6 + 0.4 * r())));
                });
              });
              dot(x, y, u * 0.5, white.at(0.9));
            });
            each(3, i => {
              var t = i / 2;
              var x = -r() * H * 0.05;
              var c = mid.to(near, 0.45 + t * 0.55);
              start(); go(-10, H); on(-10, H * 0.9);
              while (x < W) {
                var wide = H * (0.03 + r() * 0.05);
                var y = H * (0.9 + t * 0.035 - r() * r() * 0.13);
                on(x, y); on(x + wide, y);
                x += wide;
              }
              on(W + 10, H); shut();
              fill(c.at(1));
            });
        }

        void drawFlow() {
            cover3(0, 0, W, H, (dark ? near.to(top, 0.7) : top).at(1), 0.5, (dark ? top : top.to(mid, 0.5)).at(1), (dark ? near : mid).at(1));
            var f = waves(2, 0.5);
            var q = waves(2, 0.5);
            var z = waves(2, 0.5);
            each(1500, i => {
              var x = r() * 1.3 - 0.15;
              var y = r() * 1.3 - 0.15;
              var v = 0.5 + 0.5 * z(x * 0.5 + y * 0.35);
              var c = (v < 0.5 ? mid.to(dark ? glow : near, v * 2) : (dark ? glow : near).to(acc, (v - 0.5) * 2)).to(white, r() * 0.12);
              var wide = u * (0.08 + r() * r() * 0.55);
              var steps = 26 + floor(r() * 40);
              start();
              go(x * W, y * H);
              each(steps, k => {
                var a = (f(x * 0.55) + q(y * 0.6) + 0.5 * f(y * 0.4 + x * 0.3)) * 2.1;
                x += cos(a) * 0.0052 * H / W * 1.6;
                y += sin(a) * 0.0052 * 1.6;
                on(x * W, y * H);
              });
              line(wide, c.at(0.2 + r() * 0.6));
            });
        }
    }
}
