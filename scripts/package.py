"""Bundle each exported player with its data, map database and source notices."""

import hashlib
import shutil
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"


def package(system, extension):
    name = "Kathmandu2071"
    folder = BUILD / system
    player = folder / (name + extension)
    pack = folder / (name + ".pck")
    if any(not f.is_file() or f.stat().st_size < 1024 for f in [player, pack]):
        raise ValueError(f"Export the {system} player and data before packaging")
    paths = [player, pack]
    for file in [
        "data/processed/osm.json",
        "data/processed/extension.json",
        "data/processed/bhaktapur.json",
        "data/processed/valley.json",
        "data/processed/boundary.json",
        "scripts/config.yaml",
        "godot/map/walks.json",
        "godot/map/districts.json",
        "godot/map/bhaktapur_walks.json",
        "godot/map/modern.json",
        "godot/map/modern_blocks.bin",
        "docs/modern.md",
        "docs/streaming.md",
        "data/landmarks/landmarks.json",
        "docs/osm.md",
        "docs/extension.md",
        "docs/valley.md",
        "docs/boundary.md",
        "docs/SOURCES.md",
        "docs/ACCURACY_LOG.md",
        "docs/Godot-COPYRIGHT.txt",
        "godot/Godot-LICENSE.txt",
        "godot/fonts/OFL.txt",
    ]:
        target = folder / Path(file).name
        if file.endswith(".md"):
            text = (ROOT / file).read_text(encoding="utf-8")
            for prefix in ("../data/processed/", "../data/landmarks/", "../scripts/", "../godot/map/"):
                text = text.replace(prefix, "")
            target.write_text(text, encoding="utf-8")
        else:
            shutil.copyfile(ROOT / file, target)
        paths.append(target)
    intro = (ROOT / "README.md").read_text().split("## Start the app")[1].split("## Historical limits")[0]
    intro = intro.replace("docs/streaming.md", "streaming.md")
    guide = folder / "START.md"
    guide.write_text(
        "# Kathmandu 2071\n" + intro + "\nSee ACCURACY_LOG.md and SOURCES.md for limitations and credits.\n"
    )
    paths.append(guide)
    for log in sorted((ROOT / "refs").glob("*/sources.txt")):
        target = folder / "refs" / log.parent.name / "sources.txt"
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(log, target)
        paths.append(target)
    archive = BUILD / f"{name}-{system}-x64.zip"
    with ZipFile(archive, "w", ZIP_DEFLATED, compresslevel=6) as out:
        for path in paths:
            out.write(path, f"{name}/{path.relative_to(folder).as_posix()}")
    with ZipFile(archive) as check:
        if check.testzip() or len(check.namelist()) != len(paths):
            raise ValueError(f"Invalid archive {archive}")
    with archive.open("rb") as stream:
        return f"{hashlib.file_digest(stream, 'sha256').hexdigest()}  {archive.name}"


if __name__ == "__main__":
    checksums = [package("linux", ".x86_64"), package("windows", ".exe")]
    (BUILD / "SHA256SUMS").write_text("\n".join(checksums) + "\n")
    print(*checksums, sep="\n")
