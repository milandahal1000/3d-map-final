"""Recover upper storeys and roofs from the April 2015 building parts."""

import re

from shapely import Polygon

if __package__:
    from . import osm
else:
    import osm


# Selected closed building:part ways above the mapped plinths, bottom to top.
# Patan Taleju's main way also describes its first roof.
PARTS = {
    # Pashupatinath and four neighbouring structures are tagged 0.1 m at the base.
    "way/263452419": (
        253760760,
        258456400,
        258456401,
        258456402,
        263452430,
        253760761,
        263452424,
        263452427,
        263452426,
        263452423,
    ),
    "way/201376962": (255386348, 255890628, 255890629, 255890631, 255890630),
    "way/254124684": (254124686, 254124685),
    "way/254298405": (254298407, 253760753),
    "way/256799892": (256799896, 256799895, 256799894, 256799893),
    "way/120443289": (120443289, 329997670, 329549875, 329997669, 329549873),
    "way/120443315": (
        329814196,
        329817120,
        329820894,
        330025724,
        330219352,
        330219330,
        330025723,
        330219326,
        330219348,
        330219342,
        330219333,
    ),
    "way/326472980": (330215780, 330215783, 328716517, 328716519, 328716522, 328716523, 326472946),
    "way/326482604": (326482600, 326482603, 326482598),
    "way/326694899": (326694897, 326694891, 326701784, 326694893),
    "way/328903213": (328903207, 326543768, 327236692, 328995872, 328903211, 329093159, 328542120),
    "way/330216628": (330216626, 330216627, 326340725, 329093315, 326340716, 326340718),
    "way/85470341": (
        255174803,
        255174799,
        255174797,
        255174801,
        256162769,
        256162770,
        257588424,
        257588425,
        257588423,
        257588427,
    ),
    "way/185750794": (255176972, 255176971, 255176970, 255176969),
    "way/257581957": (257581958, 257581960, 257581961, 257581959),
    "way/257590740": (257590743, 257590745),
    "way/257590741": (257590744, 257590742),
    "way/257593927": (257593928, 257593929),
    "way/257736697": (257736699, 257736698),
}


def add_parts(b, ways):
    base = b["height_m"] - float(b["tags"].get("roof:height", 0))
    parts = []
    height = base
    for number in PARTS[b["id"]]:
        way = ways[number]
        tags = way["tags"]
        # Remove repeated vertices and a 1 cm reversal on a finial before capping the rings.
        outline = Polygon(osm.vertices(way)).simplify(0.015)
        if number == 256799894:
            # The west eave crosses itself for 7 cm. Keep the enclosing ring.
            outline = outline.buffer(0)
        bottom = max(base, float(tags.get("min_height", 0)))
        top = float(tags["height"])
        if "building:part" not in tags or not outline.is_valid or bottom >= top:
            raise ValueError(f"Invalid building part {number} for {b['id']}")
        profile = []
        # The map omits the core between some tiers, notably Nyatapola's 19–26 m gap.
        if bottom > height:
            profile.extend([(height, 0.5), (bottom, 0.5)])
        profile.append((bottom, 1))
        roof = tags.get("roof:shape", tags.get("roof", "flat")) != "flat"
        if tags.get("roof:shape") == "onion":
            rise = top - bottom
            profile.extend([(bottom + 0.75 * rise, 0.95), (bottom + 0.9 * rise, 0.55)])
        elif roof:
            eaves = top - float(tags.get("roof:height", top - bottom))
            if bottom < eaves < top:
                profile.append((eaves, 1))
        # Heights and outlines are mapped. The taper and finishes are estimates.
        profile.append((top, 0.2 if roof else 1))
        color = tags.get("roof:colour" if roof else "building:colour", "")
        if not re.fullmatch("#[0-9a-fA-F]{6}", color):
            color = {
                "#cococo": "c0c0c0",
                "white": "eadfcb",
                "red": "a44731",
                "black": "292624",
                "dimgray": "696969",
                "grey": "808080",
                "yellow": "dfb747",
                "gold": "d5a543",
            }.get(color, "89402d" if roof else "925941")
        parts.append(
            {
                "id": f"way/{number}",
                "outer": osm.polygon(outline)["outer"],
                "center": outline.centroid.coords[0],
                "profile": profile,
                "color": color,
            }
        )
        height = max(top, height)
    b.update(base_m=base, height_m=height, height_source="building_part", parts=parts)
