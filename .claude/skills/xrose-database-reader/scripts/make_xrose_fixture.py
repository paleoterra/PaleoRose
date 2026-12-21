#!/usr/bin/env python3
"""Generate small .XRose SQLite fixture files for PaleoRose tests.

Usage:
  make_xrose_fixture.py --preset NAME OUT.XRose
  make_xrose_fixture.py --spec SPEC.json OUT.XRose
  make_xrose_fixture.py --list-presets

The schema is copied from a real document (Unit Tests/rtest1.XRose). Layer TYPE
values are the ObjC class names (XRLayerGrid, XRLayerData, XRLayerLineArrow,
XRLayerCore, XRLayerText), not the lowercase names in older docs. Booleans are
written as the text TRUE/FALSE, as the app does. Plot types: 0 petal,
1 histogram, 2 dot, 3 dot deviation, 4 kite.

Spec JSON (all keys optional except layers/datasets as needed):
{
  "window": {"width": 800, "height": 600},
  "geometry": {"sectorCount": 36, ...},          # see GEOMETRY_DEFAULTS
  "colors": [{"id": 1, "red": 0, "green": 0, "blue": 0, "alpha": 1}],
  "tables": [{"name": "t", "columns": ["azimuth"], "rows": [[10], [20]]}],
  "datasets": [{"id": 1, "name": "N", "table": "t", "column": "azimuth",
                "predicate": ""}],
  "layers": [{"type": "grid|data|arrow|core|text", "name": "...",
              "stroke": 1, "fill": 1, "dataset": 1, "plotType": 4, ...}],
  "defects": ["missing_color", "orphan_dataset_ref", "duplicate_layer_name"]
}
"defects" intentionally corrupt the file, to test persistence checking.
"""
import argparse
import base64
import json
import random
import sqlite3
import sys
from pathlib import Path

SCHEMA = """
CREATE TABLE _windowController ( height float, width float );
CREATE TABLE _geometryController ( isEqualArea bool, isPercent bool, MAXCOUNT int, MAXPERCENT float, HOLLOWCORE float, SECTORSIZE float, STARTINGANGLE float, SECTORCOUNT int, RELATIVESIZE float);
CREATE TABLE _layers ( LAYERID INTEGER, TYPE TEXT, VISIBLE bool, ACTIVE bool, BIDIR bool, LAYER_NAME TEXT, LINEWEIGHT float, MAXCOUNT int, MAXPERCENT float, STROKECOLORID INTEGER, FILLCOLORID INTEGER);
CREATE TABLE _colors ( COLORID INTEGER PRIMARY KEY, RED float, BLUE float, GREEN float, ALPHA float);
CREATE TABLE _datasets ( _id INTEGER PRIMARY KEY, NAME TEXT, TABLENAME TEXT, COLUMNNAME text, PREDICATE text,COMMENTS BLOB);
CREATE TABLE _layerText ( LAYERID INTEGER, CONTENTS BLOB, RECT_POINT_X float, RECT_POINT_Y float,RECT_SIZE_HEIGHT float,RECT_SIZE_WIDTH float);
CREATE TABLE _layerLineArrow ( LAYERID INTEGER, DATASET integer, ARROWSIZE float, VECTORTYPE INTEGER,ARROWTYPE INTEGER,SHOWVECTOR bool,SHOWERROR bool);
CREATE TABLE _layerCore ( LAYERID INTEGER, RADIUS float, TYPE bool);
CREATE TABLE _layerGrid ( LAYERID INTEGER, RINGS_ISFIXEDCOUNT bool, RINGS_VISIBLE bool, RINGS_LABELS bool,RINGS_FIXEDCOUNT  INTEGER, RINGS_COUNTINCREMENT INTEGER,RINGS_PERCENTINCREMENT  FLOAT, RINGS_LABELANGLE FLOAT, RINGS_FONTNAME text, RINGS_FONTSIZE float,RADIALS_COUNT INTEGER,RADIALS_ANGLE float,RADIALS_LABELALIGN integer,RADIALS_COMPASSPOINT integer,RADIALS_ORDER integer,RADIALS_FONT text,RADIALS_FONTSIZE float,RADIALS_SECTORLOCK bool, RADIALS_VISIBLE bool, RADIALS_ISPERCENT bool,RADIALS_TICKS bool,RADIALS_MINORTICKS bool,RADIALS_LABELS bool);
CREATE TABLE _layerData ( LAYERID INTEGER, DATASET INTEGER, PLOTTYPE INTEGER, TOTALCOUNT INTEGER,DOTRADIUS  FLOAT);
"""

LAYER_CLASS = {"grid": "XRLayerGrid", "data": "XRLayerData", "arrow": "XRLayerLineArrow",
               "core": "XRLayerCore", "text": "XRLayerText"}

