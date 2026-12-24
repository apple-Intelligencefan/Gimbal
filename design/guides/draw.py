"""Draws the moving pictures of the guides with Pillow, for GitHub and for looking at them here."""
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFont

INK = dict(hot="E5402B", warm="D98A5B", sand="F3E9E1", muted="A08F85", ink="0E0B0A", panel="181211", raised="2A201C", line="4A3A34", white="FFFFFF", black="000000",
           green="2C8C6A", blue="3A62C9", yellow="F2B632")


def rgb(name):
    c = INK.get(name, name.lstrip("#"))
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t): return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def at(v, t):
    if not isinstance(v, list): return v
    if t <= v[0][0]: return v[0][1]
    for (t0, a), (t1, b) in zip(v, v[1:]):
        if t <= t1:
            if t1 <= t0: return b
            p = (t - t0) / (t1 - t0)
            return a + (b - a) * p * p * (3 - 2 * p)
    return v[-1][1]


@lru_cache(None)
def font(size, text_is_plain):
    return ImageFont.truetype("/usr/local/share/fonts/inter/Inter-SemiBold.ttf" if text_is_plain else "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", size)


@lru_cache(None)
def wall(w, h):
    a, b, small = mix(rgb("warm"), rgb("ink"), 0.45), mix(rgb("hot"), rgb("ink"), 0.62), Image.new("RGB", (32, 32))
    small.putdata([mix(a, b, (x + y) / 62) for y in range(32) for x in range(32)])
    return small.resize((w, h), Image.BICUBIC)


def rounded(d, box, r, **how):
    # Pillow stumbles over a few very small or half round boxes.
    try: d.rounded_rectangle(box, r, **how)
    except ValueError: d.rectangle(box, **how) if min(box[2] - box[0], box[3] - box[1]) < 3 else d.rounded_rectangle(box, max(0, r - 2), **how)


def frame(scene, t, scale=2, platform="mac", tokens=None, back="0E0B0A"):
    k = scale * 2
    im = Image.new("RGB", (360 * k, 210 * k), rgb(back))
    for s in scene:
        if s.get("only", platform) != platform: continue
        o = at(s.get("o", 1), t)
        if o <= 0.01: continue
        def paint(name):
            c, _, a = name.partition("/")
            return c, (float(a) if a else 1) * o
        kind = s["k"]
        layer = Image.new("RGBA", im.size, (0, 0, 0, 0)) if o < 1 or "/" in str(s.get("f")) + str(s.get("s")) else None
        def ink(c, a): return rgb(c) + ((round(255 * a),) if layer is not None else ())
        d = ImageDraw.Draw(layer if layer is not None else im)
        if kind == "b":
            x, y, w, h = (at(s[n], t) * k for n in "xywh")
            if w < 1 or h < 1: continue
            r = min(s["r"] * k, w / 2, h / 2)
            if "f" in s:
                c, a = paint(s["f"])
                if c == "wall":
                    m = Image.new("L", (round(w), round(h)), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), r, fill=round(255 * a))
                    im.paste(wall(round(w), round(h)), (round(x), round(y)), m); d = ImageDraw.Draw(layer if layer is not None else im)
                else: rounded(d, (x, y, x + w, y + h), r, fill=ink(c, a))
            if "s" in s:
                c, a = paint(s["s"]); rounded(d, (x, y, x + w, y + h), r, outline=ink(c, a), width=max(1, round(s.get("sw", 1) * k)))
        elif kind == "t":
            text = s.get("win", s["t"]) if platform == "win" else s["t"]
            for a_, b_ in (tokens or {}).items(): text = text.replace(a_, b_)
            c, a = paint(s["f"])
            plain = all(ord(q) < 0x2000 or q in "\u2019\u2192\u2190\u2022" for q in text)
            f = font(round(s["z"] * k * (1 if plain else 0.95)), plain)
            d.text((at(s["x"], t) * k, at(s["y"], t) * k), text, font=f, fill=ink(c, a), anchor="lm" if s.get("a") == "l" else "mm")
        else:
            x, y = at(s.get("x", 0), t), at(s.get("y", 0), t)
            pts = [((s["d"][i] + x) * k, (s["d"][i + 1] + y) * k) for i in range(0, len(s["d"]), 2)]
            p = at(s.get("p", 1), t)
            if "f" in s: c, a = paint(s["f"]); d.polygon(pts, fill=ink(c, a))
            if "s" in s and p > 0:
                if s.get("c"): pts.append(pts[0])
                total = (len(pts) - 1) * p; whole = int(total); part = pts[:whole + 1]
                if whole < len(pts) - 1 and total > whole: q = total - whole; part.append((pts[whole][0] + (pts[whole + 1][0] - pts[whole][0]) * q, pts[whole][1] + (pts[whole + 1][1] - pts[whole][1]) * q))
                c, a = paint(s["s"]); wide = s.get("w", 1) * k
                if len(part) > 1:
                    d.line(part, fill=ink(c, a), width=max(1, round(wide)), joint="curve")
                    if wide > 6:
                        for q in (part[0], part[-1]): d.ellipse((q[0] - wide / 2, q[1] - wide / 2, q[0] + wide / 2, q[1] + wide / 2), fill=ink(c, a))
        if layer is not None: im = Image.alpha_composite(im.convert("RGBA"), layer).convert("RGB")
    return im.resize((360 * scale, 210 * scale), Image.LANCZOS)
