"""Draws assets/icon.png (run by hand when the icon changes; needs Pillow)."""
from PIL import Image, ImageDraw, ImageFilter

S = 4  # supersampling
def box(x0, y0, x1, y1):
    return [x0 * S, y0 * S, x1 * S, y1 * S]

size = (1024 * S, 1024 * S)
mask = Image.new("L", size, 0)
ImageDraw.Draw(mask).rounded_rectangle(box(100, 100, 924, 924), 186 * S, fill=255)

# Light background with a soft vertical gradient.
column = Image.new("RGB", (1, 1024))
for y in range(1024):
    t = min(1, max(0, (y - 100) / 824))
    column.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip((250, 251, 253), (214, 221, 233))))
art = column.resize(size).convert("RGBA")

def notch(draw, grow, colour):
    draw.rounded_rectangle(box(292 - grow, 20, 732 + grow, 292 + grow), (66 + grow) * S, fill=colour)

# Blue to violet glow around the notch, the colours of music and a working agent.
glow = Image.new("RGBA", size, (0, 122, 255, 0))  # same hue, so the blur has no grey edge
d = ImageDraw.Draw(glow)
notch(d, 34, (0, 122, 255, 255))
right = Image.new("RGBA", size, (142, 92, 247, 0))
notch(ImageDraw.Draw(right), 34, (142, 92, 247, 255))
ramp = Image.linear_gradient("L").rotate(90).resize(size)
glow = Image.composite(right, glow, ramp).filter(ImageFilter.GaussianBlur(26 * S))
art.alpha_composite(glow)

d = ImageDraw.Draw(art)
notch(d, 0, (14, 14, 16, 255))

# The panel below the notch: a shadow, a white card and equaliser bars.
shadow = Image.new("RGBA", size, (0, 0, 0, 0))
ImageDraw.Draw(shadow).rounded_rectangle(box(232, 404, 792, 794), 84 * S, fill=(40, 50, 80, 80))
art.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(22 * S)))
d = ImageDraw.Draw(art)
d.rounded_rectangle(box(232, 386, 792, 776), 84 * S, fill=(255, 255, 255, 255))
colours = [(0, 122, 255), (66, 111, 251), (104, 101, 249), (142, 92, 247)]
for i, (height, colour) in enumerate(zip([130, 236, 180, 100], colours)):
    x = 322 + i * 108
    d.rounded_rectangle(box(x, 581 - height // 2, x + 56, 581 + height // 2), 28 * S, fill=colour + (255,))

out = Image.new("RGBA", size, (0, 0, 0, 0))
out.paste(art, (0, 0), mask)
out.resize((1024, 1024), Image.LANCZOS).save("assets/icon.png")
