#!/usr/bin/env python3
"""Builds Flagify/Resources/Landmarks.json: the seas, rivers, lakes, mountains and deserts
that Atlas mode can show, on the same maps as MapShapes.json.

Source: Natural Earth 1:10m physical files (public domain). Run it after build_map_shapes.py:

    mkdir natural-earth-physical && cd natural-earth-physical
    for name in geography_marine_polys geography_regions_polys lakes rivers_lake_centerlines; do
      curl -fLO https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/geojson/ne_10m_$name.geojson
    done
    cd ..
    python3 -m pip install shapely
    python3 scripts/build_landmarks.py natural-earth-physical

SOURCES says where each landmark's shape comes from and MAPS which continents show it. The
names and everything else that people read are in Flagify/Models/Landmark.swift.
"""
import concurrent.futures
import json
import math
import pathlib
import random
import re
import sys

import shapely
from shapely.geometry import MultiLineString, MultiPolygon, Point, Polygon, box, shape

import build_map_shapes as maps
from build_capital_dots import frame

LANDMARK_SWIFT = maps.ROOT / "Flagify/Models/Landmark.swift"
OUTPUT = maps.ROOT / "Flagify/Resources/Landmarks.json"

DETAIL = 8         # simplification, in map units
UNDER_LAND = 60    # how far a sea runs under the land, which is drawn on top of it
SPACING = 0.028    # between the little peaks of a mountain range, as a share of the view
MARGIN = 550       # kept free around every landmark, in map units
SEA_REACH = 1_200   # how far beyond the countries' map a sea may widen this one


def marine(*names):
    return ("marine", names)


def region(*ids):
    return ("region", ids)


def lake(*names):
    return ("lake", names)


def river(*numbers, mouth=(), keep=None):
    """`numbers` are Natural Earth's rivernum. `mouth` names estuaries it files under seas.
    `keep` has a lon/lat box to stay inside for some of the numbers."""
    return ("river", numbers, mouth, keep or {})


