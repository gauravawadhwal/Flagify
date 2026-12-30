#!/usr/bin/env python3
"""Builds Flagify/Resources/MapShapes.json, the outlines used by Map mode.

Source: Natural Earth 1:10m "Admin 0" files (public domain): the countries, their parts
(for French Guiana and others that are drawn as part of their owner), and disputed areas.

    mkdir natural-earth && cd natural-earth
    for name in countries map_subunits disputed_areas; do
      curl -fLO https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/geojson/ne_10m_admin_0_$name.geojson
    done
    cd ..
    python3 -m pip install shapely
    python3 scripts/build_map_shapes.py natural-earth

For each continent this projects every country and territory onto a flat map centred on that
continent (Lambert azimuthal equal-area, so sizes are comparable), simplifies the
shared borders together so neighbours never gap or overlap, and writes integer
coordinates. The app only has to scale and draw them.
"""
import collections
import json
import math
import pathlib
import re
import sys

import shapely
from shapely.geometry import MultiPolygon, Point, box, shape

ROOT = pathlib.Path(__file__).resolve().parent.parent
PLACES_SWIFT = [ROOT / "Flagify/Models/Country.swift", ROOT / "Flagify/Models/Territory.swift"]
OUTPUT = ROOT / "Flagify/Resources/MapShapes.json"

EARTH_RADIUS = 6_371_000
UNITS = 10_000        # map width, in output units
INSET_UNITS = 1_000   # zoom-circle width, in output units
DETAIL = 1_400        # simplification: larger keeps more of each border
SPECK = 0.022         # a place smaller than this share of the map's width is marked with a halo
SPECK_DETAIL = 8_000  # simplification of small islands, which people zoom in on further
GROUP_DENSITY = 0.011  # how sparse an island group may be before a close-up crops it
# Land is kept beyond the frame, enough to fill any card from this narrow to this wide.
CARD_SHAPES = (0.6, 2.6)  # width / height
BEYOND = 0.28  # at least this much land above and below the frame, as a share of its width: landmarks need it

# Projection centre (lat, lon) and the points the frame must contain (lat, lon).
CONTINENTS = {
    "Africa": ((3, 18), [(37.5, 10), (-35, 20), (15, -25.5), (12, 51.5), (-20, 59), (-5, 56), (-37.5, -12.3)]),
    "Asia": ((28, 88), [(40, 26), (30, 26), (54, 88), (45, 146), (-10.5, 122), (12, 43), (-6, 141), (50, 47), (-12.6, 96.9)]),
    "Europe": ((53, 15), [(65, -24.5), (71.3, 26), (36, -9.5), (34.7, 25), (61, 52), (45, 41)]),
    "North America": ((40, -92), [(71, -157), (70, -60), (7.2, -80), (13, -59), (48, -53), (55, -165), (83.8, -33)]),
    "Oceania": ((-15, 165), [(-25, 113), (-47.5, 168), (9, 134), (14.5, 169), (2, -157), (-22, -175), (-43.7, 146.5), (20.6, 145), (-25, -129.5)]),
    "South America": ((-20, -60), [(12.5, -72), (-56, -68), (-5, -34.7), (-4, -81.5)]),
}

# Natural Earth files these islands under "Seven seas"; the UN groups them here.
CONTINENT_FIXES = {"mv": "Asia", "mu": "Africa", "sc": "Africa", "sh": "Africa"}

# Territories that Natural Earth's countries leave inside their owner, or lump together.
# The UN puts Christmas Island and the Cocos Islands with Australia; they are on the map of
# Asia because they lie off Indonesia, far from the rest of Oceania.
CARVE = {
    "GUF": ("gf", "South America"),
    "GLP": ("gp", "North America"), "MTQ": ("mq", "North America"),
    "REU": ("re", "Africa"), "MYT": ("yt", "Africa"),
    "BAC": ("ac", "Africa"), "SHT": ("ta", "Africa"),
    "TKL": ("tk", "Oceania"),
    "CXR": ("cx", "Asia"), "CCK": ("cc", "Asia"),
}
# The islands of the Caribbean Netherlands, by their longitude and latitude.
CARIBBEAN_NETHERLANDS = {"bq": Point(-68.29, 12.19), "bq-se": Point(-62.97, 17.49), "bq-sa": Point(-63.24, 17.63)}