GEOMETRY_DEFAULTS = {"isEqualArea": False, "isPercent": True, "maxCount": 10,
                     "maxPercent": 0.1, "hollowCore": 0.0, "sectorSize": 10.0,
                     "startingAngle": 0.0, "sectorCount": 36, "relativeSize": 1.0}

DEFAULT_COLORS = [
    {"id": 1, "red": 0.0, "green": 0.0, "blue": 0.0, "alpha": 1.0},   # black
    {"id": 2, "red": 0.43, "green": 0.58, "blue": 0.84, "alpha": 1.0},  # blue-ish
    {"id": 3, "red": 0.42, "green": 0.35, "blue": 1.0, "alpha": 1.0},   # red-ish
    {"id": 4, "red": 0.29, "green": 0.17, "blue": 0.72, "alpha": 1.0},
]


def b(value):
    return "TRUE" if value else "FALSE"


def sample_azimuths(n, seed=1):
    rng = random.Random(seed)
    return [round(rng.gauss(45, 20)) % 360 for _ in range(n)]


def quote_ident(name):
    return '"' + name.replace('"', '""') + '"'


def build(spec, out):
    out = Path(out)
    if out.exists():
        out.unlink()
    db = sqlite3.connect(out)
    db.executescript(SCHEMA)
    defects = set(spec.get("defects", []))

    w = spec.get("window")
    if w:
        db.execute("INSERT INTO _windowController VALUES (?,?)", (w.get("height", 600), w.get("width", 800)))

    g = {**GEOMETRY_DEFAULTS, **spec.get("geometry", {})}
    db.execute("INSERT INTO _geometryController VALUES (?,?,?,?,?,?,?,?,?)", (
        b(g["isEqualArea"]), b(g["isPercent"]), g["maxCount"], g["maxPercent"], g["hollowCore"],
        g["sectorSize"], g["startingAngle"], g["sectorCount"], g["relativeSize"]))

    colors = spec.get("colors", DEFAULT_COLORS)
    for c in colors:
        if "missing_color" in defects and c["id"] == 2:
            continue  # layers still reference this id
        db.execute("INSERT INTO _colors VALUES (?,?,?,?,?)",
                   (c["id"], c["red"], c["blue"], c["green"], c.get("alpha", 1.0)))

    for t in spec.get("tables", []):
        cols = ", ".join(f"{quote_ident(c)} NUMERIC" for c in t["columns"])
        db.execute(f"CREATE TABLE {quote_ident(t['name'])} (_id INTEGER PRIMARY KEY, {cols})")
        ph = ",".join("?" * len(t["columns"]))
        names = ", ".join(quote_ident(c) for c in t["columns"])
        db.executemany(f"INSERT INTO {quote_ident(t['name'])} ({names}) VALUES ({ph})", t["rows"])

    for d in spec.get("datasets", []):
        db.execute("INSERT INTO _datasets VALUES (?,?,?,?,?,NULL)",
                   (d["id"], d["name"], d["table"], d["column"], d.get("predicate", "")))

    for i, ly in enumerate(spec.get("layers", [])):
        kind = ly["type"]
        name = ly.get("name", f"{kind.title()} {i}")
        if "duplicate_layer_name" in defects and i > 0:
            name = spec["layers"][0].get("name", f"{spec['layers'][0]['type'].title()} 0")
        db.execute("INSERT INTO _layers VALUES (?,?,?,?,?,?,?,?,?,?,?)", (
            i, LAYER_CLASS[kind], b(ly.get("visible", True)), b(ly.get("active", False)),
            b(ly.get("bidirectional", kind == "data")), name, ly.get("lineWeight", 1.0),
            ly.get("maxCount", 0), ly.get("maxPercent", 0.0), ly.get("stroke", 1), ly.get("fill", 2)))
        ds = ly.get("dataset", 1)
        if "orphan_dataset_ref" in defects and kind in ("data", "arrow"):
            ds = 999
        if kind == "grid":
            db.execute("INSERT INTO _layerGrid VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)", (
                i, "TRUE", "TRUE", "TRUE", ly.get("rings", 4), 2, 0.11, 77.6, "ArialMT", 12.0,
                ly.get("radials", 36), 10.0, 0, 1, 0, "ArialMT", 12.0, "FALSE", "TRUE", "TRUE",
                "TRUE", "TRUE", "TRUE"))
        elif kind == "data":
            db.execute("INSERT INTO _layerData VALUES (?,?,?,?,?)",
                       (i, ds, ly.get("plotType", 0), ly.get("totalCount", 0), ly.get("dotRadius", 2.0)))
        elif kind == "arrow":
            db.execute("INSERT INTO _layerLineArrow VALUES (?,?,?,?,?,?,?)",
                       (i, ds, ly.get("arrowSize", 2.5), ly.get("vectorType", 0), ly.get("arrowType", 1),
                        b(ly.get("showVector", True)), b(ly.get("showError", True))))
        elif kind == "core":
            db.execute("INSERT INTO _layerCore VALUES (?,?,?)", (i, ly.get("radius", 5.0), b(ly.get("coreType", False))))
        elif kind == "text":
            rtf = ly.get("rtf", r"{\rtf1\ansi " + ly.get("text", "Label") + "}")
            db.execute("INSERT INTO _layerText VALUES (?,?,?,?,?,?)", (
                i, base64.b64encode(rtf.encode()), ly.get("x", 0.0), ly.get("y", 0.0),
                ly.get("height", 30.0), ly.get("width", 100.0)))
    db.commit()
    db.close()


