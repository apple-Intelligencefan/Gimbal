"""The building blocks of the moving pictures. A picture is a list of boxes, texts and paths on a field of 360 by 210.
Any number can also be a list of [moment, value] pairs, with moments from 0 to 1. The Mac, Windows and make.py all draw the same list."""
W, H = 360, 210
MAC, WIN = "mac", "win"


def off(v, d):
    return [[t, round(x + d, 2)] for t, x in v] if isinstance(v, list) else round(v + d, 2)


def clean(d):
    return {k: v for k, v in d.items() if v is not None}


def B(x, y, w, h, r=4, f=None, s=None, o=None, sw=None, only=None):
    return clean(dict(k="b", x=x, y=y, w=w, h=h, r=r, f=f, s=s, o=o, sw=sw, only=only))


def T(x, y, t, z=11, f="sand", o=None, a=None, win=None, only=None):
    return clean(dict(k="t", x=x, y=y, t=t, z=z, f=f, o=o, a=a, win=win, only=only))


def P(d, f=None, s=None, w=None, p=None, o=None, x=None, y=None, c=None, only=None):
    return clean(dict(k="p", d=[round(v, 1) for v in d], f=f, s=s, w=w, p=p, o=o, x=x, y=y, c=c, only=only))


def show(t0, t1=1.0, soft=0.04, top=1):
    """Visible between two moments."""
    out = [[0, top if t0 <= 0 else 0]]
    if t0 > 0: out += [[max(0, t0 - soft), 0], [t0, top]]
    if t1 < 1: out += [[t1, top], [min(1, t1 + soft), 0]]
    return out


def dot(x, y, r, f=None, s=None, o=None, sw=None, only=None):
    return B(off(x, -r), off(y, -r), 2 * r, 2 * r, r, f, s, o, sw, only)


def ring(x, y, t, big=16):
    """A click."""
    e = min(1, t + 0.1)
    return B([[t, x], [e, x - big]], [[t, y], [e, y - big]], [[t, 0], [e, 2 * big]], [[t, 0], [e, 2 * big]], big, None, "white", [[0, 0], [max(0, t - 0.001), 0], [t, 0.9], [e, 0]], 1.6)


ARROW = [0, 0, 0, 15, 3.6, 11.6, 6.2, 17.4, 8.8, 16.2, 6.3, 10.6, 11, 10.4]


def pointer(x, y, o=None):
    return P(ARROW, "white", "black/0.6", 0.9, None, o, x, y, 1)


def finger(x, y, o=None):
    return [dot(x, y, 12, "hot/0.35", None, o), dot(x, y, 7, "white/0.9", None, o)]


def screen(bar=True, wall="wall"):
    out = [B(32, 6, 296, 184, 11, "black", "line"), B(38, 12, 284, 172, 6, wall), B(14, 192, 332, 7, 3.5, "raised", "line")]
    if bar: out += [B(38, 12, 284, 9, 3, "ink/0.45", only=MAC), dot(45, 16.5, 1.6, "sand/0.8", only=MAC), B(38, 173, 284, 11, 3, "ink/0.55", only=WIN), dot(180, 178.5, 2, "sand/0.8", only=WIN)]
    return out


def key(x, y, label, w=30, down=(), win=None, h=30, z=12, only=None):
    """A key of the keyboard. down is a list of (from, to) moments in which it is pressed."""
    ys, lit = y, 0
    if down:
        ys, lit = [[0, y]], [[0, 0]]
        for a, b in down:
            ys += [[max(0, a - 0.02), y], [a, y + 2], [b, y + 2], [min(1, b + 0.03), y]]
            lit += [[max(0, a - 0.02), 0], [a, 1], [b, 1], [min(1, b + 0.03), 0]]
    out = [B(x, y + 3, w, h, 7, "black/0.5", only=only), B(x, ys, w, h, 7, "raised", "line", only=only)]
    if down: out.append(B(x, ys, w, h, 7, "hot", None, lit, only=only))
    return out + [T(x + w / 2, off(ys, h / 2), label, z, "sand", win=win, only=only)]


def window(x, y, w, h, o=None, lines=3, front=True, wide=None):
    """An app window that may move and change size. wide is the smallest width, for the lines in it."""
    s = wide or (w if not isinstance(w, list) else min(v for _, v in w))
    out = [B(x, y, w, h, 6, "panel", "line", o)]
    out += [dot(off(x, 7 + 6 * i), off(y, 7), 1.9, "hot" if front and i == 0 else "muted/0.7", None, o) for i in range(3)]
    out += [B(off(x, 9), off(y, 18 + 10 * i), (s - 18) * (0.9, 0.6, 0.75, 0.5)[i % 4], 4, 2, "muted/0.45", None, o) for i in range(lines)]
    return out


def toggle(x, y, t=None):
    """A switch that goes on at a moment, or is always on."""
    if t is None: return [B(x, y, 22, 13, 6.5, "hot"), dot(x + 15.5, y + 6.5, 4.6, "white")]
    return [B(x, y, 22, 13, 6.5, "muted/0.4"), B(x, y, 22, 13, 6.5, "hot", None, show(t)), dot([[0, x + 6.5], [t - 0.03, x + 6.5], [t, x + 15.5]], y + 6.5, 4.6, "white")]


def button(x, y, w, label, strong=False, h=16, z=8.5, o=None, win=None):
    return [B(x, y, w, h, h / 2, "hot" if strong else "raised", None if strong else "line", o), T(off(x, w / 2), off(y, h / 2), label, z, "ink" if strong else "sand", o, win=win)]


def glass(x, y, w, h, r=10, o=None):
    return [B(x, y, w, h, r, "ink/0.72", "white/0.35", o)]


def letter(kind, x, y, w, h):
    """A drawing in one line, inside a frame. y goes down."""
    import math
    if kind == "C": pts = [(0.5 + 0.5 * math.cos(a), 0.5 - 0.5 * math.sin(a)) for a in [math.radians(50 + 260 * i / 26) for i in range(27)]]
    elif kind == "check": pts = [(0.05, 0.55), (0.35, 0.9), (0.95, 0.1)]
    elif kind == "circle": pts = [(0.5 + 0.5 * math.cos(a), 0.5 - 0.5 * math.sin(a)) for a in [math.radians(90 + 360 * i / 30) for i in range(31)]]
    else: raise ValueError(kind)
    return [v for px, py in pts for v in (x + px * w, y + py * h)]


def along(d, t0, t1, axis):
    """Where a finger is that draws a line, as moments for x (0) or y (1)."""
    n = len(d) // 2
    return [[round(t0 + (t1 - t0) * i / (n - 1), 4), round(d[2 * i + axis], 1)] for i in range(n)]
