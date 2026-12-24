"""Draws the icon of Gimbal Cargo: a box made of dots, with an arrow out of it, on the same dark pad as Gimbal's own icon."""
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
rows = ["000010000", "000111000", "001010100", "110010011", "110010011", "111000111", "111111111", "111111111"]
gap = 70
x0, y0 = 512 - gap * 4, 512 - gap * 3.5
glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
dots = Image.new("RGBA", (W, W), (0, 0, 0, 0))
gd, dd = ImageDraw.Draw(glow), ImageDraw.Draw(dots)
for r, line in enumerate(rows):
    for c, on in enumerate(line):
        x, y = x0 + c * gap, y0 + r * gap
        # The arrow is lighter than the box.
        flap = on == "1" and r < 5 and 2 <= c <= 6
        size = 26 if on == "1" else 11
        color = (243, 233, 225) if flap else (lerp((229, 64, 43), (217, 138, 91), r / 7) if on == "1" else (84, 63, 55))
        dd.ellipse([(x - size) * S, (y - size) * S, (x + size) * S, (y + size) * S], fill=color + (255,))
        if on == "1" and not flap:
            gd.ellipse([(x - 40) * S, (y - 40) * S, (x + 40) * S, (y + 40) * S], fill=color + (90,))
icon = Image.alpha_composite(icon, glow.filter(ImageFilter.GaussianBlur(20 * S)))
icon = Image.alpha_composite(icon, dots)
edge = Image.new("RGBA", (W, W), (0, 0, 0, 0))
ImageDraw.Draw(edge).rounded_rectangle([102 * S, 102 * S, 922 * S, 922 * S], 184 * S, outline=(255, 255, 255, 46), width=4 * S)
Image.alpha_composite(icon, edge).resize((N, N), Image.LANCZOS).save("art/cargo.png")
