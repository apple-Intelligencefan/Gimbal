"""Draws the installer pictures: a dotted gimbal, three nested rings that turn inside each other.

Settings/Rings.swift draws the same rings live on the welcome screen. Keep the two alike.
Run from the project folder: python3 art/make_installer.py
"""
import base64
import io
import math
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


def background(dark):
    """Behind the whole installer window. The step names are written over the left side, so it stays calm there."""
    size = (1240, 836)
    top, bottom = ((32, 23, 21), INK) if dark else ((252, 246, 240), (240, 226, 214))
    image = Image.new("RGBA", size)
    d = ImageDraw.Draw(image)
    for y in range(size[1]):
        d.line([(0, y), (size[0], y)], fill=mix(top, bottom, y / size[1]) + (255,))
    field(image, 26, DIM if dark else (201, 170, 150), (170, 660), 430, low=70 if dark else 90, clear=150)
    draw_rings(image, 170, 660, 124, 0.61, dim=DIM if dark else (205, 176, 158),
               core=SAND if dark else (60, 38, 32))
    return image.convert("RGB")


def card(size, paint):
    """A dark rounded card, so the picture looks right on a light and on a dark installer page."""
    image = Image.new("RGBA", size)
    d = ImageDraw.Draw(image)
    for y in range(size[1]):
        d.line([(0, y), (size[0], y)], fill=mix((36, 26, 23), INK, y / size[1]) + (255,))
    paint(image)
    return image.convert("RGB")


def hero(phase):
    def paint(image):
        w, h = image.size
        field(image, 24, DIM, (w / 2, h / 2), w * 0.55, low=80, wave=phase)
        draw_rings(image, w / 2, h / 2, h * 0.36, phase)
    return card((840, 300), paint)


def slide(phase):
    """How it works: a finger moves along the right edge and the dot meter follows."""
    def paint(image):
        w, h = image.size
        d = ImageDraw.Draw(image, "RGBA")
        left, top, right, bottom = 210, 34, 630, 266
        up = 0.5 - 0.5 * math.cos(2 * math.pi * phase)
        fx, fy = right - 30, bottom - 42 - up * (bottom - top - 84)
        gap = 21
        for r in range((bottom - top) // gap):
            for c in range((right - left) // gap):
                x, y = left + (c + 0.5) * (right - left) / ((right - left) // gap), top + (r + 0.5) * gap + 1
                t = max(0, 1 - math.hypot(x - fx, y - fy) / 74)
                s = 1.8 + 3.6 * t
                d.ellipse([x - s, y - s, x + s, y + s], fill=mix(DIM, HOT, t) + (round(130 + 125 * t),))
        d.rounded_rectangle([left - 12, top - 12, right + 12, bottom + 12], 26, outline=WARM + (150,), width=3)
        d.rounded_rectangle([right - 56, top - 2, right + 2, bottom + 2], 14, outline=WARM + (90,), width=2)
        glow = Image.new("RGBA", image.size, (0, 0, 0, 0))
        ImageDraw.Draw(glow).ellipse([fx - 34, fy - 34, fx + 34, fy + 34], fill=HOT + (170,))
        image.alpha_composite(glow.filter(ImageFilter.GaussianBlur(14)))
        ImageDraw.Draw(image).ellipse([fx - 19, fy - 19, fx + 19, fy + 19], fill=SAND + (255,))
        d = ImageDraw.Draw(image, "RGBA")
        for i in range(12):
            y, on = bottom - 6 - i * 20, i / 11 <= up + 0.02
            r = 7 if on else 4
            d.ellipse([720 - r, y - r, 720 + r, y + r], fill=(mix(WARM, HOT, i / 11) if on else DIM) + (255,))
    return card((840, 300), paint)


def gif(make, frames):
    """Rounded corners are done in the page itself, because GIF edges cannot be half transparent."""
    pictures = [make(i / frames) for i in range(frames)]
    sheet = Image.new("RGB", (840, 300 * 4))
    for i in range(4):
        sheet.paste(pictures[i * frames // 4], (0, 300 * i))
    palette = sheet.quantize(96, method=Image.MEDIANCUT)
    ready = [p.quantize(palette=palette, dither=Image.NONE) for p in pictures]
    out = io.BytesIO()
    ready[0].save(out, "GIF", save_all=True, append_images=ready[1:], duration=50, loop=0, optimize=False)
    return out.getvalue(), pictures


STYLE = """<meta charset="utf-8"><meta name="color-scheme" content="light dark"><style>
body { font-family: -apple-system, sans-serif; font-size: 13px; line-height: 1.5; margin: 4px 6px; color: #2a1d19; }
img { display: block; width: 100%; max-width: 420px; border-radius: 14px; margin-bottom: 14px; }
h2 { font-size: 21px; margin: 0 0 6px; } p { margin: 0 0 9px; } b { color: #c23420; }
@media (prefers-color-scheme: dark) { body { color: #f3e9e1; } b { color: #ff7a5e; } }
</style>"""


def page(name, picture, words):
    data = base64.b64encode(picture).decode()
    with open(f"packaging/resources/{name}.html", "w") as f:
        f.write(f'<html><head>{STYLE}</head><body>\n<img alt="" src="data:image/gif;base64,{data}">\n{words}\n</body></html>\n')


if __name__ == "__main__":
    background(False).save("packaging/resources/background.png", dpi=(144, 144), optimize=True)
    background(True).save("packaging/resources/background-dark.png", dpi=(144, 144), optimize=True)
    first, a = gif(hero, 60)
    second, b = gif(slide, 50)
    page("welcome", first, """<h2>Gimbal</h2>
<p>Sliders, buttons and a drawing area on your trackpad. They are there while you hold a key, and gone when you let go.</p>
<p>Gimbal goes in your Applications folder. It needs macOS 13 or later on an Intel Mac.</p>""")
    page("conclusion", second, """<h2>Hold, Then Slide</h2>
<p>Gimbal opens by itself and helps you with the one permission it needs.</p>
<p>After that, hold the <b>right &#8984; key</b> and slide a finger along the right edge of your trackpad.</p>""")
    with open("art/welcome.gif", "wb") as f:
        f.write(first)
    sheet = Image.new("RGB", (1270, 669), (70, 70, 70))
    for i, dark in enumerate((False, True)):
        sheet.paste(background(dark).resize((620, 418), Image.LANCZOS), (10 + 630 * i, 10))
    for i, picture in enumerate((a[38], b[18])):
        sheet.paste(picture.resize((620, 221), Image.LANCZOS), (10 + 630 * i, 438))
    sheet.save("art/installer-preview.png")
    print(len(first) // 1024, "KB welcome,", len(second) // 1024, "KB conclusion")
