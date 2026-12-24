"""Draws the installer pictures: a dotted gimbal, three nested rings that turn inside each other.

Settings/Rings.swift draws the same rings live on the welcome screen. Keep the two alike.
Run from the project folder: python3 art/make_installer.py
"""
import math
from multiprocessing import Pool
from PIL import Image, ImageDraw, ImageFilter

HOT, WARM, SAND = (229, 64, 43), (217, 138, 91), (243, 233, 225)
INK, DIM = (14, 11, 10), (74, 58, 52)


def mix(a, b, t):
    t = min(1, max(0, t))
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def turn_x(p, a):
    x, y, z = p
    return x, y * math.cos(a) - z * math.sin(a), y * math.sin(a) + z * math.cos(a)


def turn_y(p, a):
    x, y, z = p
    return x * math.cos(a) + z * math.sin(a), y, -x * math.sin(a) + z * math.cos(a)


def rings(phase):
    """Every dot as (x, y, depth, ring). Phase 0 to 1 is one seamless loop: a ring looks the same after half a turn."""
    a, b, c = math.pi * phase + 0.5, math.pi * phase + 1.1, math.pi * phase + 0.3
    out = []
    for ring, (radius, count) in enumerate(((1.0, 60), (0.76, 46), (0.52, 32))):
        for i in range(count):
            t = 2 * math.pi * i / count
            p = (radius * math.cos(t), radius * math.sin(t), 0)
            if ring == 2:
                p = turn_x(p, c)
            if ring >= 1:
                p = turn_y(p, b)
            p = turn_x(p, a)
            # Lean the whole thing a little, so no ring is ever seen exactly from the side.
            p = turn_y(turn_x(p, 0.35), 0.45)
            out.append((*p, ring))
    return sorted(out, key=lambda q: q[2])


def draw_rings(image, cx, cy, size, phase, dim=DIM, core=SAND, strength=1.0):
    layer = Image.new("RGBA", image.size, (0, 0, 0, 0))
    glow = Image.new("RGBA", image.size, (0, 0, 0, 0))
    d, g = ImageDraw.Draw(layer), ImageDraw.Draw(glow)
    placed = False

    def ball():
        r = size * 0.15
        g.ellipse([cx - r * 1.5, cy - r * 1.5, cx + r * 1.5, cy + r * 1.5], fill=HOT + (round(120 * strength),))
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=core + (round(255 * strength),))

    for x, y, z, _ in rings(phase):
        if z > 0 and not placed:
            ball()
            placed = True
        near = (z + 1) / 2
        lens = 1 / (1 - z * 0.22)
        px, py = cx + x * size * lens, cy - y * size * lens
        r = size * (0.012 + 0.026 * near)
        color = mix(dim, WARM, near * 2) if near < 0.5 else mix(WARM, HOT, near * 2 - 1)
        d.ellipse([px - r, py - r, px + r, py + r], fill=color + (round((110 + 145 * near) * strength),))
        if near > 0.6:
            g.ellipse([px - r * 2, py - r * 2, px + r * 2, py + r * 2], fill=color + (round(90 * near * strength),))
    if not placed:
        ball()
    image.alpha_composite(glow.filter(ImageFilter.GaussianBlur(size * 0.05)))
    image.alpha_composite(layer)


def field(image, gap, color, glow_at=None, reach=1, hot=HOT, low=70, wave=None, clear=0):
    d = ImageDraw.Draw(image, "RGBA")
    w, h = image.size
    for row in range(h // gap + 1):
        for col in range(w // gap + 1):
            x, y = (col + 0.5) * gap, (row + 0.5) * gap
            t = 0
            if glow_at:
                far = math.hypot(x - glow_at[0], y - glow_at[1])
                if far < clear:
                    continue
                t = max(0, 1 - far / reach)
                if wave is not None:
                    # One ring of light that travels outwards once per loop.
                    front = wave * reach * 1.25
                    t = max(0, 1 - abs(far - front) / (gap * 2.2)) * max(0, 1 - far / (reach * 1.15))
            r = gap * (0.075 + 0.10 * t)
            d.ellipse([x - r, y - r, x + r, y + r], fill=mix(color, hot, t) + (round(low + (235 - low) * t),))


def background(dark, phase=0.61):
    """Behind the whole installer window. The step names are written over the left side, so it stays calm there."""
    size = (1240, 836)
    top, bottom = ((32, 23, 21), INK) if dark else ((252, 246, 240), (240, 226, 214))
    image = Image.new("RGBA", size)
    d = ImageDraw.Draw(image)
    for y in range(size[1]):
        d.line([(0, y), (size[0], y)], fill=mix(top, bottom, y / size[1]) + (255,))
    field(image, 26, DIM if dark else (201, 170, 150), (170, 660), 430, low=70 if dark else 90, clear=150)
    draw_rings(image, 170, 660, 124, phase, dim=DIM if dark else (205, 176, 158),
               core=SAND if dark else (60, 38, 32))
    return image.convert("RGB")


def moving(dark, name, frames=72):
    """The rings turn while you read. The installer shows no pictures inside its pages, but it plays a moving PNG behind them."""
    with Pool() as pool:
        pictures = pool.starmap(background, [(dark, (0.61 + i / frames) % 1) for i in range(frames)])
    pictures[0].save(f"packaging/resources/{name}.png", save_all=True, append_images=pictures[1:], duration=60, loop=0, dpi=(144, 144))
    return pictures[0]


STYLE = """<meta charset="utf-8"><meta name="color-scheme" content="light dark"><style>
body { font-family: -apple-system, sans-serif; font-size: 13px; line-height: 1.5; margin: 4px 6px; color: #2a1d19; }
h2 { font-size: 21px; margin: 0 0 6px; } p { margin: 0 0 9px; } b { color: #c23420; }
@media (prefers-color-scheme: dark) { body { color: #f3e9e1; } b { color: #ff7a5e; } }
</style>"""


def page(name, words):
    with open(f"packaging/resources/{name}.html", "w") as f:
        f.write(f'<html><head>{STYLE}</head><body>\n{words}\n</body></html>\n')


if __name__ == "__main__":
    moving(False, "background")
    moving(True, "background-dark")
    page("welcome", """<h2>Gimbal</h2>
<p>One app with eleven small tools: trackpad controls, a glass Dock, a notch, desktop widgets, menu bar figures, window shortcuts, a clipboard history, wallpapers, a file browser, Color Scan, and Cargo for cleaning up and moving to a new Mac. You only add the ones you want.</p>
<p>Gimbal goes in your Applications folder. It needs macOS 13 or later.</p>
<p>Click <b>Continue</b>, and then <b>Install</b>.</p>""")
    page("conclusion", """<h2>Pick Your Apps</h2>
<p>Gimbal opens by itself. Press <b>Add</b> on every app you want: each one gets its own tab with its own settings.</p>
<p>It also helps you with the one permission it needs.</p>""")
