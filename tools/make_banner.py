#!/usr/bin/env python3
"""Generates module/banner.png (1280x640). Pure Pillow, no external artwork, no Samsung logo.
Fonts: Poppins (SIL OFL). Usage: python3 tools/make_banner.py [output.png]"""
import sys, os, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H, S = 1280, 640, 2                    # final size, supersampling factor
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "module", "banner.png")
FONT_DIRS = ["/usr/share/fonts/truetype/google-fonts", "/usr/share/fonts/truetype/poppins", "."]

def font(name, size):
    for d in FONT_DIRS:
        p = os.path.join(d, name)
        if os.path.exists(p):
            return ImageFont.truetype(p, size * S)
    sys.exit(f"font {name} not found in {FONT_DIRS}")

def lerp(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

img = Image.new("RGB", (W * S, H * S))
px = img.load()
c1, c2, c3 = (8, 14, 32), (14, 40, 78), (10, 98, 112)            # navy -> blue -> teal
for y in range(H * S):
    for x in range(0, W * S):
        t = (x / (W * S)) * 0.75 + (y / (H * S)) * 0.25
        px[x, y] = lerp(c1, c2, t / 0.6) if t < 0.6 else lerp(c2, c3, (t - 0.6) / 0.4)

# soft glow behind the icon
glow = Image.new("RGB", img.size, (0, 0, 0))
gd = ImageDraw.Draw(glow)
cx, cy = 985 * S, 320 * S
for r in range(330 * S, 0, -6 * S):
    k = (1 - r / (330 * S)) ** 2
    gd.ellipse([cx - r, cy - r, cx + r, cy + r], fill=lerp((0, 0, 0), (28, 150, 170), k * 0.55))
img = Image.blend(img, Image.composite(glow, img, glow.convert("L")), 0.9)

d = ImageDraw.Draw(img, "RGBA")

# faint dot grid
for gx in range(40, W, 40):
    for gy in range(40, H, 40):
        d.ellipse([(gx - 1) * S, (gy - 1) * S, (gx + 1) * S, (gy + 1) * S], fill=(255, 255, 255, 18))

# ---- phone with shield + gauge (right)
px0, py0, pw, ph = 985 - 125, 320 - 235, 250, 470
def rr(box, rad, **kw): d.rounded_rectangle([v * S for v in box], radius=rad * S, **kw)
rr((px0 + 10, py0 + 14, px0 + pw + 10, py0 + ph + 14), 44, fill=(0, 0, 0, 70))          # shadow
rr((px0, py0, px0 + pw, py0 + ph), 44, fill=(16, 24, 44, 255), outline=(120, 200, 220, 255), width=4 * S)
rr((px0 + 14, py0 + 14, px0 + pw - 14, py0 + ph - 14), 32, fill=(9, 16, 34, 255))
d.rounded_rectangle([(985 - 34) * S, (py0 + 24) * S, (985 + 34) * S, (py0 + 36) * S], radius=6 * S, fill=(40, 56, 88, 255))
# gauge ring
gcx, gcy, gr = 985, py0 + 190, 78
for i, (a0, a1, col) in enumerate([(130, 405, (35, 60, 92, 255))]):
    d.arc([(gcx - gr) * S, (gcy - gr) * S, (gcx + gr) * S, (gcy + gr) * S], a0, a1, fill=col, width=16 * S)
d.arc([(gcx - gr) * S, (gcy - gr) * S, (gcx + gr) * S, (gcy + gr) * S], 130, 360, fill=(64, 224, 190, 255), width=16 * S)
# shield + check
sx, sy = gcx, gcy
shield = [(sx - 34, sy - 30), (sx, sy - 44), (sx + 34, sy - 30), (sx + 30, sy + 14), (sx, sy + 42), (sx - 30, sy + 14)]
d.polygon([(x * S, y * S) for x, y in shield], fill=(64, 224, 190, 255))
d.line([((sx - 15) * S, sy * S), ((sx - 3) * S, (sy + 13) * S), ((sx + 18) * S, (sy - 12) * S)], fill=(9, 16, 34, 255), width=8 * S, joint="curve")
# list rows
for i, wfrac in enumerate([0.78, 0.6, 0.7]):
    y0 = py0 + 318 + i * 42
    d.rounded_rectangle([(px0 + 34) * S, y0 * S, (px0 + 34 + 32) * S, (y0 + 28) * S], radius=8 * S, fill=(64, 224, 190, 255 if i == 0 else 140))
    d.rounded_rectangle([(px0 + 78) * S, (y0 + 6) * S, (px0 + 78 + int(130 * wfrac)) * S, (y0 + 22) * S], radius=6 * S, fill=(70, 92, 130, 255))

# ---- text (left)
white, soft, accent = (255, 255, 255, 255), (176, 196, 222, 255), (64, 224, 190, 255)
tag = font("Poppins-Medium.ttf", 22)
tag_w = d.textlength("SYSTEMLESS MODULE", font=tag) / S
d.rounded_rectangle([72 * S, 118 * S, (72 + tag_w + 40) * S, 158 * S], radius=20 * S, fill=(64, 224, 190, 40), outline=accent, width=2 * S)
d.text((92 * S, 124 * S), "SYSTEMLESS MODULE", font=tag, fill=accent)
d.text((72 * S, 178 * S), "Smart Manager", font=font("Poppins-Bold.ttf", 84), fill=white)
d.text((72 * S, 272 * S), "CN", font=font("Poppins-Bold.ttf", 84), fill=accent)
d.text((72 * S, 394 * S), "Samsung One UI 9  \u2022  CHC build", font=font("Poppins-Regular.ttf", 32), fill=soft)

chips, x = ["Magisk", "KernelSU", "APatch"], 72
cf = font("Poppins-Medium.ttf", 22)
for label in chips:
    tw = d.textlength(label, font=cf) / S
    d.rounded_rectangle([x * S, 468 * S, (x + tw + 36) * S, 512 * S], radius=22 * S, fill=(255, 255, 255, 22), outline=(255, 255, 255, 90), width=2 * S)
    d.text(((x + 18) * S, 474 * S), label, font=cf, fill=white)
    x += tw + 36 + 14
d.text((72 * S, 556 * S), "github.com/toastinitiatives/smartmanager-cn", font=font("Poppins-Regular.ttf", 20), fill=(140, 162, 190, 255))

img = img.resize((W, H), Image.LANCZOS)
os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
img.save(OUT, optimize=True)
print("wrote", OUT, os.path.getsize(OUT), "bytes")