# Separate Natural Earth shapes that belong with a country in the app.
MERGE = {
    "SOL": "so",                # Somaliland
    "CYN": "cy", "CNM": "cy",   # Northern Cyprus and the UN buffer zone
    "USG": "cu",                # Guantanamo Bay
}
SKIP = {"ATA", "CLP", "IOA"}    # Antarctica; far-off specks coded as France and Australia
# Outlying islands left out of a country's marker and close-up (lon/lat boxes).
OUTLIERS = {
    "gq": box(5, -2, 6, 0),       # Annobón
    "mu": box(56, -19.9, 64, -10),  # Rodrigues, Agaléga
    "pw": box(130, 2, 133, 6),    # Sonsorol, Tobi
    "ta": box(-11, -41, -9, -40),  # Gough Island
    "pn": box(-129, -26, -124, -23),  # Henderson, Ducie: nobody lives there
}
CRIMEA = Point(34.3, 45.2)      # Drawn as Russia in the source; the UN recognises it as Ukraine


def load(folder):
    """Returns ({code: [polygons]}, {code: continent}, [[polygons] of other land])."""
    def features(name):
        return json.loads((pathlib.Path(folder) / f"ne_10m_admin_0_{name}.geojson").read_text())["features"]

    def polygons(feature):
        return list(shapely.get_parts(shape(feature["geometry"])))

    codes = {code for file in PLACES_SWIFT for code in re.findall(
        r'Country\(name: "[^"]+", flag: "[^"]*", code: "([\w-]+)"', file.read_text())}
    countries, continents, other = collections.defaultdict(list), {}, []
    for feature in features("countries"):
        p = feature["properties"]
        if p["ADM0_A3"] in SKIP:
            continue
        code = MERGE.get(p["ADM0_A3"])
        if code is None:
            code = next((p[k].lower() for k in ("ISO_A2", "ISO_A2_EH") if p[k].lower() in codes), None)
            if p["ADM0_A3"] == "KOS":
                code = "xk"
            if code and code not in continents:
                continents[code] = CONTINENT_FIXES.get(code, p["CONTINENT"])
        if code:
            countries[code] += polygons(feature)
        else:
            other.append(polygons(feature))

    def carve(code, continent, parts):
        for owner in countries:
            countries[owner] = [q for q in countries[owner] if not any(q.equals(part) for part in parts)]
        countries[code], continents[code] = parts, continent

    for feature in features("map_subunits"):
        name = feature["properties"]["SU_A3"]
        if name in CARVE:
            carve(*CARVE[name], polygons(feature))
        elif name == "NLY":
            for code, place in CARIBBEAN_NETHERLANDS.items():
                carve(code, "North America", [q for q in polygons(feature) if q.distance(place) < 0.1])

    crimea = [part for part in countries["ru"] if part.contains(CRIMEA)]
    assert len(crimea) == 1
    countries["ru"].remove(crimea[0])
    countries["ua"].append(crimea[0])

    # The countries file gives Morocco the part of Western Sahara that it controls.
    held = next(shape(f["geometry"]) for f in features("disputed_areas") if f["properties"]["BRK_A3"] == "B19")
    countries["ma"] = split(only_polygons(shapely.unary_union(countries["ma"]).difference(held)))
    countries["eh"] = split(only_polygons(shapely.unary_union([*countries["eh"], held])))

    assert set(countries) == codes == set(continents), "a place has no outline or continent"
    assert all(countries.values()), "a place has no outline"
    assert set(continents.values()) == set(CONTINENTS)
    return countries, continents, other


class Projection:
    """Lambert azimuthal equal-area. Y grows downwards, as on screen."""

    def __init__(self, lat, lon):
        self.lon = math.radians(lon)
        self.sin, self.cos = math.sin(math.radians(lat)), math.cos(math.radians(lat))

    def cos_distance(self, lon, lat):
        lon, lat = math.radians(lon) - self.lon, math.radians(lat)
        return self.sin * math.sin(lat) + self.cos * math.cos(lat) * math.cos(lon)

    def point(self, lon, lat):
        k = EARTH_RADIUS * math.sqrt(2 / (1 + self.cos_distance(lon, lat)))
        dlon, lat = math.radians(lon) - self.lon, math.radians(lat)
        return (round(k * math.cos(lat) * math.sin(dlon), 1),
                round(-k * (self.cos * math.sin(lat) - self.sin * math.cos(lat) * math.cos(dlon)), 1))

    def ring(self, coords):
        out = []
        for a, b in zip(coords, coords[1:]):
            # Split long straight borders so they curve with the map. Work from the
            # same end each time, so both neighbours get identical points.
            steps = max(1, math.ceil(max(abs(a[0] - b[0]), abs(a[1] - b[1]))))
            lo, hi = min(a, b), max(a, b)
            points = [(lo[0] + (hi[0] - lo[0]) * i / steps, lo[1] + (hi[1] - lo[1]) * i / steps)
                      for i in range(steps + 1)]
            if (a, b) != (lo, hi):
                points.reverse()
            out += [self.point(*q) for q in points[:-1]]
        return out + out[:1]

    def polygons(self, parts):
        """Projects the parts within about 100 degrees, joined across the 180° line."""
        projected = []
        for part in parts:
            exterior = [c[:2] for c in part.exterior.coords]
            if min(self.cos_distance(*c) for c in exterior) < -0.2:
                continue
            holes = [self.ring([c[:2] for c in r.coords]) for r in part.interiors]
            projected.append(shapely.make_valid(shapely.Polygon(self.ring(exterior), holes)))
        return only_polygons(shapely.unary_union(projected))


