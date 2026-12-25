#!/usr/bin/env python3
"""Builds Flagify/Resources/CapitalDots.json: where each capital goes on the maps.

Reads the places from Flagify/Models/Capital.swift and puts them on the same maps as
MapShapes.json, so run it after build_map_shapes.py, with the same argument:

    python3 scripts/build_capital_dots.py <what build_map_shapes.py takes>

Each entry is [x, y] in map units, with [x, y] in the close-up after it if there is one.
"""
import json
import math
import re
import sys

import shapely
from shapely.geometry import Point, Polygon, box

import build_map_shapes as maps

CAPITAL_SWIFT = maps.ROOT / "Flagify/Models/Capital.swift"
OUTPUT = maps.ROOT / "Flagify/Resources/CapitalDots.json"
# How far outside its country's simplified outline a capital on the coast may end up, in map units.
TOLERANCE = 15


def frame(name):
    """The map's projection, frame and scale, as in build_map_shapes.build."""
    (lat, lon), must_show = maps.CONTINENTS[name]
    projection = maps.Projection(lat, lon)
    corners = [projection.point(lon, lat) for lat, lon in must_show]
    xs, ys = [c[0] for c in corners], [c[1] for c in corners]
    pad = 0.02 * (max(xs) - min(xs))
    width = max(xs) - min(xs) + 2 * pad
    edges = box(min(xs) - pad, min(ys) - pad, max(xs) + pad, max(ys) + pad)
    return projection, edges, maps.UNITS / width


def close_up(code, parts, projection, edges, point, side_on_map, scale):
    """The same point in the country's close-up, or None if that crops it."""
    kept = [p for p in parts if not (code in maps.OUTLIERS and maps.OUTLIERS[code].contains(p.centroid))]
    islands = [p for p in shapely.get_parts(projection.polygons(kept)) if p.intersects(edges)]
    x0, y0, x1, y1 = maps.main_group(islands)
    side = max(x1 - x0, y1 - y0) * 1.9
    assert abs(side * scale - side_on_map) < 5, f"{code}: MapShapes.json was built from other data"
    x = ((point[0] - (x0 + x1) / 2) / side + 0.5) * maps.INSET_UNITS
    y = ((point[1] - (y0 + y1) / 2) / side + 0.5) * maps.INSET_UNITS
    # The close-up is shown as a circle.
    if math.hypot(x - maps.INSET_UNITS / 2, y - maps.INSET_UNITS / 2) > 0.45 * maps.INSET_UNITS:
        return None
    return [round(x), round(y)]


def outline(rings):
    points = [list(zip(ring[::2], ring[1::2])) for ring in rings]
    shapes = [shapely.make_valid(Polygon(p)) if len(p) > 2 else Point(*p[0])
              for p in points if p]
    return shapely.unary_union(shapes)


def main():
    capitals = {code: (float(lat), float(lon)) for code, lat, lon in re.findall(
        r'Capital\(code: "([\w-]+)", name: "[^"]+", latitude: ([-\d.]+), longitude: ([-\d.]+)',
        CAPITAL_SWIFT.read_text())}
    countries, _, _ = maps.load(sys.argv[1])
    dots, stray = {}, []
    for name, continent in json.loads(maps.OUTPUT.read_text()).items():
        projection, edges, scale = frame(name)
        left, top = edges.bounds[:2]
        for code, shape in continent["countries"].items():
            if code not in capitals:
                print(f"{name}: no capital for {code}")
                continue
            lat, lon = capitals[code]
            point = projection.point(lon, lat)
            dot = [round((point[0] - left) * scale), round((point[1] - top) * scale)]
            off = outline(shape["rings"]).distance(Point(*dot))
            if off > TOLERANCE:
                stray.append(f"{code} by {off:.0f}")
            if "inset" in shape:
                inner = close_up(code, countries[code], projection, edges, point, shape["inset"]["side"], scale)
                if inner:
                    dot += inner
                else:
                    print(f"{name}: {code} is outside its close-up")
            dots[code] = dot
    print("Capitals off their country:", ", ".join(stray) or "none")
    print("Not on any map:", ", ".join(sorted(set(capitals) - set(dots))) or "none")
    OUTPUT.write_text(json.dumps(dots, separators=(",", ":"), sort_keys=True) + "\n")
    print(f"{OUTPUT.relative_to(maps.ROOT)}: {len(dots)} capitals")


if __name__ == "__main__":
    main()
