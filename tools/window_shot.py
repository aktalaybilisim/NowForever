"""Cuts Now Forever's big window out of a capture of the game, for the READMEs: what lies outside its frame and its round
logo becomes see-through, so no piece of the world or of another window stays in the picture.

    python tools/window_shot.py <in> <out.png> <left> <top> <right> <bottom>

The four numbers are the frame's outer edges in the capture's pixels (the logo sticks out beyond the left and the top
ones). Blur the players' names first, with blur_names.ps1.
"""
import sys

from PIL import Image, ImageDraw

UNITS = 614.0  # the window's width in the game's own units (WIN.frameW in UI.lua)
CORNER = 4.5  # the frame's cut corners, in those units
LOGO = (25.7, 24.4, 29.9)  # the logo's round frame: its middle from the frame's top left corner, and its radius
SOFT = 4  # the shape is drawn this many times as large, for soft edges


def main(src, to, left, top, right, bottom):
    im = Image.open(src).convert("RGB")
    s = (right - left) / UNITS
    c = CORNER * s
    x, y, r = left + LOGO[0] * s, top + LOGO[1] * s, LOGO[2] * s
    shape = Image.new("L", (im.width * SOFT, im.height * SOFT), 0)
    draw = ImageDraw.Draw(shape)
    frame = ((left + c, top), (right - c, top), (right, top + c), (right, bottom - c), (right - c, bottom), (left + c, bottom),
             (left, bottom - c), (left, top + c))
    draw.polygon([(px * SOFT, py * SOFT) for px, py in frame], fill=255)
    draw.ellipse(((x - r) * SOFT, (y - r) * SOFT, (x + r) * SOFT, (y + r) * SOFT), fill=255)
    im.putalpha(shape.resize(im.size, Image.LANCZOS))
    im.crop((int(min(left, x - r)), int(min(top, y - r)), int(right) + 1, int(bottom) + 1)).save(to)


if __name__ == "__main__":
    if len(sys.argv) != 7:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2], *[float(n) for n in sys.argv[3:]])
