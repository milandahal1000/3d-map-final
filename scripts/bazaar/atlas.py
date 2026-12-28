"""Bake original shop lettering and surface patterns. Uses the game's OFL fonts."""

import numpy as np
from geometry import OUT
from PIL import Image, ImageDraw, ImageFont, features

# 32 illustrated fascias share a single draw with the building details.
SHOPS = [
    ("चिया घर", "ASAN  •  TEA HOUSE", "994222"),
    ("रङ्गीन पसल", "RANGIN  /  TEXTILES", "942039"),
    ("ताजा फलफूल", "T A J A    •    FRUIT", "276055"),
    ("मिठाई घर", "MITHAI  •  SWEETS", "b34425"),
    ("हस्तकला", "PATAN  •  CRAFTS", "125069"),
    ("मसला पसल", "MASALA  /  SPICES", "993123"),
    ("कोठा भाडामा", "ROOMS   •   INQUIRE", "2e5559"),
    ("म:म घर", "MOMO  •  KITCHEN", "b02b24"),
    ("किताब घर", "MANDALA  •  BOOKS", "3f536b"),
    ("कफी पसल", "NEW ROAD   /   COFFEE", "515034"),
    ("थाङ्का कला", "THANKA  •  GALLERY", "772437"),
    ("नेपाली ढाका", "DHAKA  •  FABRICS", "196b68"),
    ("पूजा सामग्री", "PUJA  •  FLOWERS", "a65026"),
    ("पहाडी चिया", "HILL  •  TEA", "256955"),
    ("चुरा पसल", "LAL  /  BANGLES", "a22e59"),
    ("तातो जेरी", "FRESH   JALEBI", "a54820"),
    ("बेकरी", "BAKERY", "7e3022"),
    ("ढाका", "DHAKA", "115b6b"),
    ("फलफूल", "FRUIT", "47683b"),
    ("मिठाई", "SWEETS", "a73e21"),
    ("शिल्प", "CRAFT", "236594"),
    ("मसला", "SPICE", "bd6223"),
    ("गल्ली  १", "GALLI  01", "1a4867"),
    ("गल्ली  २", "GALLI  02", "1a4867"),
    ("नयाँ वर्ष", "JATRA    /   ०८३", "a33b20"),
    ("जात्रा", "आज साँझ", "932431"),
    ("स्वागत छ", "NAMASTE", "215271"),
    ("चिया", "HOT  TEA", "196555"),
    ("म:म", "STEAMED", "be3c26"),
    ("सङ्गीत", "LIVE  MUSIC", "684269"),
    ("चोक", "CHOWK", "913827"),
    ("खुला छ", "OPEN", "206254"),
]


def generate():
    assert features.check("raqm"), "Devanagari requires a Pillow build with libraqm"
    rng = np.random.default_rng(27)
    img = Image.new("RGB", (2048, 2048), "#ffffff")
    y, x = np.mgrid[0:512, 0:512]
    grain = rng.normal(0, 7, x.shape)

    def tile(i, value):
        rgb = np.broadcast_to(value, x.shape)
        img.paste(
            Image.fromarray(np.clip(rgb, 0, 255).astype("uint8")).convert("RGB"), (i % 4 * 512, i // 4 * 512)
        )

    # Worn limewash, grain, diagonal wooden jaali, overlapping clay tiles.
    fine = rng.normal(0, 4, (32, 32))
    tile(0, 240 + grain + np.array(Image.fromarray(fine).resize((512, 512))) - 30 * (y / 512) ** 5)
    vein = x + 0.9 * np.sin(y / 60) + 3 * np.cos(x / 19 + y / 88)
    tile(1, 216 + 17 * np.sin(vein * 0.71) + 13 * np.sin(vein * 0.22) + grain)
    u, v = (x + y) % 38, (x - y) % 38
    tile(2, np.select([u < 3, u < 8, v < 3, v < 8], [240, 136, 213, 116], default=38) + grain * 0.5)
    tile(3, 178 + 46 * np.cos(x / 512 * 32 * np.pi) + grain + 38 * (y % 64) / 64 - 64 * ((y % 64) < 4))
    weave = np.minimum(abs(x % 128 - 64) + abs(y % 128 - 64), 128 - abs(x % 128 - 64) - abs(y % 128 - 64))
    tile(4, 239 - 125 * (weave < 6) - 77 * (weave > 25) - 30 * (x % 16 < 5) + grain)
    tile(5, 234.0 - y * 0.24 + 11.0 * np.sin(x * 0.086) + grain * 0.35)
    draw = ImageDraw.Draw(img)
    # A hand-drawn pair of wisdom eyes for the small chaitya.
    draw.rectangle((1536, 512, 2047, 1023), "#ffd052")
    for direction in (-1, 1):

        def point(a, b, direction=direction):
            return (1792 + direction * a, 512 + b)

        draw.polygon(
            [point(16, 151), point(94, 102), point(174, 104), point(245, 124), point(170, 128), point(96, 126)],
            "#582332",
        )
        draw.polygon(
            [point(15, 214), point(70, 166), point(173, 159), point(230, 177), point(152, 245), point(94, 245)],
            "#47253a",
        )
        draw.polygon(
            [point(32, 211), point(94, 180), point(210, 180), point(151, 230), point(104, 233)], "#fff9e6"
        )
        cx = 1792 + direction * 119
        for r, c in [(33, "#343045"), (13, "#1c1422")]:
            draw.ellipse((cx - r, 714 - r, cx + r, 714 + r), c)
        draw.ellipse((cx + 6, 697, cx + 14, 705), "white")
    draw.ellipse((1779, 628, 1805, 654), "#be3021")
    draw.arc((1751, 768, 1833, 864), 180, 460, "#244488", 12)
    draw.line([(1790, 857), (1775, 884), (1808, 920)], "#244488", 11)
    draw.arc((1751, 904, 1833, 959), 12, 168, "#9b2123", 8)
    for i, (name, sub, tint) in enumerate(SHOPS):
        x0, y0 = i % 4 * 512, 1024 + i // 4 * 128
        draw.rectangle((x0, y0, x0 + 511, y0 + 127), "#" + tint)
        gold = "#ffe49c"
        draw.rectangle((x0 + 13, y0 + 10, x0 + 498, y0 + 117), outline=gold, width=2)
        for end in [45, 467]:
            for j in [15, 9, 4]:
                draw.polygon(
                    [
                        (x0 + end, y0 + 63 - j),
                        (x0 + end + j, y0 + 63),
                        (x0 + end, y0 + 63 + j),
                        (x0 + end - j, y0 + 63),
                    ],
                    outline=gold,
                    width=2,
                )
        for text, font, size, y1, color in [
            (name, "NotoSansDevanagari-Regular", 58, 46, "#fff4c5"),
            (sub, "NotoSans-Medium" if "आज" not in sub else "NotoSansDevanagari-Regular", 22, 96, gold),
        ]:
            face = ImageFont.truetype(str(OUT.parent / "fonts" / (font + ".ttf")), size)
            a, b, c, d = draw.textbbox((0, 0), text, font=face)
            draw.text(
                (x0 + 256 - (a + c) / 2, y0 + y1 - (b + d) / 2),
                text,
                font=face,
                fill=color,
                stroke_width=1 if size > 24 else 0,
                stroke_fill=color,
            )
    # A thin-woven border survives the distant mip levels on flags and rolls.
    for x0 in [8, 17, 491, 501]:
        draw.line((x0, 513, x0, 1022), fill="#716356", width=4)
    img.save(OUT / "materials/trim.png")


if __name__ == "__main__":
    generate()
