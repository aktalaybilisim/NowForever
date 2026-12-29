"""Now Forever's picture cards (CurseForge page and gallery): 1120x560. See gallery.py here and store-page.md in the
wow-addon skill.

    python tools/gallery/cards.py [02 05]

Every window is a crop of the user's own screenshots, or of a capture of their game; src/ keeps the crops. No player's
name may be in one: the names of the Wanted list and of the casters under the blows are blurred. Not made yet, because no
picture shows them: 03 rares, 04 gathered, 07 warnings.
"""
import os
import sys

sys.dont_write_bytecode = True
from PIL import Image, ImageFilter

import game_art
from gallery import NOTE, ROOT, SHOTS, SRC, Film, card, crop, mouse, part, path, red, render, scene


# ---- crops: a screenshot's stamp, then (left, top, right, bottom) in its pixels -------------------------------------
crop("122726_220110", (994, 243, 1306, 339), "hud")  # the small window, alone

# Only src/ has these:
# - sessions.png, wanted.png, recap.png, settings.png: the big window's four pages, captured from the running game on
#   2026-12-28 (679 px wide, the screen's own pixels), cut below the title bar, whose version number grows old. The names of
#   the Wanted list and the casters under the blows are smeared with tools/blur_names.ps1. Wanted leaves out the empty middle
#   of its page (the list above, the foot below, faded into each other), so that both fit a card.
# - xp.png: the small window with the mouse over XP, from a picture the user pasted on 2026-12-27 (a name plate beside it
#   smeared).
# - hud_now.png, hud_fold.png, clock.png: the small window whole, folded to its top row and shrunk to the clock (the mouse
#   on it), captured from the running game on 2026-12-30 one after the other. The game's buff timers stood behind the
#   tooltip's first line and showed through it: painted over with the tooltip's own colour. The character was level 60 and
#   had looted nothing, so XP and money are 0: take the three again in a session that earned something.
PAGE = 580 / 679.0  # a page in a card 612 wide with its frame

# Scenes with nothing but the character: it stands at x 778 of the card
for stamp, box, name in (("122726_140838", (688, 345, 1193, 715), "ashenvale"), ("122726_140218", (688, 345, 1193, 715), "ashenvale2")):
    to = os.path.join(SRC, name + ".jpg")
    if os.path.exists(SHOTS % stamp):
        im = Image.open(SHOTS % stamp).convert("RGB").crop(box)
        im.resize((1515, 1110), Image.LANCZOS).filter(ImageFilter.UnsharpMask(2, 60, 2)).save(to, quality=92, optimize=True)
scene("122726_140838", (0, 150, 850, 628), "bg_ashenvale")


def edit_box(name, kind):
    """The game's own Edit Mode box, blue ("highlight") or yellow ("selected"), as one picture for border-image"""
    to = os.path.join(SRC, name + ".png")
    if os.path.exists(to):
        return
    game = game_art.Casc("wowf")
    of = game_art.atlases(game)

    def piece(n):
        f, *box = of[n % ("editmode-actionbar-%s-nineslice" % kind)]
        return game_art.picture(game.get(f)).crop(box)

    out, corner = Image.new("RGBA", (48, 48)), piece("%s-corner")
    for x, y, im in ((0, 0, corner), (32, 0, corner.transpose(Image.FLIP_LEFT_RIGHT)), (0, 32, corner.transpose(Image.FLIP_TOP_BOTTOM)),
                     (32, 32, corner.transpose(Image.ROTATE_180)), (16, 0, piece("_%s-edgetop")), (16, 32, piece("_%s-edgebottom")),
                     (0, 16, piece("!%s-edgeleft")), (32, 16, piece("!%s-edgeright")), (16, 16, piece("%s-center"))):
        out.paste(im, (x, y))
    os.makedirs(SRC, exist_ok=True)
    out.save(to)


edit_box("edit_blue", "highlight")
edit_box("edit_yellow", "selected")


