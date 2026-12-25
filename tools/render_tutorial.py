"""Render the PT-BR guide inside the game from studio/controls.json (Pillow, Segoe UI).

Run it with `npm run guide` in studio/, which first draws the movements.
"""
import argparse
from functools import lru_cache
import json
from pathlib import Path
import os

from PIL import Image, ImageDraw, ImageFont

from build_profile import TUTORIAL_PAGE_NAMES
import controls
from tutorial_motion import LEGEND, PICTURE, Pictures, plan

ROOT = Path(__file__).resolve().parents[1] / "mod/data/tutorial"
WIDTH, HEIGHT = 1440, 960
BG, PANEL = "#101926", "#1a2838"
LINE, TEXT, MUTED = "#38516a", "#f2f5fa", "#b9cadd"
ACCENT, KEY = "#ffd078", "#83e2d8"
FONT = Path(os.environ.get("WINDIR", "C:/Windows")) / "Fonts"
# Where the numbers of the body page go on the figure, for a right-handed player seen from the front.
SPOTS = dict(waist=(212, 545), book=(368, 545), heal=(328, 370), item=(252, 370), mouth=(290, 246), ear=(354, 212), eyes=(290, 190), rightear=(226, 212))


@lru_cache
def font(size, bold=False):
    return ImageFont.truetype(str(FONT / ("segoeuib.ttf" if bold else "segoeui.ttf")), size)


def write(draw, xy, value, size=30, fill=TEXT, bold=False, anchor=None):
    draw.text(xy, value, fill=fill, font=font(size, bold), anchor=anchor)


def wrapped(draw, value, width, size, bold=False):
    lines = [""]
    for word in value.split():
        longer = f"{lines[-1]} {word}".strip()
        if lines[-1] and draw.textlength(longer, font=font(size, bold)) > width:
            lines.append(word)
        else:
            lines[-1] = longer
    return lines


def paragraph(draw, x, y, value, width, size, fill, bold=False, limit=2):
    """Writes the text and returns the height below it. Too much text is an error, not a smaller font."""
    lines = wrapped(draw, value, width, size, bold) if value else []
    if len(lines) > limit:
        raise ValueError(f"Too long for the page: {value}")
    for line in lines:
        write(draw, (x, y), line, size, fill, bold)
        y += round(size * 1.28)
    return y


def new_page(title, subtitle):
    image = Image.new("RGB", (WIDTH, HEIGHT), BG)
    draw = ImageDraw.Draw(image)
    draw.rectangle((44, 32, 51, 118), fill=ACCENT)
    write(draw, (74, 22), title, 56, TEXT, True)
    paragraph(draw, 76, 92, subtitle, 1310, 25, MUTED, limit=1)
    draw.line([(42, 138), (1398, 138)], fill=LINE, width=2)
    return image, draw


