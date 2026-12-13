"""Package the exhaustive fork comparison as an offline report."""
import csv
import json
import os
from pathlib import Path

folder = Path(os.environ["CAPTURE_DIR"])
with (folder / "branches.csv").open() as stream:
    reader = csv.reader(stream)
    next(reader)
    rows = []
    for route, pair, order, *values in reader:
        assert order.count("T") == order.count("C") == 4 and len(order) == 8
        serial, parallel, first, second, both = map(float, values)
        assert 0 <= both <= second < parallel and 0 < first < serial
        rows.append([route, pair, order, serial, parallel, first, second, both])
assert len({tuple(row[:3]) for row in rows}) == len(rows) == 420
template = Path(__file__).with_suffix(".html").read_text()
(folder / "branches.html").write_text(template.replace("ALL_SCHEDULES", json.dumps(rows)))
