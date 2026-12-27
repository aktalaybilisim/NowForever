"""Now Forever logo in the Forever addon family style (Navigator / Portal / Docks / Dungeon Book Forever): NOW above, the
glowing blue-gold medallion with a golden pocket watch in the center, FOREVER below.

    python tools/make_logo.py

Outputs:
    media/NowForever_logo.png       800x800 full logo
    media/NowForever_logo-400.png   400x400 logo
    NowForever/Media/Logo.tga       128x128 in-game icon (uncompressed 32-bit BGRA TGA)
    media/icon_preview.png          256x256 icon preview
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "media")
S = 4
W = 400 * S
FONTS = os.path.join(os.environ.get("WINDIR", r"C:\Windows"), "Fonts")
CX, CY, R = 200, 206, 104


def P(v):
    return v * S


def font(name, size):
    path = os.path.join(FONTS, name)
    if not os.path.exists(path):
        path = os.path.join(FONTS, "georgiab.ttf")
    return ImageFont.truetype(path, round(P(size)))


def solid(color):
    return Image.new("RGB", (W, W), color)


def vgrad(stops, top, bottom):
    img = Image.new("RGB", (1, W))
    for y in range(W):
        t = 0.0 if y <= top else 1.0 if y >= bottom else (y - top) / (bottom - top)
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if p0 <= t <= p1:
                k = (t - p0) / (p1 - p0) if p1 > p0 else 0
                img.putpixel((0, y), tuple(round(a + (b - a) * k) for a, b in zip(c0, c1)))
                break
    return img.resize((W, W), Image.NEAREST)


def radial(center, radius, inner, outer, power=1.0):
    small = 256
    img = Image.new("RGB", (small, small))
    px = img.load()
    cx, cy, rr = center[0] / 400 * small, center[1] / 400 * small, radius / 400 * small
    for y in range(small):
        for x in range(small):
            t = min(1.0, math.hypot(x - cx, y - cy) / rr) ** power
            px[x, y] = tuple(round(a + (b - a) * t) for a, b in zip(inner, outer))
    return img.resize((W, W), Image.BICUBIC)


def circle(r, cx=CX, cy=CY):
    m = Image.new("L", (W, W), 0)
    ImageDraw.Draw(m).ellipse((P(cx - r), P(cy - r), P(cx + r), P(cy + r)), fill=255)
    return m


def ring(r_out, r_in, cx=CX, cy=CY):
    return ImageChops.subtract(circle(r_out, cx, cy), circle(r_in, cx, cy))


def grow(mask, px):
    return (
        mask.filter(ImageFilter.GaussianBlur(P(px) / 2))
        .point(lambda v: 255 if v > 24 else 0)
        .filter(ImageFilter.GaussianBlur(S / 2))
    )


def blur(mask, px):
    return mask.filter(ImageFilter.GaussianBlur(P(px)))


def put(base, mask, fill, opacity=255):
    if opacity < 255:
        mask = mask.point(lambda v: v * opacity // 255)
    base.paste(fill if isinstance(fill, Image.Image) else solid(fill), (0, 0), mask)


def glow(base, mask, color, strength=1.0):
    layer = Image.new("RGB", (W, W), (0, 0, 0))
    layer.paste(solid(color), (0, 0), mask.point(lambda v: min(255, int(v * strength))))
    return ImageChops.screen(base, layer)


def drop_shadow(base, mask, dy=4, size=5, opacity=190):
    sh = ImageChops.offset(blur(mask, size), 0, round(P(dy)))
    put(base, sh, (0, 0, 0), opacity)


# ---------------- Background & Forever medallion ----------------
img = radial((200, 190), 300, (44, 34, 48), (6, 6, 9), power=1.2)
img = glow(img, blur(circle(R + 30), 26), (34, 96, 170), 0.55)

drop_shadow(img, circle(R + 2), dy=6, size=8, opacity=200)
img = glow(img, blur(ring(R + 6, R - 8), 7), (90, 185, 255), 1.0)
put(img, circle(R + 1), (12, 18, 36))
put(img, ring(R + 1, R - 2), vgrad([(0, (255, 238, 176)), (1, (140, 92, 26))], P(CY - R), P(CY + R)))
put(
    img,
    ring(R - 2, R - 15),
    vgrad([(0, (206, 236, 255)), (0.4, (96, 158, 236)), (1, (24, 52, 118))], P(CY - R), P(CY + R)),
)
img = glow(img, blur(ring(R - 4, R - 13), 2), (96, 190, 255), 0.6)

# Golden studs around the medallion ring
dots = Image.new("L", (W, W), 0)
dd = ImageDraw.Draw(dots)
for i in range(16):
    a = math.radians(i * 22.5)
    x, y = CX + (R - 8.5) * math.cos(a), CY + (R - 8.5) * math.sin(a)
    big = 3.8 if i % 4 == 0 else 2.2
    dd.polygon(
        [
            (P(x + big * math.cos(a)), P(y + big * math.sin(a))),
            (P(x - big * 0.6 * math.sin(a)), P(y + big * 0.6 * math.cos(a))),
            (P(x - big * math.cos(a)), P(y - big * math.sin(a))),
            (P(x + big * 0.6 * math.sin(a)), P(y - big * 0.6 * math.cos(a))),
        ],
        fill=255,
    )
put(img, grow(dots, 1), (40, 24, 6))
put(img, dots, vgrad([(0, (255, 240, 180)), (1, (196, 140, 50))], P(CY - R), P(CY + R)))
put(img, ring(R - 15, R - 19), vgrad([(0, (255, 236, 170)), (1, (150, 100, 30))], P(CY - R), P(CY + R)))

# The deep blue disc
put(img, circle(R - 19), radial((CX, CY - 18), R - 10, (54, 108, 178), (12, 22, 52), power=0.95))
img = glow(img, blur(ring(R - 19, R - 27), 3), (110, 200, 255), 0.72)

# Light behind the watch
img = glow(img, blur(circle(70, CX, CY), 16), (120, 190, 255), 0.55)


# ---------------- The pocket watch ----------------
def poly_mask(pts):
    m = Image.new("L", (W, W), 0)
    ImageDraw.Draw(m).polygon([(P(x), P(y)) for (x, y) in pts], fill=255)
    return m


def box_mask(x0, y0, x1, y1, r=0):
    m = Image.new("L", (W, W), 0)
    ImageDraw.Draw(m).rounded_rectangle((P(x0), P(y0), P(x1), P(y1)), radius=P(r), fill=255)
    return m


def hand(angle, length, back, wide, cx, cy):
    """A tapered hand; angle in degrees clockwise from 12 o'clock."""
    a = math.radians(angle - 90)
    ux, uy = math.cos(a), math.sin(a)
    px, py = -uy, ux
    return poly_mask([
        (cx - ux * back + px * wide * 0.6, cy - uy * back + py * wide * 0.6),
        (cx + ux * length * 0.72 + px * wide, cy + uy * length * 0.72 + py * wide),
        (cx + ux * length, cy + uy * length),
        (cx + ux * length * 0.72 - px * wide, cy + uy * length * 0.72 - py * wide),
        (cx - ux * back - px * wide * 0.6, cy - uy * back - py * wide * 0.6),
    ])