# Where each shape comes from. Natural Earth cuts large waters into smaller ones: those that
# are named here belong to the landmark on every map.
SOURCES = {
    # Oceans and seas
    "atlantic-ocean": marine("Atlantic Ocean", "Sargasso Sea"),
    "pacific-ocean": marine("Pacific Ocean"),
    "indian-ocean": marine("Indian Ocean"),
    "arctic-ocean": marine(
        "Arctic Ocean", "Barents Sea", "Beaufort Sea", "Chukchi Sea", "East Siberian Sea", "Greenland Sea", "Kara Sea",
        "Laptev Sea", "Lincoln Sea", "White Sea"),
    "mediterranean-sea": marine(
        "Mediterranean Sea", "Adriatic Sea", "Aegean Sea", "Ionian Sea", "Tyrrhenian Sea", "Balearic Sea",
        "Ligurian Sea", "Alboran Sea", "Sea of Crete", "Gulf of Lion", "Gulf of Gabès", "Gulf of Sidra"),
    "adriatic-sea": marine("Adriatic Sea"),
    "aegean-sea": marine("Aegean Sea", "Sea of Crete"),
    "north-sea": marine("North Sea", "Wadden Sea"),
    "norwegian-sea": marine("Norwegian Sea"),
    "baltic-sea": marine("Baltic Sea", "Gulf of Bothnia", "Gulf of Finland", "Gulf of Riga", "Bay of Mecklenburg"),
    "black-sea": marine("Black Sea", "Sea of Azov"),
    "bay-of-biscay": marine("Bay of Biscay"),
    "english-channel": marine("English Channel"),
    "red-sea": marine("Red Sea", "Gulf of Suez", "Gulf of Aqaba"),
    "gulf-of-aden": marine("Gulf of Aden"),
    "gulf-of-guinea": marine("Gulf of Guinea", "Bight of Benin", "Bight of Biafra"),
    "mozambique-channel": marine("Mozambique Channel"),
    "persian-gulf": marine("Persian Gulf"),
    "arabian-sea": marine("Arabian Sea"),
    "bay-of-bengal": marine("Bay of Bengal"),
    "south-china-sea": marine("South China Sea", "Gulf of Tonkin", "Gulf of Thailand"),
    "east-china-sea": marine("East China Sea", "Hangzhouwan"),
    "yellow-sea": marine("Yellow Sea", "Bohai Sea"),
    "sea-of-japan": marine("Sea of Japan", "East Korea Bay", "Strait of Tartary"),
    "caribbean-sea": marine("Caribbean Sea", "Gulf of Honduras", "Gulf of Urabá"),
    "gulf-of-mexico": marine("Gulf of Mexico", "Bay of Campeche"),
    "hudson-bay": marine("Hudson Bay", "James Bay"),
    "baffin-bay": marine("Baffin Bay", "Melville Bay"),
    "bering-sea": marine("Bering Sea", "Bristol Bay", "Norton Sound", "Gulf of Anadyr"),
    "gulf-of-alaska": marine("Gulf of Alaska", "Prince William Sound"),
    "gulf-of-california": marine("Gulf of California"),
    "rio-de-la-plata": marine("Río de la Plata"),
    "tasman-sea": marine("Tasman Sea"),
    "coral-sea": marine("Coral Sea", "Great Barrier Reef", "Gulf of Papua"),
    "arafura-sea": marine("Arafura Sea"),
    "timor-sea": marine("Timor Sea", "Joseph Bonaparte Gulf"),
    "solomon-sea": marine("Solomon Sea"),
    "great-australian-bight": marine("Great Australian Bight"),
    "gulf-of-carpentaria": marine("Gulf of Carpentaria"),
    # Rivers
    "nile": river(4, 5, 9, 14, 16, 17),  # From Lake Victoria: the White Nile
    "congo": river(37, 41, 43, 45),      # With the Lualaba, its upper course
    "niger": river(59),
    "zambezi": river(70),
    "orange": river(98, 222),
    "limpopo": river(336),
    "danube": river(25, 38),
    "rhine": river(105, 140, 150),
    "volga": river(68),
    "thames": river(302),
    "seine": river(129),
    "loire": river(178, 178000),
    "rhone": river(255),
    "elbe": river(160),
    "po": river(219),
    "dnieper": river(116),
    "ganges": river(55),
    "indus": river(56),
    "brahmaputra": river(42, 51),
    "yangtze": river(1, 15, 18, mouth=["Yangtze"]),
    "yellow-river": river(66, 95),
    "mekong": river(40, 46),
    "tigris": river(120, 135),
    "euphrates": river(62, 65, 69),
    "irrawaddy": river(138),
    "amur": river(72, 93),
    "mississippi": river(3, 156),
    "missouri": river(8),
    "ohio": river(92),
    "colorado": river(163),
    "rio-grande": river(110),
    "yukon": river(53),
    "mackenzie": river(34),
    "columbia": river(64, mouth=["Columbia River"]),  # 103 has that name too, but it's the Snake
    "st-lawrence": river(23, mouth=["Saint Lawrence River"]),
    "amazon": river(2, mouth=["Amazon"]),
    "orinoco": river(75),
    # Number 36 is the Paraguay as far as Corrientes, at 27.3 degrees south, then the Paraná.
    "parana": river(99, 36, keep={36: (-62, -35, -50, -27.27)}),
    "paraguay": river(36, keep={36: (-62, -27.27, -50, -10)}),
    "sao-francisco": river(104),
    "madeira": river(91),
    "rio-negro": river(78),
    "murray": river(54, 97),
    "darling": river(86),
    "sepik": river(601),
    "waikato": river(274),
    # Lakes
    "caspian-sea": marine("Caspian Sea", "Garabogazköl"),
    "aral-sea": lake("South Aral Sea", "North Aral Sea"),
    "dead-sea": lake("Dead Sea"),
    "lake-victoria": lake("Nyanza"),
    "lake-tanganyika": lake("Tanganyika"),
    "lake-malawi": lake("Malawi"),
    "lake-chad": lake("Chad"),
    "lake-ladoga": lake("Ladoga"),
    "lake-baikal": lake("Baikal"),
    "lake-superior": lake("Superior"),
    "lake-michigan": lake("Michigan"),
    "lake-huron": lake("Huron", "Georgian Bay"),
    "lake-erie": lake("Erie"),
    "lake-ontario": lake("Ontario"),
    "great-bear-lake": lake("Great Bear"),
    "lake-winnipeg": lake("Winnipeg"),
    "great-salt-lake": lake("Great Salt"),
    "lake-titicaca": lake("Titicaca"),
    "lake-maracaibo": marine("Lake Maracaibo"),
    "lake-eyre": lake("Eyre North", "Eyre South"),
    "lake-taupo": lake("Taupō"),
    # Mountains, by Natural Earth's name
    "atlas-mountains": region("Atlas Mountains"),
    "drakensberg": region("Drakensberg"),
    "ethiopian-highlands": region("Ethiopian Highlands"),
    "alps": region("Alps"),
    "pyrenees": region("Pyrenees"),
    "carpathians": region("Carpathian Mountains"),
    "apennines": region("APPENNINI"),
    "caucasus": region("Caucasus Mountains"),
    "urals": region("Ural Mountains"),
    "scandinavian-mountains": region("Scandinavian Mountains"),
    "balkan-mountains": region("Balkan Mountains"),
    "himalayas": region("Himalayas"),
    "hindu-kush": region("Hindu Kush"),
    "tian-shan": region("Tian Shan"),
    "altai": region("Altai Mountains"),
    "zagros": region("Zagros Mountains"),
    "rocky-mountains": region("Rocky Mountains"),
    "appalachians": region("Appalachian Mountains"),
    "sierra-nevada": region("Sierra Nevada"),
    "cascade-range": region("Cascade Range"),
    "alaska-range": region("Alaska Range"),
    "sierra-madre-occidental": region("Sierra Madre Occidental"),
    "andes": region("Andes"),
    "guiana-highlands": region(1730072595),
    "brazilian-highlands": region("Brazilian Highlands"),
    "great-dividing-range": region("Great Dividing Range"),
    "southern-alps": region("Southern Alps/Kā Tiritiri o te Moana"),
    "new-guinea-highlands": region("New Guinea Highlands"),
    "macdonnell-ranges": region("MacDonnell Ranges"),
    # Deserts
    "sahara": region("Sahara"),
    "kalahari": region("Kalahari Desert"),
    "namib": region("Namib"),
    "gobi": region("Gobi Desert"),
    "rub-al-khali": region("Rub' al Khali"),
    "thar": region("Thar Desert"),
    "taklamakan": region("Taklamakan"),
    "sonoran-desert": region("Sonoran Desert"),
    "chihuahuan-desert": region("Chihuahuan Desert"),
    "atacama": region("Atacama Desert"),
    "great-victoria-desert": region("Great Victoria Desert"),
    "great-sandy-desert": region("Great Sandy Desert"),
    "gibson-desert": region("Gibson Desert"),
    "simpson-desert": region("Simpson Desert"),
}

