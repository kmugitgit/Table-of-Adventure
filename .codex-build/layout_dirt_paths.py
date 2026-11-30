"""Lay out the sample paths using the project's existing 47-tile autotiles."""
import json
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read_yy(path):
    return json.loads(re.sub(r",\s*([}\]])", r"\1", path.read_text(encoding="utf-8-sig")))


def decode(data):
    result = []
    i = 0
    while i < len(data):
        count = data[i]
        i += 1
        if count < 0:
            result.extend([data[i]] * -count)
            i += 1
        else:
            result.extend(data[i:i + count])
            i += count
    return result


room_path = ROOT / "rooms/rm_main/rm_main.yy"
source = room_path.read_text(encoding="utf-8")
room = read_yy(room_path)
layer = next(layer for layer in room["layers"] if layer["name"] == "Tiles")
width = layer["tiles"]["SerialiseWidth"]
height = layer["tiles"]["SerialiseHeight"]
original = decode(layer["tiles"]["TileCompressedData"])
assert len(original) == width * height
cells = original.copy()
changed = set()


def path(points, radius):
    for (ax, ay), (bx, by) in zip(points, points[1:]):
        dx, dy = bx - ax, by - ay
        for y in range(max(0, math.floor(min(ay, by) - radius)), min(height, math.ceil(max(ay, by) + radius) + 1)):
            for x in range(max(0, math.floor(min(ax, bx) - radius)), min(width, math.ceil(max(ax, bx) + radius) + 1)):
                t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
                if math.hypot(x - ax - t * dx, y - ay - t * dy) <= radius:
                    i = y * width + x
                    # Keep water and any existing cultivated ground intact.
                    if cells[i] // 48 in (0, 1):
                        cells[i] = 54
                        changed.add((x, y))


# A generous front lane, a return loop, and a narrower waterside approach.
path([(82, 27), (96, 27), (101, 32), (101, 40), (96, 45), (75, 45), (68, 39), (68, 29), (73, 26), (82, 27)], 1.65)
path([(82, 24), (82, 27)], 1.35)
path([(90, 24), (90, 27)], 1.35)
path([(69, 29), (65, 25), (65, 21), (69, 18)], 1.05)
# Broaden the meeting point in front of the two buildings.
path([(85, 27), (90, 27)], 2.25)

gml = (ROOT / "scripts/scr_terrain/scr_terrain.gml").read_text(encoding="utf-8")
masks = json.loads(re.search(r"var masks = (\[[^;]+\]);", gml)[1])
families = json.loads(re.search(r"var families = (\[[^;]+\]);", gml)[1])
lookup = {mask: i for i, mask in enumerate(masks)}
affected = {(x + dx, y + dy) for x, y in changed for dx in (-1, 0, 1) for dy in (-1, 0, 1)
            if 0 <= x + dx < width and 0 <= y + dy < height}

for x, y in affected:
    family = cells[y * width + x] // 48
    def connects(dx, dy):
        nx, ny = x + dx, y + dy
        return 0 <= nx < width and 0 <= ny < height and cells[ny * width + nx] // 48 == family
    n, e, s, w = connects(0, -1), connects(1, 0), connects(0, 1), connects(-1, 0)
    mask = int(n) | int(e) * 4 | int(s) * 16 | int(w) * 64
    for connected, dx, dy, bit in [(n and e, 1, -1, 2), (e and s, 1, 1, 8), (s and w, -1, 1, 32), (w and n, -1, -1, 128)]:
        if connected and connects(dx, dy):
            mask |= bit
    cells[y * width + x] = families[family][lookup[mask]]

encoded = []
i = 0
while i < len(cells):
    end = i + 1
    while end < len(cells) and cells[end] == cells[i]:
        end += 1
    encoded.extend([-(end - i), cells[i]])
    i = end
assert decode(encoded) == cells
assert all(cells[i] == value for i, value in enumerate(original) if value // 48 == 3)
lines = ["          " + ",".join(map(str, encoded[i:i + 32])) + "," for i in range(0, len(encoded), 32)]
updated = re.sub(r'("TileCompressedData":\[)\s*.*?\s*(\],"TileDataFormat")', lambda m: m[1] + "\n" + "\n".join(lines) + "\n        " + m[2], source, count=1, flags=re.S)
room_path.write_text(updated, encoding="utf-8", newline="\n")
assert decode(read_yy(room_path)["layers"][1]["tiles"]["TileCompressedData"]) == cells
print(f"Placed {len(changed)} path cells; water unchanged; compressed tile data verified.")