def _base(table="measurements", n=60, predicate=""):
    return {
        "tables": [{"name": table, "columns": ["azimuth"], "rows": [[a] for a in sample_azimuths(n)]}],
        "datasets": [{"id": 1, "name": "Field Data", "table": table, "column": "azimuth", "predicate": predicate}],
    }


def preset(name):
    if name == "minimal":
        return {"layers": [{"type": "grid", "name": "Default Grid"}]}
    if name == "kite":
        s = _base()
        s["layers"] = [{"type": "grid", "name": "Default Grid"},
                       {"type": "data", "name": "Kite", "plotType": 4, "totalCount": 60, "maxCount": 11}]
        return s
    if name == "all-plot-types":
        s = _base()
        names = ["Petal", "Histogram", "Dot", "Dot Deviation", "Kite"]
        s["layers"] = [{"type": "grid", "name": "Default Grid"}] + [
            {"type": "data", "name": n, "plotType": i, "totalCount": 60, "maxCount": 11}
            for i, n in enumerate(names)]
        return s
    if name == "all-layer-types":
        s = _base()
        s["layers"] = [{"type": "grid", "name": "Default Grid"},
                       {"type": "core", "name": "Core", "radius": 8.0},
                       {"type": "data", "name": "Petals", "plotType": 0, "totalCount": 60, "maxCount": 11},
                       {"type": "arrow", "name": "Stat Vector", "active": True},
                       {"type": "text", "name": "Note", "text": "Sample", "x": 10, "y": 10}]
        return s
    if name == "multi-dataset-filtered":
        rows = [[a, "north" if i % 2 == 0 else "south"] for i, a in enumerate(sample_azimuths(80))]
        return {
            "tables": [{"name": "measurements", "columns": ["azimuth", "site"], "rows": rows}],
            "datasets": [
                {"id": 1, "name": "North", "table": "measurements", "column": "azimuth", "predicate": "site='north'"},
                {"id": 2, "name": "South", "table": "measurements", "column": "azimuth", "predicate": "site='south'"}],
            "layers": [{"type": "grid", "name": "Default Grid"},
                       {"type": "data", "name": "North", "dataset": 1, "plotType": 0, "totalCount": 40, "maxCount": 11},
                       {"type": "data", "name": "South", "dataset": 2, "plotType": 1, "totalCount": 40, "maxCount": 11}]}
    if name == "orphan-table":
        s = preset("kite")
        s["tables"].append({"name": "unused", "columns": ["strike"], "rows": [[10], [20], [30]]})
        return s
    if name == "defect-missing-color":
        s = preset("kite")
        s["defects"] = ["missing_color"]
        return s
    if name == "defect-dangling-dataset":
        s = preset("kite")
        s["defects"] = ["orphan_dataset_ref"]
        return s
    if name == "defect-duplicate-layer-names":
        s = preset("all-plot-types")
        s["defects"] = ["duplicate_layer_name"]
        return s
    raise SystemExit(f"unknown preset: {name}")


PRESETS = ["minimal", "kite", "all-plot-types", "all-layer-types", "multi-dataset-filtered",
           "orphan-table", "defect-missing-color", "defect-dangling-dataset",
           "defect-duplicate-layer-names"]


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("out", nargs="?")
    p.add_argument("--preset")
    p.add_argument("--spec")
    p.add_argument("--list-presets", action="store_true")
    a = p.parse_args()
    if a.list_presets:
        print("\n".join(PRESETS))
        return
    if not a.out or bool(a.preset) == bool(a.spec):
        p.error("give OUT and exactly one of --preset / --spec")
    spec = preset(a.preset) if a.preset else json.loads(Path(a.spec).read_text())
    build(spec, a.out)
    print(f"wrote {a.out}")


if __name__ == "__main__":
    sys.exit(main())
