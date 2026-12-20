"""Compare inspection PNGs from the same renderer. Requires Pillow."""

import argparse
import base64
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageStat


def viewer(before, after, output):
    if output.suffix.lower() != ".html":
        raise SystemExit("Choose an HTML file for the viewer")
    pairs = []
    for path in sorted(before.glob("*.png"), key=lambda p: (p.stem != "teeth", p.name)):
        images = ["data:image/png;base64," + base64.b64encode(p.read_bytes()).decode("ascii")
                  for p in (path, after / path.name)]
        pairs.append([path.stem.capitalize(), *images])
    template = Path(__file__).with_name("gallery.html").read_text(encoding="utf-8")
    payload = json.dumps(pairs).replace("<", "\\u003c")
    output.write_text(template.replace("/*DATA*/", payload), encoding="utf-8")


def light_stats(image, mask):
    rgb = image.convert("RGB")
    stats = ImageStat.Stat(rgb, mask)
    red, green, blue = rgb.split()
    peak = ImageChops.lighter(red, ImageChops.lighter(green, blue))
    clipped = peak.histogram(mask)[255] / stats.count[0]
    return f"mean RGB {sum(stats.mean)/3:.1f}, channel at 255 {clipped:.2%}"


def compare(before, after, output, lighting=False):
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
            if lighting:
                # Ignore alpha and differences of one or two code values.
                rgb = ImageChops.lighter(ImageChops.lighter(r, g), b_channel)
                mask = rgb.point(lambda x: 255 if x > 2 else 0)
                samples = mask.histogram()[255]
                if samples:
                    print(f"  {samples} pixels | {light_stats(a, mask)} → {light_stats(b, mask)}")
            if output:
                maximum.point(lambda x: min(x * 8, 255)).save(output / name)
    return changed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("--diff", type=Path, help="write 8x amplified difference maps")
    parser.add_argument("--exact", action="store_true", help="fail on any changed pixel")
    parser.add_argument("--lighting", action="store_true",
                        help="compare brightness and saturation where RGB changes by more than 2/255")
    parser.add_argument("--viewer", type=Path, help="write a standalone HTML slider with embedded PNGs")
    args = parser.parse_args()
    pixels = compare(args.before, args.after, args.diff, args.lighting)
    if args.viewer:
        viewer(args.before, args.after, args.viewer)
    if args.exact and pixels:
        raise SystemExit(f"{pixels} pixels differ across the gallery")