# What each map shows. Waters and mountains between two continents are on both.
MAPS = {
    "Africa": """atlantic-ocean indian-ocean mediterranean-sea red-sea gulf-of-aden gulf-of-guinea mozambique-channel
        nile congo niger zambezi orange limpopo lake-victoria lake-tanganyika lake-malawi lake-chad
        atlas-mountains drakensberg ethiopian-highlands sahara kalahari namib""",
    "Asia": """indian-ocean pacific-ocean arabian-sea bay-of-bengal south-china-sea east-china-sea yellow-sea
        sea-of-japan persian-gulf caspian-sea aral-sea dead-sea lake-baikal
        ganges indus brahmaputra yangtze yellow-river mekong tigris euphrates irrawaddy amur
        himalayas hindu-kush tian-shan altai zagros caucasus gobi rub-al-khali thar taklamakan""",
    "Europe": """atlantic-ocean arctic-ocean mediterranean-sea north-sea norwegian-sea baltic-sea black-sea adriatic-sea aegean-sea
        bay-of-biscay english-channel lake-ladoga
        danube rhine volga thames seine loire rhone elbe po dnieper
        alps pyrenees carpathians apennines caucasus urals scandinavian-mountains balkan-mountains""",
    "North America": """pacific-ocean atlantic-ocean arctic-ocean caribbean-sea gulf-of-mexico hudson-bay baffin-bay
        bering-sea gulf-of-alaska gulf-of-california
        mississippi missouri ohio colorado rio-grande yukon mackenzie columbia st-lawrence
        lake-superior lake-michigan lake-huron lake-erie lake-ontario great-bear-lake lake-winnipeg great-salt-lake
        rocky-mountains appalachians sierra-nevada cascade-range alaska-range sierra-madre-occidental
        sonoran-desert chihuahuan-desert""",
    "Oceania": """pacific-ocean indian-ocean tasman-sea coral-sea arafura-sea timor-sea solomon-sea
        great-australian-bight gulf-of-carpentaria murray darling sepik waikato lake-eyre lake-taupo
        great-dividing-range southern-alps new-guinea-highlands macdonnell-ranges
        great-victoria-desert great-sandy-desert gibson-desert simpson-desert""",
    "South America": """pacific-ocean atlantic-ocean caribbean-sea rio-de-la-plata
        amazon orinoco parana paraguay sao-francisco madeira rio-negro lake-titicaca lake-maracaibo
        andes guiana-highlands brazilian-highlands atacama""",
}

