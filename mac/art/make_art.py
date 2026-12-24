"""Draws Gimbal's own icon: a dark pad of dots with one lit arc, the swing of a gimbal."""
import math
from PIL import Image, ImageDraw, ImageFilter

N = 1024
S = 2
W = N * S


def lerp(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def rounded(box, r, fill):
    layer = Image.new("L", (W, W), 0)
    ImageDraw.Draw(layer).rounded_rectangle([v * S for v in box], r * S, fill=fill)
    return layer


icon = Image.new("RGBA", (W, W), (0, 0, 0, 0))
mask = rounded((100, 100, 924, 924), 186, 255)
shade = Image.new("RGBA", (W, W))
d = ImageDraw.Draw(shade)
for y in range(W):
    d.line([(0, y), (W, y)], fill=lerp((46, 31, 27), (13, 9, 8), min(1, max(0, (y / S - 100) / 824))) + (255,))
icon.paste(shade, (0, 0), mask)

dots = Image.new("RGBA", (W, W), (0, 0, 0, 0))
glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
dd, gd = ImageDraw.Draw(dots), ImageDraw.Draw(glow)
cx = cy = 512
ring = 268
count, gap = 7, 104
first = 512 - gap * 3


def spot(x, y, size, color, halo):
    box = [(x - size) * S, (y - size) * S, (x + size) * S, (y + size) * S]
    dd.ellipse(box, fill=color + (255,))
    if halo:
        g = size * 1.45
        gd.ellipse([(x - g) * S, (y - g) * S, (x + g) * S, (y + g) * S], fill=color + (150,))


for r in range(count):
    for c in range(count):
        x, y = first + c * gap, first + r * gap
        far = math.hypot(x - cx, y - cy)
        # Leave room around the arc and the middle, so they read clearly when small.
        if far < 90 or abs(far - ring) < 62:
            continue
        spot(x, y, 13, (84, 63, 55), False)
steps = 13
for i in range(steps):
    t = i / (steps - 1)
    angle = math.radians(200 - 250 * t)
    spot(cx + ring * math.cos(angle), cy - ring * math.sin(angle), 17 + 19 * t,
         lerp((217, 138, 91), (229, 64, 43), t), True)
spot(cx, cy, 62, (243, 233, 225), False)
glow = glow.filter(ImageFilter.GaussianBlur(20 * S))
icon.alpha_composite(glow)
icon.alpha_composite(dots)
edge = ImageDraw.Draw(icon)
edge.rounded_rectangle([103 * S, 103 * S, 921 * S, 921 * S], 183 * S, outline=(217, 138, 91, 120), width=5 * S)
icon.putalpha(Image.composite(icon.getchannel("A"), Image.new("L", (W, W), 0), mask))
icon = icon.resize((N, N), Image.LANCZOS)
icon.save("art/icon.png")

small = Image.new("RGB", (620, 200), (24, 18, 17))
x = 20
for size in (160, 128, 64, 32, 16):
    s = icon.resize((size, size), Image.LANCZOS)
    small.paste(s, (x, 100 - size // 2), s)
    x += size + 24
small.save("art/preview.png")