GOLD = [(0, (255, 246, 196)), (0.45, (240, 190, 84)), (1, (150, 92, 24))]
WX, WY, WR = CX, CY + 12, 60  # the watch's middle and its case

# The bow and the crown above the case
bow = ring(15, 9.5, WX, WY - WR - 22)
crown = box_mask(WX - 11, WY - WR - 13, WX + 11, WY - WR - 2, 3)
stem = box_mask(WX - 6, WY - WR - 4, WX + 6, WY - WR + 6, 1)
case = circle(WR, WX, WY)
whole = ImageChops.lighter(ImageChops.lighter(bow, crown), ImageChops.lighter(stem, case))
drop_shadow(img, whole, dy=7, size=7, opacity=230)
put(img, grow(whole, 3.2), (38, 18, 4))
put(img, bow, vgrad(GOLD, P(WY - WR - 37), P(WY - WR - 7)))
put(img, stem, vgrad([(0, (206, 150, 56)), (1, (140, 88, 24))], P(WY - WR - 4), P(WY - WR + 6)))
put(img, crown, vgrad(GOLD, P(WY - WR - 13), P(WY - WR - 2)))
ridges = Image.new("L", (W, W), 0)
rd = ImageDraw.Draw(ridges)
for x in (-6, -2, 2, 6):
    rd.line([(P(WX + x), P(WY - WR - 12)), (P(WX + x), P(WY - WR - 3))], fill=255, width=round(P(1.2)))
put(img, ImageChops.multiply(ridges, crown), (120, 70, 16), 220)

# The case: a gold rim, a darker groove, the cream dial
put(img, case, vgrad(GOLD, P(WY - WR), P(WY + WR)))
put(img, ImageChops.subtract(case, ImageChops.offset(case, 0, round(P(2.2)))), (255, 255, 236), 170)
put(img, ring(WR - 8, WR - 11, WX, WY), vgrad([(0, (110, 62, 14)), (1, (206, 150, 56))], P(WY - WR), P(WY + WR)))
dial = circle(WR - 11, WX, WY)
put(img, dial, radial((WX - 8, WY - 14), WR + 6, (255, 252, 236), (222, 192, 138), power=1.1))
put(img, ImageChops.multiply(blur(ring(WR - 9, WR - 16, WX, WY), 2.5), dial), (120, 80, 30), 150)

# Hour marks: longer at 12, 3, 6 and 9
marks = Image.new("L", (W, W), 0)
md = ImageDraw.Draw(marks)
for i in range(12):
    a = math.radians(i * 30 - 90)
    r0 = WR - (24 if i % 3 == 0 else 20)
    md.line([(P(WX + r0 * math.cos(a)), P(WY + r0 * math.sin(a))), (P(WX + (WR - 15) * math.cos(a)), P(WY + (WR - 15) * math.sin(a)))],
            fill=255, width=round(P(3.4 if i % 3 == 0 else 1.8)))
put(img, marks, (74, 42, 14))