# Two regions share a name; the landmark is the one that touches this lon/lat box.
WHERE = {"sierra-nevada": box(-125, 34, -115, 42)}

# Filed under seas, but drawn on top of the land like any lake.
LAKES = {"caspian-sea", "lake-maracaibo"}
OCEANS = ["atlantic-ocean", "pacific-ocean", "indian-ocean", "arctic-ocean"]
# Waters that don't count as part of another ocean, even on a map that doesn't name them.
ENCLOSED = {*SOURCES["arctic-ocean"][1], "Red Sea", "Gulf of Suez", "Gulf of Aqaba", "Black Sea", "Sea of Azov", "Sea of Marmara", "Bosporus",
            "Dardanelles", "Caspian Sea", "Garabogazköl", "Persian Gulf", "Mediterranean Sea", "Adriatic Sea",
            "Aegean Sea", "Ionian Sea", "Tyrrhenian Sea", "Balearic Sea", "Ligurian Sea", "Alboran Sea",
            "Sea of Crete", "Gulf of Lion", "Gulf of Gabès", "Gulf of Sidra", "Baltic Sea", "Gulf of Bothnia",
            "Gulf of Finland", "Gulf of Riga", "Bay of Mecklenburg", "Kattegat", "Øresund", "Hudson Bay", "James Bay",
            "Foxe Basin", "Yangtze", "Amazon", "Columbia River", "Saint Lawrence River", "Lake Maracaibo",
            "Lake Pontchartrain", "Patos Lagoon", "Río de la Plata", "Husky Lakes"}


class Data:
    def __init__(self, folder):
        def features(name):
            path = pathlib.Path(folder) / f"ne_10m_{name}.geojson"
            for feature in json.loads(path.read_text())["features"]:
                yield {k.lower(): v for k, v in feature["properties"].items()}, shape(feature["geometry"])

        self.marine, self.regions, self.lakes, self.rivers = {}, {}, {}, {}
        for p, g in features("geography_marine_polys"):
            self.marine.setdefault(p["name_en"] or p["name"] or f"unnamed {p['ne_id']}", []).append(g)
        for p, g in features("geography_regions_polys"):
            if p["featurecla"] in ("Range/mtn", "Plateau", "Desert"):
                for key in {p["ne_id"], p["name_en"] or p["name"], p["name"]}:
                    self.regions.setdefault(key, []).append(g)
        for p, g in features("lakes"):
            for key in {p["name_en"], p["name"]} - {None}:
                self.lakes.setdefault(key, []).append(g)
        for p, g in features("rivers_lake_centerlines"):
            self.rivers.setdefault(p["rivernum"], []).append(g)

    def areas(self, code):
        """The landmark's areas as lon/lat polygons."""
        source = SOURCES[code]
        if source[0] == "river":
            return [g for name in source[2] for g in self.marine[name]]
        table = {"marine": self.marine, "region": self.regions, "lake": self.lakes}[source[0]]
        found = [g for name in source[1] for g in table.get(name, [])]
        if code in WHERE:
            found = [g for g in found if g.intersects(WHERE[code])]
        assert found, f"{code} isn't in the data"
        return found

    def lines(self, code):
        _, numbers, _, keep = SOURCES[code]
        parts = [g.intersection(box(*keep[n])) if n in keep else g for n in numbers for g in self.rivers[n]]
        return shapely.unary_union(parts)


# MARK: Projecting

def near_cells(projection):
    """5 degree squares of the globe that are well inside the half around the map."""
    for lon in range(-180, 180, 5):
        for lat in range(-90, 90, 5):
            corners = [(lon, lat), (lon + 5, lat), (lon, lat + 5), (lon + 5, lat + 5)]
            if min(projection.cos_distance(*c) for c in corners) > -0.1:
                yield box(lon, lat, lon + 5, lat + 5)