def only_polygons(geometry):
    parts = shapely.get_parts(geometry, return_index=False)
    flat = [q for p in parts for q in shapely.get_parts(p)]
    return MultiPolygon([p for p in flat if p.geom_type == "Polygon" and p.area > 0])


def split(geometry):
    return list(shapely.get_parts(geometry))


def simplify(shapes, tolerance):
    """Simplifies neighbours together, keeping every country's largest part."""
    result = shapely.coverage_simplify(shapes, tolerance)
    for i, before in enumerate(shapes):
        after = only_polygons(shapely.make_valid(result[i]))
        result[i] = after if not after.is_empty else before
    return list(result)


def rings(geometry, origin, scale, smallest=0):
    out = []
    for polygon in shapely.get_parts(geometry):
        if polygon.area * scale * scale < smallest:
            continue
        for ring in [polygon.exterior, *polygon.interiors]:
            flat, last = [], None
            for x, y in ring.coords[:-1]:
                q = (round((x - origin[0]) * scale), round((y - origin[1]) * scale))
                if q != last:
                    flat += q
                    last = q
            if len(flat) >= 6:
                out.append(flat)
    return out


def main_group(parts):
    """The islands a close-up should fit: all of them, unless they'd shrink to specks."""
    parts = sorted(parts, key=lambda p: -p.area)
    group, area, bounds = [], 0, None
    for part in parts:
        b = part.bounds
        wider = b if bounds is None else (min(bounds[0], b[0]), min(bounds[1], b[1]),
                                          max(bounds[2], b[2]), max(bounds[3], b[3]))
        side = max(wider[2] - wider[0], wider[3] - wider[1])
        if group and side > 1.05 * max(bounds[2] - bounds[0], bounds[3] - bounds[1]) \
                and math.sqrt(area + part.area) < GROUP_DENSITY * side:
            continue
        group.append(part)
        area, bounds = area + part.area, wider
    return bounds


def inset(code, parts, named, others, map_scale):
    """A close-up of a small country and whatever surrounds it, in its own square."""
    x0, y0, x1, y1 = main_group(parts)
    side = max(x1 - x0, y1 - y0) * 1.9
    middle = ((x0 + x1) / 2, (y0 + y1) / 2)
    window = box(middle[0] - side / 2, middle[1] - side / 2, middle[0] + side / 2, middle[1] + side / 2)
    keep = [c for c in named if c != code and named[c].intersects(window)]
    near = [o for o in others if o.intersects(window)]
    shapes = simplify([named[code]] + [named[c] for c in keep] + near, side / 200)
    clipped = [only_polygons(s.intersection(window)) for s in shapes]
    origin, scale = window.bounds[:2], INSET_UNITS / side
    return {
        "side": round(side * map_scale),
        "country": rings(clipped[0], origin, scale),
        "land": [r for s in clipped[1:] for r in rings(s, origin, scale, smallest=4)],
    }


def drawn_part(frame):
    """The frame and what may show around it."""
    x0, y0, x1, y1 = frame.bounds
    width, height = x1 - x0, y1 - y0
    reach_x = max(width, height * CARD_SHAPES[1]) / 2
    reach_y = max(height + 2 * BEYOND * width, width / CARD_SHAPES[0]) / 2
    middle = frame.centroid
    return box(middle.x - reach_x, middle.y - reach_y, middle.x + reach_x, middle.y + reach_y)


