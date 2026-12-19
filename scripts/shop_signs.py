"""Generate the original, illustrative shop boards used by markets.gd."""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, features

GODOT = Path(__file__).resolve().parents[1] / "godot"
# Nepali and English share one board, regardless of the interface language.
BOARDS = [
    ("हिमपथ ट्रेकिङ", "HIMPATH TREKKING", "195353", "peaks"),
    ("जून फोटो", "JUN PHOTO", "952f29", "camera"),
    ("लेकाली चिया", "LEKALI TEA", "994523", "tea"),
    ("किराना पसल", "GROCERIES", "225f46", "grain"),
    ("बादल पुस्तक", "BADAL BOOKS", "263c68", "book"),
    ("लालीगुराँस इन", "RHODODENDRON INN", "83344b", "peaks"),
    ("देउराली यात्रा", "DEURALI TRAVELS", "285775", "peaks"),
    ("पाटन हस्तकला", "PATAN CRAFTS", "783521", "lotus"),
    ("सुनौलो मसला", "SUNAULO SPICES", "a22e22", "grain"),
    ("आँगन चिया घर", "ANGAN TEA HOUSE", "16605c", "tea"),
    ("शुभ अन्न भण्डार", "SHUBHA GRAINS", "356138", "grain"),
    ("मखमली फूल", "MAKHAMALI FLOWERS", "8b3050", "lotus"),
    ("तामाको भाँडा", "COPPERWARE", "8a4329", "pot"),
    ("साझा भण्डार", "SAJHA STORES", "195c65", "grain"),
    ("इन्द्रेणी पोते", "INDRENI BEADS", "264572", "beads"),
    ("सयपत्री कपडा", "SAYAPATRI TEXTILES", "853555", "lotus"),
    ("ढाका बुनाइ", "DHAKA WEAVING", "11655b", "loom"),
    ("रेशम पसल", "SILK SHOP", "a03026", "loom"),
    ("माला पोते", "MALA BEADS", "8e284b", "beads"),
    ("रङ्गीन धागो", "RANGIN THREAD", "1e5467", "loom"),
    ("पाना कागज", "PANA PAPER", "643a2b", "book"),
    ("चौतारी खाजा", "CHAUTARI SNACKS", "356334", "tea"),
    ("तारा सिलाइ", "TARA TAILORS", "963729", "loom"),
    ("कलश भाँडा", "KALASH UTENSILS", "244d70", "pot"),
]
CREAM = "#ffefc7"
GOLD = "#ffbd52"


def emblem(d, kind, bg):
    if kind == "peaks":
        d.polygon([(26, 121), (48, 74), (61, 94), (83, 53), (117, 121)], GOLD)
        d.polygon([(65, 88), (83, 53), (102, 91), (86, 81), (79, 89), (74, 82)], CREAM)
    elif kind == "camera":
        d.rounded_rectangle((32, 73, 110, 121), 8, GOLD)
        d.rectangle((54, 63, 85, 81), GOLD)
        d.ellipse((49, 75, 91, 117), bg, CREAM, 5)
        d.ellipse((62, 88, 78, 104), CREAM)
    elif kind == "tea":
        d.ellipse((79, 88, 108, 114), None, CREAM, 5)
        d.pieslice((36, 47, 95, 125), 0, 180, GOLD)
        d.line((31, 126, 101, 126), CREAM, 5)
        for x in (53, 66, 79):
            d.line((x, 80, x + 3, 69, x - 2, 58), CREAM, 3)
    elif kind == "grain":
        d.line((70, 58, 70, 137), CREAM, 4)
        for i in range(4):
            for sign in (-1, 1):
                x, y = 70 + sign * 22, 57 + 14 * i
                d.polygon([(x, y), (x, y + 10), (70, y + 23), (70, y + 14)], GOLD)
    elif kind == "book":
        for s in (-1, 1):
            x = 70 + 34 * s
            d.polygon([(70, 78), (x, 65), (x, 114), (70, 127)], CREAM)
            for y in range(88, 119, 11):
                d.line((70 + 7 * s, y, x - 6 * s, y - 9), bg, 3)
        d.line((70, 75, 70, 126), bg, 4)
    elif kind == "lotus":
        for x, y in [(29, 82), (111, 82), (46, 65), (94, 65), (70, 51)]:
            d.polygon([(70, 125), (x - 10, y + 24), (x, y), (x + 10, y + 24)], GOLD, bg, 2)
        d.line((45, 130, 95, 130), CREAM, 4)
    elif kind == "pot":
        d.ellipse((40, 79, 100, 128), GOLD)
        d.polygon([(45, 63), (95, 63), (85, 89), (55, 89)], GOLD)
        d.line((41, 63, 99, 63), CREAM, 6)
        d.line((41, 101, 99, 101), bg, 5)
    elif kind == "beads":
        for x in range(-4, 5):
            y = 122 - x * x * 3
            d.ellipse((64 + x * 9, y - 6, 76 + x * 9, y + 6), GOLD if x % 2 else CREAM, bg)
            if abs(x) < 4:
                d.ellipse((66 + x * 8, y - 24, 74 + x * 8, y - 16), CREAM)
    else:
        assert kind == "loom"
        for x in (45, 70, 95):
            d.polygon([(x - 13, 96), (x, 65), (x + 13, 96), (x, 127)], GOLD)
            d.polygon([(x - 6, 96), (x, 81), (x + 6, 96), (x, 111)], bg)


def lettering(d, text, font, height, y, color, stroke):
    for size in range(height, 19, -2):
        face = ImageFont.truetype(GODOT / "fonts" / font, size)
        x0, y0, x1, y1 = d.textbbox((0, 0), text, face, stroke_width=stroke)
        if x1 - x0 <= 348 and y1 - y0 <= height:
            d.text((313 - (x0 + x1) / 2, y - (y0 + y1) / 2), text, color, face, stroke_width=stroke)
            return
    raise ValueError(f"Sign lettering does not fit: {text}")


def build():
    if not features.check("raqm"):
        raise RuntimeError("Use a Pillow build with libraqm for Devanagari shaping")
    assert len(BOARDS) == len(set(BOARDS)) == 24
    atlas = Image.new("RGB", (2048, 1152))
    for i, (ne, en, color, symbol) in enumerate(BOARDS):
        bg = "#" + color
        board = Image.new("RGB", (512, 192), bg)
        d = ImageDraw.Draw(board)
        d.rectangle((8, 8, 503, 183), outline=GOLD, width=4)
        d.line((141, 116, 482, 116), GOLD, 2)
        d.ellipse((18, 43, 122, 147), outline=CREAM, width=3)
        emblem(d, symbol, bg)
        lettering(d, ne, "NotoSansDevanagari-Regular.ttf", 78, 67, CREAM, 1)
        lettering(d, en, "NotoSans-Medium.ttf", 34, 146, GOLD, 0)
        atlas.paste(board, (i % 4 * 512, i // 4 * 192))
    atlas.save(GODOT / "map/shop_signs.png")


if __name__ == "__main__":
    build()
