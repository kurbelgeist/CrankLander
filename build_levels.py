#!/usr/bin/env python3
"""Validate authored CrankLander missions and compile source/levels.lua.

Each level is a small header document followed by a TERRAIN section. Terrain
points must run strictly left-to-right from x=0 to x=400. A landing pad must
exactly match one horizontal terrain segment. Optional OBSTACLE headers add
line segments such as relay masts without making the ground non-monotonic.
"""

from __future__ import annotations

import pathlib
import re
import sys


ROOT = pathlib.Path(__file__).resolve().parent
LEVEL_DIR = ROOT / "levels"
OUTPUT = ROOT / "source" / "levels.lua"

REQUIRED = {
    "id", "name", "brief", "gravity", "fuel", "start", "velocity",
    "pad", "stars", "earth", "silver", "gold",
}


class LevelError(Exception):
    pass


def numbers(value: str, count: int, source: pathlib.Path, key: str) -> list[float]:
    try:
        values = [float(part.strip()) for part in value.split(",")]
    except ValueError as exc:
        raise LevelError(f"{source}: {key} must contain numbers") from exc
    if len(values) != count:
        raise LevelError(f"{source}: {key} needs {count} comma-separated values")
    return values


def parse(source: pathlib.Path) -> dict:
    headers: dict[str, str] = {}
    obstacles: list[list[float]] = []
    terrain: list[list[float]] = []
    in_terrain = False

    for line_number, raw in enumerate(source.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.split("##", 1)[0].strip()
        if not line:
            continue
        if line == "TERRAIN:":
            in_terrain = True
            continue
        if in_terrain:
            terrain.append(numbers(line, 2, source, f"terrain line {line_number}"))
            continue
        match = re.match(r"^([A-Z]+):\s*(.+)$", line)
        if not match:
            raise LevelError(f"{source}:{line_number}: expected KEY: value or TERRAIN:")
        key, value = match.group(1).lower(), match.group(2).strip()
        if key == "obstacle":
            obstacles.append(numbers(value, 4, source, "obstacle"))
        elif key in headers:
            raise LevelError(f"{source}:{line_number}: duplicate {key}")
        else:
            headers[key] = value

    missing = sorted(REQUIRED - headers.keys())
    if missing:
        raise LevelError(f"{source}: missing {', '.join(missing)}")
    level = {
        "id": headers["id"],
        "name": headers["name"],
        "brief": headers["brief"],
        "gravity": float(headers["gravity"]),
        "fuel": float(headers["fuel"]),
        "start": numbers(headers["start"], 3, source, "start"),
        "velocity": numbers(headers["velocity"], 2, source, "velocity"),
        "pad": numbers(headers["pad"], 3, source, "pad"),
        "stars": int(headers["stars"]),
        "earth": numbers(headers["earth"], 3, source, "earth"),
        "silver": int(headers["silver"]),
        "gold": int(headers["gold"]),
        "terrain": terrain,
        "obstacles": obstacles,
    }
    validate(level, source)
    return level


def validate(level: dict, source: pathlib.Path) -> None:
    if not re.match(r"^[a-z0-9-]+$", level["id"]):
        raise LevelError(f"{source}: id must use lowercase letters, digits, and hyphens")
    if not 10 <= level["gravity"] <= 50:
        raise LevelError(f"{source}: gravity outside 10..50")
    if not 20 <= level["fuel"] <= 150:
        raise LevelError(f"{source}: fuel outside 20..150")
    sx, sy, _ = level["start"]
    if not (18 <= sx <= 382 and 22 <= sy <= 145):
        raise LevelError(f"{source}: start must be clear of the HUD, edges, and terrain")
    if len(level["terrain"]) < 3:
        raise LevelError(f"{source}: terrain needs at least three points")
    if level["terrain"][0][0] != 0 or level["terrain"][-1][0] != 400:
        raise LevelError(f"{source}: terrain must begin at x=0 and end at x=400")
    previous_x = -1
    for x, y in level["terrain"]:
        if x <= previous_x:
            raise LevelError(f"{source}: terrain x values must strictly increase")
        if not 0 <= x <= 400 or not 145 <= y <= 236:
            raise LevelError(f"{source}: terrain point {x},{y} is outside the safe field")
        previous_x = x
    px1, px2, py = level["pad"]
    if px2 - px1 < 28:
        raise LevelError(f"{source}: pad must be at least 28 pixels wide")
    pad_matches = any(
        a[0] == px1 and b[0] == px2 and a[1] == py and b[1] == py
        for a, b in zip(level["terrain"], level["terrain"][1:])
    )
    if not pad_matches:
        raise LevelError(f"{source}: pad must exactly match a horizontal terrain segment")
    if not 0 <= level["silver"] < level["gold"] <= 100:
        raise LevelError(f"{source}: medal thresholds must satisfy 0 <= silver < gold <= 100")
    for segment in level["obstacles"]:
        if not all(0 <= value <= 400 for value in segment):
            raise LevelError(f"{source}: obstacle coordinate outside screen bounds")


def lua_string(value: str) -> str:
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def lua_number(value: float) -> str:
    return str(int(value)) if value == int(value) else f"{value:g}"


def compile_levels(levels: list[dict]) -> str:
    lines = [
        "-- Generated by build_levels.py. Never edit by hand.",
        "LEVEL_ORDER = { " + ", ".join(lua_string(level["id"]) for level in levels) + " }",
        "LEVELS = {",
    ]
    for index, level in enumerate(levels, 1):
        lines.extend([
            f"    [{lua_string(level['id'])}] = {{",
            f"        id = {lua_string(level['id'])}, index = {index}, name = {lua_string(level['name'])},",
            f"        brief = {lua_string(level['brief'])},",
            f"        gravity = {lua_number(level['gravity'])}, fuel = {lua_number(level['fuel'])},",
            "        start = { " + ", ".join(lua_number(n) for n in level["start"]) + " },",
            "        velocity = { " + ", ".join(lua_number(n) for n in level["velocity"]) + " },",
            "        pad = { " + ", ".join(lua_number(n) for n in level["pad"]) + " },",
            f"        stars = {level['stars']}, earth = {{ " + ", ".join(lua_number(n) for n in level["earth"]) + " },",
            f"        silver = {level['silver']}, gold = {level['gold']},",
            "        terrain = {",
        ])
        for x, y in level["terrain"]:
            lines.append(f"            {{ {lua_number(x)}, {lua_number(y)} }},")
        lines.append("        },")
        lines.append("        obstacles = {")
        for segment in level["obstacles"]:
            lines.append("            { " + ", ".join(lua_number(n) for n in segment) + " },")
        lines.extend(["        },", "    },"])
    lines.extend([
        "}",
        "",
        "Levels = {}",
        "function Levels.get(id) return LEVELS[id] end",
        "function Levels.count() return #LEVEL_ORDER end",
        "function Levels.by_index(index) return LEVELS[LEVEL_ORDER[index]] end",
        "",
    ])
    return "\n".join(lines)


def main() -> int:
    try:
        files = sorted(LEVEL_DIR.glob("*.txt"))
        if len(files) != 16:
            raise LevelError(f"expected 16 level files, found {len(files)}")
        levels = [parse(path) for path in files]
        ids = [level["id"] for level in levels]
        if len(ids) != len(set(ids)):
            raise LevelError("mission ids must be unique")
        OUTPUT.write_text(compile_levels(levels), encoding="utf-8")
        print(f"compiled {len(levels)} missions to {OUTPUT}")
        return 0
    except LevelError as error:
        print(f"error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
