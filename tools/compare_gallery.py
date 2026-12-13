"""Compare inspection PNGs from the same renderer. Requires Pillow."""

import argparse
from pathlib import Path

from PIL import Image, ImageChops


def compare(before, after, output):
    reference = {p.name for p in before.glob("*.png")}
    candidate = {p.name for p in after.glob("*.png")}
    if not reference or reference != candidate:
        raise SystemExit(f"Expected matching nonempty galleries. Unpaired files {sorted(reference ^ candidate)}")
    if output:
        if output.resolve() in (before.resolve(), after.resolve()):
            raise SystemExit("Choose a separate directory for differences")
        output.mkdir(parents=True, exist_ok=True)
    changed = 0
    for name in sorted(reference):
        with Image.open(before / name) as a, Image.open(after / name) as b:
            if a.size != b.size:
                raise SystemExit(f"{name} size changed from {a.size} to {b.size}")
            diff = ImageChops.difference(a.convert("RGBA"), b.convert("RGBA"))
            r, g, b_channel, alpha = diff.split()
            maximum = ImageChops.lighter(ImageChops.lighter(r, g), ImageChops.lighter(b_channel, alpha))
            histogram = maximum.histogram()
            count = a.width * a.height - histogram[0]
            peak = maximum.getextrema()[1]
            changed += count
            print(f"{name} | {count} changed pixels | peak channel difference {peak}/255")
            if output:
                maximum.point(lambda x: min(x * 8, 255)).save(output / name)
    return changed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("--diff", type=Path, help="write 8x amplified difference maps")
    parser.add_argument("--exact", action="store_true", help="fail on any changed pixel")
    args = parser.parse_args()
    pixels = compare(args.before, args.after, args.diff)
    if args.exact and pixels:
        raise SystemExit(f"{pixels} pixels differ across the gallery")
