"""Check landmark credits offline and optionally restore local reference thumbnails."""

import argparse
import csv
import json
from datetime import date
from io import BytesIO
from pathlib import Path
from urllib.parse import unquote

import requests
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def check_image(content):
    with Image.open(BytesIO(content)) as image:
        if image.format != "JPEG" or image.width > 500:
            raise ValueError("Expected a Commons JPEG thumbnail")
        image.load()


def check_rebuilt(sites):
    # Post-quake photos belong only to the rebuilt panels, outside the 2015 reference counts.
    records = {site["id"]: site["rebuilt"] for site in sites if "rebuilt" in site}
    if records.keys() != {"dharahara", "kasthamandap"}:
        raise ValueError("Expected rebuilt records for Dharahara and Kasthamandap")
    for key, record in records.items():
        photo = record["photo"]
        filename = photo["title"].replace(" ", "_")
        if (
            record["model_today"] != f"models/{key}_today.glb"
            or not all(record[k] for k in ("accuracy", "description_en", "description_ne", "sources"))
            or any(not s["title"] or not s["url"].startswith("https://") for s in record["sources"])
            or not photo["author"]
            or date.fromisoformat(photo["date"]) <= date(2015, 4, 25)
            or photo["license"] != "CC BY-SA 4.0"
            or photo["license_url"] != "https://creativecommons.org/licenses/by-sa/4.0"
            or photo["url"] != "https://commons.wikimedia.org/wiki/File:" + filename
            or not photo["thumbnail"].startswith("https://upload.wikimedia.org/wikipedia/commons/thumb/")
            or not unquote(photo["thumbnail"]).endswith("/500px-" + filename)
        ):
            raise ValueError(f"Check rebuilt landmark and photo credit for {key}")
        check_image((ROOT / "godot/photos" / f"{key}_today.jpg").read_bytes())
    return len(records)


def check_site(site, session):
    folder = ROOT / "refs" / site["id"]
    with (folder / "sources.txt").open(encoding="utf-8") as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    urls = {row["url"] for row in rows}
    if len(rows) != len(urls) or len(urls) != site["photo_count"] or len(urls) < 10:
        raise ValueError(f"Check distinct photo count for {folder.name}")
    # Setting views help placement. Only direct views count toward the modelling minimum.
    direct = {row["url"] for row in rows if not row.get("view", "").startswith("setting")}
    for source in site["sources"]:
        if source["type"] != "photo":
            continue
        taken = source["date"]
        if (
            not source["author"]
            or not source["license"]
            or not source["url"].startswith("https://")
            or date.fromisoformat(taken + "-01" if len(taken) == 7 else taken) >= date(2015, 4, 1)
        ):
            raise ValueError(f"Check linked photograph for {folder.name}")
        direct.add(source["url"])
    if len(direct) < 10:
        raise ValueError(f"Too few direct reference photographs for {folder.name}")
    cover = ROOT / "godot/photos" / (folder.name + ".jpg")
    check_image(cover.read_bytes())
    if not any(site["photo"].items() <= row.items() for row in rows):
        raise ValueError(f"Missing photo credit for {cover}")
    for index, row in enumerate(rows, 1):
        if (
            row["file"] != f"{index:03}.jpg"
            or not row["author"]
            or date.fromisoformat(row["date"]) >= date(2015, 4, 1)
            or not row["license_url"].startswith("https://creativecommons.org/")
            or not row["thumbnail"].startswith(
                (
                    "https://thumb.wikimedia.org/wikipedia/commons/thumb/",
                    "https://upload.wikimedia.org/wikipedia/commons/",
                )
            )
        ):
            raise ValueError(f"Check {folder.name} reference {index}")
        path = folder / row["file"]
        if path.exists():
            check_image(path.read_bytes())
            if row["url"] == site["photo"]["url"] and path.read_bytes() != cover.read_bytes():
                raise ValueError(f"Photo and credit mismatch for {cover}")
        elif session is not None:
            if row["url"] == site["photo"]["url"]:
                content = cover.read_bytes()
            else:
                response = session.get(row["thumbnail"], timeout=(10, 30))
                response.raise_for_status()
                content = response.content
            check_image(content)
            path.write_bytes(content)
    return urls


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--fetch", action="store_true", help="Download missing reference JPEGs")
    sites = json.loads((ROOT / "data/landmarks/landmarks.json").read_text(encoding="utf-8"))
    fetch = parser.parse_args().fetch
    if sites != json.loads((ROOT / "godot/map/landmarks.json").read_text(encoding="utf-8")):
        raise ValueError("Rebuild the map to update the app's landmark records")
    if len(sites) != 18 or len({site["id"] for site in sites}) != len(sites):
        raise ValueError("Expected all 18 landmarks through Phase 4")
    rebuilt_count = check_rebuilt(sites)
    with requests.Session() as http:
        http.headers["User-Agent"] = "Kathmandu2071/0.1 (+https://github.com/milandahal1000/3d-map-final)"
        urls = set().union(*(check_site(site, http if fetch else None) for site in sites))
    print(
        f"{len(sites)} landmarks, {len(urls)} distinct photographs before 1 April 2015, "
        f"{rebuilt_count} credited rebuilt photographs"
    )
