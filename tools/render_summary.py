"""Summarize the native release benchmark without enforcing noisy time limits."""
import json
import math
import os
from pathlib import Path

folder = Path(os.environ["CAPTURE_DIR"])
data = json.loads((folder / "render.json").read_text())
print("### Apple silicon release benchmark")
print(f"\n{data['renderer']} · {data['api']} · {data['resolution']} · "
      f"{data['frames']} frames after {data['warmup']} warmup frames per stage\n")
print("| Kingdom | Median ms | p95 ms | Draw calls | Primitives |")
print("|---|---:|---:|---:|---:|")
for name in ("start", "construction", "complete"):
    row = data["stages"][name]
    if not all(math.isfinite(value) and value > 0 for value in row.values()):
        raise ValueError(f"Invalid benchmark measurements for {name}")
    if (folder / f"{name}.png").stat().st_size < 10000:
        raise ValueError(f"Empty screenshot for {name}")
    print(f"| {name} | {row['median_ms']:.2f} | {row['p95_ms']:.2f} | "
          f"{row['draw_calls']} | {row['primitives']} |")
print("\nWall-clock frame intervals on the hosted runner. Hardware and scheduling vary.")
