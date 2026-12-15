"""Compare generated and prebuilt castings in independent, interleaved runs."""
import json
import statistics
import subprocess
import sys

modes = ["GENERATE", "LIBRARY", "INDIVIDUAL"]
samples = {k: [] for k in modes}
for n in range(int(sys.argv[1]) if len(sys.argv)>1 else 5):
    for mode in modes:
        log = subprocess.check_output(["godot","--headless","-s","tests/asset_cost.gd","--",mode],text=True)
        record = json.loads(log.split("COST "+mode+" ")[1].splitlines()[0])
        if mode != "GENERATE" and (record["map"]["generated"] or not record["map"]["hits"]):
            raise RuntimeError("Incomplete cache. Bake with -- --compare first.")
        samples[mode].append(record)
    modes.append(modes.pop(0))
for mode, records in samples.items():
    print(mode)
    for stage, row in records[0].items():
        values = [sample[stage]["ms"] for sample in records]
        print(f"{stage:10s} {statistics.median(values):7.2f} ms  {row['MiB']:6.2f} MiB  {row['hits']} hits / {row['generated']} generated")