def project_areas(areas, projection, cells):
    """Projects polygons of any size. Oceans would turn inside out, so it goes square by square."""
    out = []
    for area in areas:
        area = shapely.make_valid(area)
        shapely.prepare(area)
        for cell in cells:
            if not area.intersects(cell):
                continue
            piece = maps.only_polygons(shapely.make_valid(area.intersection(cell)))
            for part in shapely.get_parts(piece):
                holes = [projection.ring([c[:2] for c in r.coords]) for r in part.interiors]
                flat = Polygon(projection.ring([c[:2] for c in part.exterior.coords]), holes)
                out.append(shapely.make_valid(flat))
    # The seams between the squares are up to a rounding error apart.
    return shapely.unary_union([p.buffer(30, join_style="mitre") for p in out]).buffer(-30, join_style="mitre")


def project_lines(lines, projection):
    out = []
    for line in shapely.get_parts(lines):
        if line.geom_type != "LineString":
            continue
        out.append([projection.point(*c[:2]) for c in line.coords])
    merged = shapely.line_merge(MultiLineString([p for p in out if len(p) > 1]))
    return merged if merged.geom_type == "MultiLineString" else MultiLineString([merged])


# MARK: Writing

def lines_out(lines):
    out = []
    for line in shapely.get_parts(lines):
        flat, last = [], None
        for x, y in line.coords:
            q = (round(x), round(y))
            if q != last:
                flat += q
                last = q
        if len(flat) >= 4:
            out.append(flat)
    return out


def middle(area):
    """The point furthest from the edges, and how far that is."""
    largest = max(shapely.get_parts(area), key=lambda p: p.area)
    circle = shapely.maximum_inscribed_circle(largest, tolerance=5)
    return circle.coords[0], circle.length


def area_spots(area):
    """Where the name may go: the roomiest point, then the next ones away from it."""
    spots, left = [], area
    first = None
    while len(spots) < 5:
        left = maps.only_polygons(shapely.make_valid(left))
        if left.is_empty:
            break
        point, room = middle(left)
        first = first or room
        if room < 0.35 * first:
            break
        spots.append([round(point[0]), round(point[1])])
        left = left.difference(Point(point).buffer(max(room * 1.2, 250)))
    return spots


def line_spots(lines):
    longest = max(shapely.get_parts(lines), key=lambda p: p.length)
    return [[round(v) for v in longest.interpolate(share, normalized=True).coords[0]]
            for share in (0.5, 0.35, 0.65, 0.2, 0.8)]


def texture(area, code, spacing):
    """Evenly spread points inside a mountain range or desert."""
    dice = random.Random(code)
    inner = area.buffer(-spacing * 0.22)
    x0, y0, x1, y1 = area.bounds
    points, row, y = [], 0, y0
    while y <= y1:
        x = x0 + (spacing / 2 if row % 2 else 0)
        while x <= x1:
            p = Point(x + dice.uniform(-0.22, 0.22) * spacing, y + dice.uniform(-0.18, 0.18) * spacing)
            if inner.contains(p):
                points += [round(p.x), round(p.y)]
            x += spacing
        y += spacing * 0.72
        row += 1
    return points or [round(v) for v in middle(area)[0]]


def widen(country_view, extents, reach):
    """The part of the map that shows every landmark clear of the edge.

    The countries' map ends where the last country does, which cuts through the Urals. A large sea
    may still run on beyond the edge, and oceans always do: leave those out of `extents`.
    """
    left, top, right, bottom = country_view.bounds
    # How far the map has to grow on each side.
    grow = [0, 0, 0, 0]
    for kind, (x0, y0, x1, y1) in extents:
        for side, beyond in enumerate([left - x0, top - y0, x1 - right, y1 - bottom]):
            # What sticks out costs the rest of the map room, so it gets less around it.
            more = beyond + (MARGIN if beyond < 0 else MARGIN / 2)
            grow[side] = max(grow[side], min(more, SEA_REACH) if kind == "marine" else more)
    return box(round(left - grow[0]), round(top - grow[1]), round(right + grow[2]), round(bottom + grow[3])).intersection(reach)