def build(name, countries, continents, other):
    (lat, lon), must_show = CONTINENTS[name]
    projection = Projection(lat, lon)
    corners = [projection.point(lon, lat) for lat, lon in must_show]
    xs, ys = [c[0] for c in corners], [c[1] for c in corners]
    pad = 0.02 * (max(xs) - min(xs))
    frame = box(min(xs) - pad, min(ys) - pad, max(xs) + pad, max(ys) + pad)
    x0, y0, x1, y1 = frame.bounds
    width, height = x1 - x0, y1 - y0
    reach = drawn_part(frame)

    named = {c: projection.polygons(parts) for c, parts in countries.items()}
    # What each country's marker and close-up cover.
    core = {c: projection.polygons([p for p in countries[c]
                                    if not (c in OUTLIERS and OUTLIERS[c].contains(p.centroid))])
            for c in continents if continents[c] == name}
    named = {c: g for c, g in named.items() if g.intersects(reach)}
    others = [g for g in map(projection.polygons, other) if g.intersects(reach)]

    members = sorted(c for c in continents if continents[c] == name)
    codes = sorted(named)
    simple = simplify([named[c] for c in codes] + others, width / DETAIL)
    # Small islands keep more detail, unless they share a border with something larger.
    small = [i for i, c in enumerate(codes) if math.sqrt(named[c].area) < SPECK * width]
    large = shapely.unary_union([named[c] for i, c in enumerate(codes) if i not in small] + others)
    small = [i for i in small if not named[codes[i]].intersects(large)]
    for i, detailed in zip(small, simplify([named[codes[i]] for i in small], width / SPECK_DETAIL)):
        simple[i] = detailed
    clipped = [only_polygons(s.intersection(reach)) for s in simple]
    by_code = dict(zip(codes, clipped))

    origin, scale = (x0, y0), UNITS / width
    shapes = {}
    for code in members:
        # What is on the map proper: Spain without the Canaries, and so on.
        parts = [p for p in shapely.get_parts(core[code]) if p.intersects(frame)]
        assert parts, f"{code} is outside the {name} frame"
        visible = only_polygons(MultiPolygon(parts).intersection(frame))
        largest = max(shapely.get_parts(visible), key=lambda p: p.area)
        dot = shapely.maximum_inscribed_circle(largest, tolerance=width / 20000).coords[0]
        dot = [round((dot[0] - x0) * scale), round((dot[1] - y0) * scale)]
        bx0, by0, bx1, by1 = visible.bounds
        extent = max(bx1 - bx0, by1 - by0) / width
        size = math.sqrt(visible.area) / width
        is_speck = size < SPECK
        # What the map zooms to: outlying islands count only if they are a fair share of
        # the country, or if it is all small islands.
        pieces = list(shapely.get_parts(visible))
        if not is_speck:
            pieces = [p for p in pieces if p.area >= 0.03 * visible.area]
        fx0, fy0, fx1, fy1 = MultiPolygon(pieces).bounds
        entry = {"dot": dot, "rings": rings(by_code[code], origin, scale, smallest=0 if is_speck else 150),
                 "size": max(1, round(size * UNITS)),
                 "focus": [round((fx0 - x0) * scale), round((fy0 - y0) * scale),
                           round((fx1 - x0) * scale), round((fy1 - y0) * scale)]}
        if is_speck:
            entry["halo"] = (rings(MultiPolygon([visible.convex_hull]).simplify(width / 1000), origin, scale) or [dot])[0]
        if extent < 0.06 or size < 0.028:
            entry["inset"] = inset(code, parts, named, others, scale)
        shapes[code] = entry

    land = [r for code, s in by_code.items() if code not in members
            for r in rings(s, origin, scale, smallest=300)]
    land += [r for s in clipped[len(codes):] for r in rings(s, origin, scale, smallest=300)]
    return {"height": round(height * scale), "countries": shapes, "land": land}


def main():
    countries, continents, other = load(sys.argv[1])
    data = {name: build(name, countries, continents, other) for name in CONTINENTS}
    OUTPUT.parent.mkdir(exist_ok=True)
    OUTPUT.write_text(json.dumps(data, separators=(",", ":"), sort_keys=True) + "\n")
    for name, d in data.items():
        close_ups = [c for c, s in d["countries"].items() if "inset" in s]
        print(f"{name}: {len(d['countries'])} places, {len(close_ups)} with a close-up")
    print(f"{OUTPUT.relative_to(ROOT)}: {OUTPUT.stat().st_size / 1000:.0f} KB")


if __name__ == "__main__":
    main()