# ---- parts ---------------------------------------------------------------------------------------------------------
def view(name, x, y, w, h, at=(0, 0), zoom=1.0, border=16, inner="", style=""):
    """A framed piece of a window: w x h in the card with its frame, from the point at of the crop, zoom times its size."""
    size = Image.open(os.path.join(SRC, name + ".png")).size
    return ('<div class="shot abs" style="left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;border-width:%dpx;overflow:hidden;%s">'
            '<div class=abs style="left:0;top:0;width:%dpx;height:%dpx;transform-origin:0 0;transform:scale(%.4f) translate(%.1fpx,%.1fpx);background:url(%s.png)">%s</div></div>'
            % (x, y, w, h, border, style, *size, zoom, -at[0], -at[1], name, inner))


def press(t, *clicks):
    """The pointer's size: a little smaller at each click"""
    return 56 - 9 * max([0] + [part(t, c - .12, c) * (1 - part(t, c + .06, c + .2)) for c in clicks])


def say(text, x, y, w=460):
    return '<div class="abs lab" style="left:%dpx;top:%dpx;width:%dpx;text-align:center;font-size:28px">%s</div>' % (x, y, w, text)


HUD = (312, 96)  # the small window's crop
C = {}

# ---- cards ---------------------------------------------------------------------------------------------------------
LOGO = '<img src=../../../media/NowForever_logo.png style="display:block;width:330px;height:330px;margin:-46px 0 -6px 4px;mix-blend-mode:screen;mask-image:linear-gradient(90deg,#0000 2%,#000 12%,#000 88%,#0000 98%),linear-gradient(#0000 2%,#000 10%,#000 94%,#0000);mask-composite:intersect">'
C["01_hero"] = card("Know what you earned", "Time, XP and gold of this session, always in view.", scene="ashenvale.jpg", light=1.25, note=NOTE,
    art=view("hud", 506, 64, HUD[0] * 1.72 + 18, HUD[1] * 1.72 + 18, (0, 0), 1.72, border=9)).replace("<h1>", LOGO + '<h1 style="font-size:42px">')

C["02_pace"] = card("Know your<br>pace", "Point at XP or money: where it came from, how much an hour, how long to the next level.",
    "Repairs and purchases are listed apart and never lower what you earned.", scene="bg_ashenvale.jpg",
    art=view("xp", 446, 128, 612, 292, (0, 0), 580 / 514.0))

C["05_sessions"] = card("Every session, kept", "What each one earned and gathered, beside the ones before it.",
    "The round arrow starts a new one; a break of half an hour does too. The last 50 are kept.", scene="bg_ashenvale.jpg",
    art=view("sessions", 446, 100, 612, 360, (0, 0), PAGE))

C["06_wanted"] = card("Who attacked you", "A player of the other faction who hits you goes on the Wanted list.",
    "With class, race, place and time. A new session does not empty it; add your target by hand, and write a note.", scene="bg_ashenvale.jpg",
    art=view("wanted", 446, 105, 612, 350, (0, 0), PAGE))

C["08_what_happened"] = card("What killed you", "After a death: the last ten blows before it, the one that killed you first.",
    "After every fight that hurt you: who hit you, and for how much. The last 30 fights are kept.", scene="bg_ashenvale.jpg",
    art=view("recap", 465, 46, 575, 453, (0, 0), .8))

def sizes():
    """The small window three times, each smaller than the one above it, with what it is beside it"""
    zoom, x, y, out = 1.2, 462, 44, ""
    for name, words in (("hud_now", "The whole window"), ("hud_fold", "Only its top row"), ("clock", "Or just a clock")):
        w, h = Image.open(os.path.join(SRC, name + ".png")).size
        w, h = w * zoom + 16, h * zoom + 16
        out += view(name, x, y, w, h, (0, 0), zoom, border=8)
        out += '<div class="abs lab gold" style="left:%dpx;top:%dpx;font-size:27px;white-space:nowrap">%s</div>' % (x + w + 24, y + h / 2 - 17, words)
        y += h + 14
    return out


C["09_clock"] = card("As small as you like", "One button folds the window to its top row, another shrinks it to a clock.",
    "Point at the clock and it still tells you the time, the XP an hour and the money.", scene="bg_ashenvale.jpg", art=sizes())

MENU = ["Options", "AddOns", "Edit Mode", "Support", "Macros"]