def build(name, data, land_rings):
    projection, edges, scale = frame(name)
    left, top, right, bottom = edges.bounds
    width, height = (right - left) * scale, (bottom - top) * scale
    country_view = box(0, 0, width, height)
    reach = maps.drawn_part(country_view)

    def to_map(geometry):
        return shapely.make_valid(shapely.transform(geometry, lambda c: (c - [left, top]) * scale))

    land = shapely.unary_union([shapely.make_valid(Polygon(list(zip(r[::2], r[1::2])))) for r in land_rings if len(r) >= 6])
    codes = MAPS[name].split()
    cells = list(near_cells(projection))
    waters = [c for c in codes if SOURCES[c][0] == "marine"]
    raw = {c: to_map(project_areas(data.areas(c), projection, cells)).intersection(reach)
           for c in codes if SOURCES[c][0] != "river"}

    # Waters without a name on this map belong to the ocean they open onto.
    used = {n for c in waters for n in SOURCES[c][1]}
    rest = {n: to_map(project_areas(g, projection, cells)).intersection(reach)
            for n, g in data.marine.items() if n not in used and n not in ENCLOSED}
    rest = {n: g.buffer(6) for n, g in rest.items() if not g.is_empty}
    oceans = [c for c in OCEANS if c in codes]
    changed = True
    while changed:
        changed = False
        for n, g in list(rest.items()):
            shared = {c: g.intersection(raw[c].buffer(6)).area for c in oceans}
            best = max(shared, key=shared.get, default=None)
            if best and shared[best] > 0:
                raw[best] = raw[best].union(g)
                del rest[n]
                changed = True

    lines = {c: to_map(project_lines(data.lines(c), projection)) for c in codes if SOURCES[c][0] == "river"}
    view = widen(country_view, [(SOURCES[c][0], g.bounds) for c, g in {**raw, **lines}.items() if c not in OCEANS], reach)

    out = {}
    for code in codes:
        entry = {}
        kind = SOURCES[code][0]
        if kind == "river":
            course = lines[code].simplify(DETAIL / 2)
            entry["lines"] = lines_out(course)
            visible = course.intersection(view)
            if data.areas(code):
                mouth = to_map(project_areas(data.areas(code), projection, cells)).buffer(4).simplify(DETAIL / 2)
                entry["areas"] = maps.rings(maps.only_polygons(mouth), (0, 0), 1)
                visible = visible.union(mouth.intersection(view))
            entry["spots"] = line_spots(course)
            entry["size"] = round(course.length)
        else:
            area = maps.only_polygons(raw[code])
            visible = maps.only_polygons(area.intersection(view))
            assert not visible.is_empty, f"{code} is outside the map of {name}"
            spots = area_spots(visible)
            is_sea = kind == "marine" and code not in LAKES
            if is_sea:
                # The land hides the rest, so the coast stays as sharp as the outlines.
                under = area.buffer(UNDER_LAND).intersection(land.buffer(5))
                drawn = shapely.unary_union([area.buffer(5), under]).buffer(4).simplify(DETAIL)
                drawn = drawn.intersection(reach)
            else:
                drawn = area.simplify(DETAIL / 2)
            entry["areas"] = maps.rings(maps.only_polygons(drawn), (0, 0), 1, smallest=200 if is_sea else 0)
            entry["spots"] = spots
            entry["size"] = round(math.sqrt(visible.area))
            entry["room"] = round(2 * middle(visible)[1])
            if kind == "region":
                entry["texture"] = texture(area, code, SPACING * max(width, height * 0.8))
        entry["focus"] = [round(v) for v in visible.bounds]
        out[code] = entry
    return {"frame": [round(v) for v in view.bounds], "shapes": out}


def main():
    data = Data(sys.argv[1])
    in_app = set(re.findall(r'Landmark\(id: "([\w-]+)"', LANDMARK_SWIFT.read_text())) if LANDMARK_SWIFT.exists() else set()
    listed = {c for codes in MAPS.values() for c in codes.split()}
    assert listed == set(SOURCES), listed ^ set(SOURCES)
    if in_app != listed:
        print("Landmark.swift differs in", len(in_app ^ listed), sorted(in_app ^ listed)[:5])
    jobs = {}
    with concurrent.futures.ProcessPoolExecutor() as pool:
        for name, continent in json.loads(maps.OUTPUT.read_text()).items():
            land = continent["land"] + [r for c in continent["countries"].values() for r in c["rings"]]
            jobs[name] = pool.submit(build, name, data, land)
    result = {name: job.result() for name, job in jobs.items()}
    for name, landmarks in result.items():
        print(f"{name}: {len(landmarks['shapes'])} landmarks in {landmarks['frame']}")
    OUTPUT.write_text(json.dumps(result, separators=(",", ":"), sort_keys=True) + "\n")
    print(f"{OUTPUT.relative_to(maps.ROOT)}: {OUTPUT.stat().st_size / 1000:.0f} KB")


if __name__ == "__main__":
    main()
