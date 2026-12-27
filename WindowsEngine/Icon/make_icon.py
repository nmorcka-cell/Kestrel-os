#!/usr/bin/env python3
"""Draws Casement's icon: an arched window with one side open to a lit evening."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

S, K = 1024, 3
W = S * K
img = Image.new("RGB", (W, W))
d = ImageDraw.Draw(img)
top, bottom = (24, 34, 54), (10, 15, 26)
for y in range(W):
    t = y / W
    d.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)))

def k(*p): return [v * K for v in p]

# The opening: an arch filled with light.
x0, y0, x1, y1 = 262, 200, 762, 824
light = Image.new("RGB", (W, W))
ld = ImageDraw.Draw(light)
for y in range(W):
    t = min(1, max(0, (y / K - y0) / (y1 - y0)))
    ld.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip((255, 205, 120), (232, 112, 58))))
mask = Image.new("L", (W, W), 0)
md = ImageDraw.Draw(mask)
md.pieslice(k(x0, y0, x1, y0 + (x1 - x0)), 180, 360, fill=255)
md.rectangle(k(x0, y0 + (x1 - x0) / 2, x1, y1), fill=255)
glow = mask.filter(ImageFilter.GaussianBlur(70 * K)).point(lambda v: int(v * 0.45))
img.paste(light, (0, 0), glow)
img.paste(light, (0, 0), mask)
d = ImageDraw.Draw(img)

# The frame.
frame = (238, 232, 220)
w = 30 * K
d.arc(k(x0 - 15, y0 - 15, x1 + 15, y0 + (x1 - x0) + 15), 180, 360, fill=frame, width=w)
mid = y0 + (x1 - x0) / 2
d.rectangle(k(x0 - 15, mid, x0 + 15, y1), fill=frame)
d.rectangle(k(x1 - 15, mid, x1 + 15, y1), fill=frame)
d.rounded_rectangle(k(x0 - 60, y1 - 6, x1 + 60, y1 + 38), 14 * K, fill=frame)

# The right side, swung open toward us.
leaf = [(x1 - 4, mid - 120), (900, mid - 40), (900, y1 + 74), (x1 - 4, y1 - 16)]
d.polygon([(a * K, b * K) for a, b in leaf], fill=(58, 82, 118))
d.line([(a * K, b * K) for a, b in leaf + leaf[:1]], fill=frame, width=22 * K, joint="curve")
d.line(k(x1, (mid + y1) / 2 - 80, 900, (mid + y1) / 2 + 20), fill=frame, width=14 * K)

d.ellipse(k(x1 - 15, mid - 131, x1 + 7, mid - 109), fill=frame)

# A prompt on the sill of the light.
ink = (62, 28, 18)
d.line(k(352, 520, 424, 584, 352, 648), fill=ink, width=34 * K, joint="curve")
for x, y in ((352, 520), (424, 584), (352, 648)):
    d.ellipse(k(x - 17, y - 17, x + 17, y + 17), fill=ink)
d.rounded_rectangle(k(456, 632, 580, 664), 16 * K, fill=ink)
img.resize((S, S), Image.LANCZOS).save("AppIcon-1024.png", optimize=True)

# Kestrel's own icon for the setup page: the same window, and its Dark style
# version on a clear background.
kestrel = Path(__file__).resolve().parents[2] / "LiveContainerSwiftUI/Kestrel/Icons"
if kestrel.is_dir():
    img.resize((360, 360), Image.LANCZOS).save(kestrel / "KArt-casement.png", optimize=True)
    shape = mask.copy()
    sd = ImageDraw.Draw(shape)
    sd.arc(k(x0 - 15, y0 - 15, x1 + 15, y0 + (x1 - x0) + 15), 180, 360, fill=255, width=w)
    sd.rectangle(k(x0 - 15, mid, x0 + 15, y1), fill=255)
    sd.rectangle(k(x1 - 15, mid, x1 + 15, y1), fill=255)
    sd.rounded_rectangle(k(x0 - 60, y1 - 6, x1 + 60, y1 + 38), 14 * K, fill=255)
    points = [(a * K, b * K) for a, b in leaf]
    sd.polygon(points, fill=255)
    sd.line(points + points[:1], fill=255, width=22 * K, joint="curve")
    sd.ellipse(k(x1 - 15, mid - 131, x1 + 7, mid - 109), fill=255)
    clear = img.convert("RGBA")
    clear.putalpha(shape)
    clear.resize((360, 360), Image.LANCZOS).save(kestrel / "KArt-casement-fg.png", optimize=True)
