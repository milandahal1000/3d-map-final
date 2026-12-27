"""Attach nearby street detail to actual wall directions, in 80 m cells."""
from collections import defaultdict
from math import atan2, floor, hypot
import json
import struct

from stream_map import MAP, Tiles, read


def build():
    groups = defaultdict(list)
    data = read("city")
    hand_dressed = (MAP.parent / "markets.gd").read_text()
    seen = set()

    def place(kind, x, z, height, yaw, width=1):
        groups[floor(x/80), floor(z/80)].append((kind, x, z, height, yaw, width))

    def building(b, mapped):
        if b["id"] in seen or b["class"] not in ("newari_traditional", "rcc_modern"):
            return
        seen.add(b["id"])
        seed = int(b["id"].split("/")[1].split("#")[0])
        ring = b["outer"]
        if len(ring) < 4:
            return
        wood = b["class"] == "newari_traditional"
        a, b0 = zip(*ring[:-1])
        x, z = sum(a)/len(a), -sum(b0)/len(a)
        h = b["height_m"]
        if not wood and h > 5 and seed % 5 == 0 and "parts" not in b:
            place(5, x, z, h, .17)
        edges = b.get("street_facing_edges", [])
        if not edges and not mapped and seed % 3 == 0:
            edges = [max(range(len(ring)-1), key=lambda i: hypot(ring[i+1][0]-ring[i][0],ring[i+1][1]-ring[i][1]))]
        for i in edges:
            if i in b.get("party_wall_edges", []):
                continue
            ax, ay = ring[i]
            bx, by = ring[i+1]
            dx, dz = bx-ax, ay-by
            length = hypot(dx, dz)
            if not 2.55 < length < 23:
                continue
            yaw = atan2(-dz, dx)
            xx, zz = (ax+bx)/2, -(ay+by)/2
            if wood and h > 5:
                count = max(1, min(4, int(length/3)))
                for j in range(count):
                    along = (j+.5)/count-.5
                    place(0, xx+dx*along, zz+dz*along, min(h-1.45, 4.07), yaw, min(1.18,length/count/2.8))
            if not wood and h > 6 and seed % 3 == 1:
                place(6, xx+.32*dx, zz+.32*dz, 3.8, yaw)
            if mapped and str(b["id"]) not in hand_dressed and seed % 10 < 7 and h > 3:
                place(1+seed%3, xx, zz, 0, yaw, min(length/2.8, 1.3))
                if seed % 3 == 0:
                    place(4, xx, zz, 0, yaw)

    for row in data["buildings"] + data["district_details"]:
        building(row, True)
    for site in data["valley"].values():
        for row in site["buildings"]:
            building(row, True)
    for name in ("extension", "lalitpur", "bhaktapur", "north"):
        for row in json.loads((MAP.parents[1] / f"data/processed/{name}.json").read_text())["buildings"]:
            building(row, False)
    store = Tiles("shops")
    for key in sorted(groups):
        store.put(key, b"".join(struct.pack("<6f", *row) for row in groups[key]))
    store.finish()


if __name__ == "__main__":
    build()