def edit_mode(t):
    """Esc, Edit Mode, drag the window, Save: it stays where it was put"""
    menu, edit = .3 < t < 1.8, 1.8 < t < 5.7
    k = part(t, 3.0, 4.2) if t < 8.2 else 0
    w = 340
    zoom = (w - 14) / float(HUD[0])
    h = HUD[1] * zoom + 14
    x0, y0 = 440 + 266 * k, 170 + 190 * k
    grab = (x0 + 160, y0 + 60)
    mx, my = path(t, [(0, 1010, 480), (.5, 1010, 480), (1.4, 925, 271), (2.0, 925, 271), (2.8, 600, 230), (3.0, 600, 230), (4.2, 866, 420),
                      (4.5, 866, 420), (5.3, 985, 103), (5.8, 985, 103), (6.8, 1010, 500), (8.4, 1010, 480)])
    x = ""
    if edit:
        x += '<div class=abs style="left:380px;top:9px;width:731px;height:542px;mask-image:linear-gradient(90deg,#0000,#000 25%);background:repeating-linear-gradient(90deg,#fff5 0 1px,#0000 1px 52px) 14px 0,repeating-linear-gradient(#fff5 0 1px,#0000 1px 52px) 0 41px"></div>'
    x += view("hud", x0, y0, w, h, (0, 0), zoom, border=7)
    if edit:
        x += ('<div class="abs name" style="left:%.1fpx;top:%.1fpx;width:%dpx;height:%dpx;border:16px solid #0000;border-image:url(edit_%s.png) 16 fill stretch;display:grid;place-items:center;font-size:21px;text-shadow:1px 2px 0 #000,0 0 6px #000;white-space:nowrap">Now Forever</div>'
              % (x0 - 4, y0 - 4, w + 8, h + 8, "yellow" if t > 2.85 else "blue"))
        x += ('<div class="plate abs" style="left:800px;top:34px;width:260px;height:102px;text-align:center;padding-top:12px"><div class=name style="font-size:21px;margin-bottom:7px">HUD Edit Mode</div>%s</div>'
              % red("Save", 42, 5.45 < t < 5.7, "width:190px"))
    if menu:
        x += ('<div class="plate abs" style="left:790px;top:118px;width:270px;padding:16px 0 14px;text-align:center"><div class="name gold" style="font-size:22px;margin-bottom:8px">Game Menu</div>%s</div>'
              % "".join('<div style="height:49px">%s</div>' % red(m, 45, m == "Edit Mode" and 1.5 < t < 1.75, "width:220px") for m in MENU))
    word = "1. Esc, then Edit Mode" if t < 1.8 else "2. Drag the window" if t < 4.5 else "3. Save" if t < 5.7 else "There it stays" if t < 8.2 else ""
    return card("Put it where you want", "The window moves in the game's Edit Mode, and snaps to the grid.", "There you also choose its size and when it shows.",
                scene="ashenvale2.jpg", light=1.25, art=x + say(word, 390, 62, 400) + mouse(mx, my, press(t)), note=NOTE)


C["10_edit_mode"] = Film(edit_mode, 8.4, 3.6, fps=10)

C["11_settings"] = card("Make it yours", "Every warning has a switch of its own.", "English and Turkish: it follows the game's language.", scene="bg_ashenvale.jpg",
    art=view("settings", 446, 52, 612, 437, (0, 0), PAGE))



def holes(name):
    """Edge now and then leaves a piece along the bottom undrawn. The lower edge of all cards is the same: is it all there,
    in the still and in every frame of the film? (Its brightest row is 86 all along, 10 where a piece is missing.)"""
    for end in (".jpg", ".gif"):
        to = os.path.join(ROOT, "media", "gallery", name + end)
        if not os.path.exists(to):
            continue
        with Image.open(to) as im:
            for f in range(getattr(im, "n_frames", 1)):
                im.seek(f)
                rows = im.convert("L").resize((1120, 560), Image.BOX).crop((60, 540, 1060, 560)).resize((40, 20), Image.BOX)
                if min(max(rows.getpixel((x, y)) for y in range(20)) for x in range(40)) < 50:
                    return True
    return False


if __name__ == "__main__":
    render(C)
    want = sys.argv[1:] or list(C)
    for n in [n for n in C if any(n.startswith(w) for w in want)]:
        for _ in range(3):
            if not holes(n):
                break
            print("again: " + n)
            sys.argv[1:] = [n]
            render(C)
        else:
            sys.exit("a hole in " + n)