# The hands at ten past ten, and a red one for the seconds
STEEL = [(0, (64, 120, 196)), (1, (16, 38, 92))]
for angle, length, wide in ((304, 27, 4.2), (62, 39, 3.4)):
    h = hand(angle, length, 6, wide, WX, WY)
    put(img, ImageChops.offset(blur(h, 1.2), round(P(1.2)), round(P(1.8))), (60, 36, 10), 120)
    put(img, grow(h, 1.1), (10, 20, 50))
    put(img, h, vgrad(STEEL, P(WY - 40), P(WY + 20)))
sec = hand(196, 36, 10, 1.1, WX, WY)
put(img, sec, (206, 40, 34))
for size, fill in ((7.5, (44, 20, 4)), (6, vgrad(GOLD, P(WY - 6), P(WY + 6))), (3.2, vgrad([(0, (238, 255, 255)), (1, (40, 150, 232))], P(WY - 3), P(WY + 3)))):
    put(img, circle(size, WX, WY), fill)

# Light on the glass
shine = ImageChops.multiply(blur(ring(WR - 14, WR - 24, WX, WY), 1.5), poly_mask([(WX - 70, WY - 70), (WX + 6, WY - 70), (WX - 70, WY + 6)]))
put(img, shine, (255, 255, 255), 120)

# Sparks on the disc, as in the family's other logos
spark = Image.new("L", (W, W), 0)
sd = ImageDraw.Draw(spark)
for (x, y, r) in [(124, 176, 1.7), (279, 172, 1.6), (119, 236, 1.4), (282, 232, 1.7)]:
    sd.ellipse((P(x - r), P(y - r), P(x + r), P(y + r)), fill=255)
img = glow(img, blur(spark, 1.8), (200, 240, 255), 1.5)
img = glow(img, spark, (255, 255, 255), 1.0)

emblem = img.copy()

# ---------------- Titles (NOW / FOREVER) ----------------
TITLE_FONT = "FELIXTI.TTF"
WEIGHT = 1.2
SPACING = 3


def title(base, word, baseline, big, small, max_width=376):
    stroke = round(P(WEIGHT))
    while True:
        fb, fs = font(TITLE_FONT, big), font(TITLE_FONT, small)
        width = 0.0
        for i, ch in enumerate(word):
            prev_sp = (i == 0 or word[i - 1] == " ")
            f = fb if prev_sp and ch != " " else fs
            width += f.getlength(ch) + (P(SPACING) if i < len(word) - 1 else 0)
        width += 2 * stroke
        if width <= P(max_width):
            break
        big, small = big * 0.97, small * 0.97
    m = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(m)
    x = (W - width) / 2 + stroke
    for i, ch in enumerate(word):
        prev_sp = (i == 0 or word[i - 1] == " ")
        f = fb if prev_sp and ch != " " else fs
        if ch != " ":
            d.text((x, P(baseline)), ch, font=f, fill=255, anchor="ls", stroke_width=stroke, stroke_fill=255)
        x += f.getlength(ch) + P(SPACING)
    cap_top = P(baseline) + fb.getbbox(word[0], anchor="ls")[1]
    outer = grow(m, 5)
    drop_shadow(base, outer, dy=4, size=4, opacity=230)
    put(base, outer, (26, 14, 4))
    put(base, grow(m, 2.2), vgrad([(0, (255, 226, 140)), (1, (120, 74, 18))], cap_top, P(baseline)))
    fill = vgrad(
        [(0, (255, 252, 226)), (0.42, (250, 214, 110)), (0.55, (214, 156, 52)), (1, (150, 90, 22))],
        cap_top,
        P(baseline),
    )
    put(base, m, fill)
    shine = ImageChops.subtract(m, ImageChops.offset(m, 0, round(P(1.6))))
    put(base, shine, (255, 255, 240), 150)


title(img, "NOW", 112, 64, 56)
title(img, "FOREVER", 362, 62, 54)

os.makedirs(MEDIA, exist_ok=True)
img.resize((800, 800), Image.LANCZOS).save(os.path.join(MEDIA, "NowForever_logo.png"), optimize=True)
img.resize((400, 400), Image.LANCZOS).save(os.path.join(MEDIA, "NowForever_logo-400.png"), optimize=True)


def write_tga(path, image):
    rgba = image.convert("RGBA")
    w, h = rgba.size
    header = bytearray(18)
    header[2] = 2
    header[12:14] = w.to_bytes(2, "little")
    header[14:16] = h.to_bytes(2, "little")
    header[16] = 32
    header[17] = 0x28
    r, g, b, a = rgba.split()
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(bytes(header) + Image.merge("RGBA", (b, g, r, a)).tobytes())


half = R + 16
box = tuple(round(P(v)) for v in (CX - half, CY - half - 4, CX + half, CY + half - 4))
icon = emblem.crop(box).resize((128, 128), Image.LANCZOS)
write_tga(os.path.join(ROOT, "NowForever", "Media", "Logo.tga"), icon)
icon.resize((256, 256), Image.NEAREST).save(os.path.join(MEDIA, "icon_preview.png"))
print("ok: generated NowForever logo and Media/Logo.tga")