def row(draw, box, control, number=None):
    x, y, right, bottom = box
    draw.rounded_rectangle(box, radius=16, fill=PANEL, outline=LINE, width=2)
    left = x + 22
    if number:
        badge(draw, (x + 42, (y + bottom) // 2), number)
        left = x + 82
    top = y + 10
    write(draw, (left, top), control["title"], 31, TEXT, True)
    top = paragraph(draw, left, top + 42, control["how"], right - left - 14, 20, KEY, True, limit=1)
    end = paragraph(draw, left, top + 2, control["text"], right - left - 14, 22, MUTED)
    if end > bottom:
        raise ValueError(f"Too long for its card: {control['title']}")


def badge(draw, center, number):
    x, y = center
    draw.ellipse((x - 24, y - 24, x + 24, y + 24), fill=ACCENT)
    write(draw, (x, y - 2), str(number), 29, BG, True, "mm")


def rows_page(draw, items):
    """Two columns of cards. An odd last card takes the whole width."""
    lines = -(-len(items) // 2)
    step = (HEIGHT - 156 - 24) // lines
    for i, item in enumerate(items):
        x, y = 43 + i % 2 * 684, 156 + i // 2 * step
        right = 1397 if i == len(items) - 1 and i % 2 == 0 else x + 670
        row(draw, (x, y, right, y + step - 12), item)


def body_page(draw, items):
    """A figure with a number at each place, and the list beside it."""
    skin = dict(fill="#22354a", outline="#5b7a99", width=4)
    draw.rounded_rectangle((190, 285, 390, 565), radius=52, **skin)            # trunk
    draw.rounded_rectangle((138, 297, 184, 605), radius=22, **skin)            # arms
    draw.rounded_rectangle((396, 297, 442, 605), radius=22, **skin)
    draw.rounded_rectangle((200, 571, 284, 868), radius=30, **skin)            # legs
    draw.rounded_rectangle((296, 571, 380, 868), radius=30, **skin)
    draw.rectangle((190, 531, 390, 549), fill="#5b7a99")                       # belt
    draw.ellipse((226, 153, 354, 283), **skin)                                    # head
    numbers = {}
    for control in items:
        numbers.setdefault(control["spot"], len(numbers) + 1)
    for spot, number in numbers.items():
        badge(draw, SPOTS[spot], number)
    write(draw, (290, 893), "Você, visto de frente.", 22, MUTED, anchor="mm")
    write(draw, (290, 922), "Canhoto: varinha e livro trocam de lado.", 22, MUTED, anchor="mm")
    step = (HEIGHT - 150 - 14) // len(items)
    for i, control in enumerate(items):
        x, y = 536, 150 + i * step
        draw.rounded_rectangle((x, y, 1397, y + step - 8), radius=14, fill=PANEL, outline=LINE, width=2)
        badge(draw, (x + 40, y + (step - 8) // 2), numbers[control["spot"]])
        write(draw, (x + 80, y + 5), control["title"], 28, TEXT, True)
        at = x + 92 + draw.textlength(control["title"], font=font(28, True))
        write(draw, (at, y + 14), control["how"], 18, KEY, True)
        if at + draw.textlength(control["how"], font=font(18, True)) > 1385:
            raise ValueError(f"Too long for the page: {control['title']}")
        paragraph(draw, x + 80, y + 43, control["text"], 770, 22, MUTED, limit=1)


def motion_page(image, draw, items, page, pictures):
    """Up to six movements, three in a row."""
    lines = -(-len(items) // 3)
    top = 146 if lines == 2 else 300
    for i, control in enumerate(items):
        x, y = 43 + i % 3 * 456, top + i // 3 * 388
        draw.rounded_rectangle((x, y, x + 442, y + 380), radius=16, fill=PANEL, outline=LINE, width=2)
        write(draw, (x + 14, y + 4), control["title"], 27, TEXT, True)
        paragraph(draw, x + 14, y + 38, control["how"], 420, 17, KEY, True, limit=1)
        if "gesture" in control:
            pictures.place(image, page, (x + 61, y + 62), [control["gesture"]], (320, 246))
        paragraph(draw, x + 14, y + 312, control["text"], 420, 21, MUTED)
    write(draw, (43, 928), LEGEND, 20, MUTED)


def save_page(number, page, items, pictures):
    image, draw = new_page(page["title"], page["subtitle"])
    if page["id"] == "body":
        body_page(draw, items)
    elif any("gesture" in item for item in items):
        moving = [item for item in items if "gesture" in item]
        still = [item for item in items if "gesture" not in item]
        if still:  # one control without a movement goes in the subtitle's place
            draw.rectangle((70, 90, WIDTH, 132), fill=BG)
            text = "   ".join(f"{item['title']}: {item['how'].lower()}. {item['text']}" for item in still)
            paragraph(draw, 76, 92, text, 1310, 25, ACCENT, limit=1)
        motion_page(image, draw, moving, number, pictures)
    else:
        rows_page(draw, items)
    image.save(ROOT / TUTORIAL_PAGE_NAMES[number], optimize=True)


def save_intro(pages):
    image = Image.new("RGB", (WIDTH, HEIGHT), BG)
    draw = ImageDraw.Draw(image)
    draw.rectangle((50, 53, 57, 210), fill=ACCENT)
    write(draw, (87, 44), "Guia de Hogwarts em VR", 73, TEXT, True)
    write(draw, (90, 143), "Os feitiços ficam no menu de feitiços do jogo. Aqui estão os controles.", 34, MUTED)
    write(draw, (90, 207), "Pressione A para começar.", 35, KEY, True)
    for i, page in enumerate(pages):
        x, y = 53 + i % 2 * 675, 290 + i // 2 * 128
        draw.rounded_rectangle((x, y, x + 659, y + 114), radius=19, fill=PANEL, outline=LINE, width=2)
        badge(draw, (x + 52, y + 57), i + 1)
        write(draw, (x + 100, y + 57), page["title"], 32, TEXT, True, "lm")
    write(draw, (56, 838), "Grip direito avança  •  Grip esquerdo volta  •  B fecha", 28, TEXT, True)
    write(draw, (56, 886), "F4 ou gatilho esquerdo nos olhos abre este guia de novo.", 26, MUTED)
    image.save(ROOT / TUTORIAL_PAGE_NAMES[0], optimize=True)


def shown(known):
    """The movements of the guide's pages, then those that only the game's spell menu plays."""
    on_pages = [control["gesture"] for control in controls.load()["controls"] if "gesture" in control]
    return on_pages, sorted(set(known) - set(on_pages))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    wanted = parser.add_mutually_exclusive_group(required=True)
    wanted.add_argument("--plan", action="store_true", help="print which movements to draw")
    wanted.add_argument("--captures", help="folder with the drawn movements")
    options = parser.parse_args()
    known = plan()
    if options.plan:
        print(json.dumps(known))
        return
    content = controls.load()
    pictures = Pictures(options.captures, ROOT)
    for number, page in enumerate(content["pages"], 1):
        save_page(number, page, controls.on_page(content, page["id"]), pictures)
    pictures.only_in_menu(shown(known["gestures"])[1])
    pictures.finish((WIDTH, HEIGHT))
    save_intro(content["pages"])


if __name__ == "__main__":
    main()
