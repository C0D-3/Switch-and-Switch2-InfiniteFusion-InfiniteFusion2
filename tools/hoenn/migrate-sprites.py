"""Build and verify Hoenn's independent offline sprite pack."""
import argparse
from collections import Counter, defaultdict
from concurrent.futures import ThreadPoolExecutor
import csv
import hashlib
import os
from pathlib import Path
import re
import shutil

IMAGE_TYPES = {".png", ".gif", ".bmp", ".jpg", ".jpeg", ".webp"}
SPRITE = re.compile(r"(\d+)(?:\.(\d+))?([a-z]*)", re.ASCII | re.I)

def sha(path):
    with path.open("rb") as handle:
        return hashlib.file_digest(handle, "sha256").hexdigest()

def pack_path(relative):
    match = SPRITE.fullmatch(relative.stem)
    if match and relative.suffix.lower() == ".png":
        head, body, _ = match.groups()
        if len(relative.parts) == 2 and relative.parts[0] == "CustomBattlers" and body:
            return Path("Fusion", head, str(int(body) // 64), relative.name)
        if not body and len(relative.parts) == 3 and relative.parts[:2] == ("Other", "BaseSprites"):
            return Path("Base", head, relative.name)
    if relative.parts[:2] == ("Other", "BaseSprites") and match and not body:
        return relative.parent / match[1] / relative.name
    return relative if relative.parts[0] == "Other" else Path("Other", *relative.parts)

def images(root):
    for directory, children, files in os.walk(root):
        children[:] = sorted(d for d in children if not d.startswith((".", "__MACOSX")))
        for name in sorted(files):
            path = Path(directory, name)
            if not name.startswith(".") and path.suffix.lower() in IMAGE_TYPES:
                yield path

def migrate(item):
    source, target = item
    fingerprint = sha(source)
    present = target.exists()
    if not present:
        temp = target.with_name("." + target.name + ".partial")
        shutil.copyfile(source, temp)
        if sha(temp) != fingerprint:
            raise OSError(f"Copy hash mismatch: {target}")
        if target.exists():
            raise FileExistsError(target)
        temp.rename(target)
    elif sha(target) != fingerprint:
        raise OSError(f"Conflicting destination: {target}")
    return fingerprint, "existing" if present else "copied"

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("pack", "source_game", "game", "report"):
        parser.add_argument(arg, type=Path)
    args = parser.parse_args()
    args.report.mkdir(parents=True, exist_ok=True)
    pack = args.game / "Graphics/IFPack"
    source_graphics = args.source_game / "Graphics"
    items = [(src, pack / pack_path(src.relative_to(args.pack))) for src in images(args.pack)]
    items.extend((src, args.game / src.relative_to(args.source_game)) for src in images(source_graphics))
    seen = {}
    unique_items = []
    duplicates = []
    for src, dst in items:
        key = str(dst).casefold()
        if key in seen:
            duplicates.append((src, dst, seen[key]))
        else:
            seen[key] = src
            unique_items.append((src, dst))
    for src, dst, previous in duplicates:
        if sha(src) != sha(previous):
            raise ValueError(f"Collision at {dst}: {src} and {previous}")
    needed = sum(src.stat().st_size for src, dst in unique_items if not dst.exists())
    if needed + 64 * len(unique_items) > shutil.disk_usage(args.game).free:
        raise OSError(f"Insufficient space for {needed:,} bytes of new sprites")
    for folder in {dst.parent for _, dst in unique_items}:
        folder.mkdir(parents=True, exist_ok=True)
    failures = 0
    counters = Counter()
    print(f"Verifying {len(items):,} source images", flush=True)
    with (args.report / "sprite-manifest.tsv").open("w", newline="", encoding="utf8") as out, \
         (args.report / "sprite-errors.txt").open("w", encoding="utf8") as errors, \
         ThreadPoolExecutor(max_workers=12) as pool:
        writer = csv.writer(out, delimiter="\t")
        writer.writerow(["source", "destination", "sha256", "status"])
        def checked(item):
            try:
                return migrate(item)
            except OSError as exc:
                return "", str(exc)
        for number, ((src, dst), (digest, status)) in enumerate(zip(unique_items, pool.map(checked, unique_items)), 1):
            if not digest:
                failures += 1
                errors.write(f"{src}\t{dst}\t{status}\n")
            writer.writerow([src, dst.relative_to(args.game), digest, status])
            counters[status if digest else "failed"] += 1
            if number % 10000 == 0:
                out.flush()
                print(f"{number:,}/{len(unique_items):,}", flush=True)
        for src, dst, _ in duplicates:
            digest = sha(src)
            if not dst.is_file() or sha(dst) != digest:
                failures += 1
                errors.write(f"Duplicate failed verification: {src}\t{dst}\n")
            writer.writerow([src, dst.relative_to(args.game), digest, "duplicate"])
    if failures:
        raise SystemExit(f"{failures} image failures; see sprite-errors.txt")
    roles = {}
    for credits in (args.source_game / "Data/sprites/Sprite_Credits.csv", args.pack / "Sprite_Credits.csv"):
        with credits.open(encoding="utf-8-sig", newline="") as stream:
            for row in csv.reader(stream):
                if len(row) >= 3:
                    roles[row[0]] = row[2]
    groups = defaultdict(list)
    indexes = defaultdict(set)
    for _, dst in unique_items:
        rel = dst.relative_to(args.game).parts
        if rel[:2] == ("Graphics", "IFPack") and rel[2] in ("Base", "Fusion"):
            stem = dst.stem
            head, body, alt = SPRITE.fullmatch(stem).groups()
            groups[head].append(f"{stem}:{roles.get(stem) or ('alt' if alt else 'main')}")
            if int(head) <= 576 and (not body or int(body) <= 576):
                indexes[rel[2]].add(dst.name)
    index = args.game / "Data/IFPack"
    (index / "roles").mkdir(parents=True, exist_ok=True)
    for head, rows in groups.items():
        (index / "roles" / f"{head}.txt").write_text("\n".join(sorted(rows)) + "\n", encoding="ascii")
    for group, filename in (("Base", "BASE_SPRITES"), ("Fusion", "CUSTOM_SPRITES")):
        (index / filename).write_text("\n".join(sorted(indexes[group])) + "\n", encoding="ascii")
    shutil.copyfile(args.pack / "Sprite_Credits.csv", index / "Sprite_Credits.csv")

    peak = (0, "")
    for directory, children, files in os.walk(args.game):
        names = children + files
        slots = sum(1 + (len(name.encode("utf-16-le")) // 2 + 12) // 13 for name in names) + 2
        if len(names) >= 5000 or slots > 65536:
            raise ValueError(f"FAT32 directory limit exceeded: {directory}: {len(names)} entries, {slots} slots")
        peak = max(peak, (slots, str(Path(directory).relative_to(args.game))))
    report = f"{len(items):,} source images verified: {dict(counters)}, {len(duplicates)} duplicate references.\nPeak FAT32 slot estimate: {peak}.\n"
    (args.report / "sprite-integrity.txt").write_text(report, encoding="utf8")
    print(report, flush=True)

if __name__ == "__main__":
    main()

