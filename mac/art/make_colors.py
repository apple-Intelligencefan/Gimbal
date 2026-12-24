"""Draws the icon of Gimbal Colors: a drop of dots in every color, on the same dark pad as Gimbal's own icon."""
import colorsys
from PIL import Image, ImageDraw, ImageFilter

N, S = 1024, 2
W = N * S


def lerp(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


icon = Image.new("RGBA", (W, W), (0, 0, 0, 0))
mask = Image.new("L", (W, W), 0)
ImageDraw.Draw(mask).rounded_rectangle([100 * S, 100 * S, 924 * S, 924 * S], 186 * S, fill=255)
shade = Image.new("RGBA", (W, W))
d = ImageDraw.Draw(shade)
for y in range(W):
    d.line([(0, y), (W, y)], fill=lerp((46, 31, 27), (13, 9, 8), min(1, max(0, (y / S - 100) / 824))) + (255,))
icon.paste(shade, (0, 0), mask)
rows = ["000010000", "000111000", "000111000", "001111100", "011111110", "011111110", "011111110", "001111100"]
gap = 72
x0, y0 = 512 - gap * 4, 512 - gap * 3.5
glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
dots = Image.new("RGBA", (W, W), (0, 0, 0, 0))
gd, dd = ImageDraw.Draw(glow), ImageDraw.Draw(dots)
for r, line in enumerate(rows):
    for c, on in enumerate(line):
        x, y = x0 + c * gap, y0 + r * gap
        size = 27 if on == "1" else 11
        # Red at the top, and around through copper, green and blue to pink.
        rgb = colorsys.hsv_to_rgb(((r * 0.105 + (c - 4) * 0.03) + 0.01) % 1, 0.74, 0.93)
        color = tuple(round(v * 255) for v in rgb) if on == "1" else (84, 63, 55)
        dd.ellipse([(x - size) * S, (y - size) * S, (x + size) * S, (y + size) * S], fill=color + (255,))
        if on == "1":
            gd.ellipse([(x - 42) * S, (y - 42) * S, (x + 42) * S, (y + 42) * S], fill=color + (90,))
icon = Image.alpha_composite(icon, glow.filter(ImageFilter.GaussianBlur(20 * S)))
icon = Image.alpha_composite(icon, dots)
edge = Image.new("RGBA", (W, W), (0, 0, 0, 0))
ImageDraw.Draw(edge).rounded_rectangle([102 * S, 102 * S, 922 * S, 922 * S], 184 * S, outline=(255, 255, 255, 46), width=4 * S)
Image.alpha_composite(icon, edge).resize((N, N), Image.LANCZOS).save("art/colors.png")
