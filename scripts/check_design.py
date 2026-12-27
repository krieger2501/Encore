#!/usr/bin/env python3
"""Checks the app against docs/design.md. Run from anywhere: python3 scripts/check_design.py"""

import json
import re
import sys
from pathlib import Path

APP = Path(__file__).resolve().parent.parent / "ios" / "Encore"
SPACING = {0, 2, 4, 6, 8, 12, 16, 20, 24}

# Only files in Style/ may define looks. Everything else uses them.
FORBIDDEN = {
    r"\.font\(": "use .textStyle(...)",
    r"\bFont\.": "use .textStyle(...)",
    r"\.(bold|italic|fontWeight|fontWidth|kerning|tracking)\(": "use .textStyle(...)",
    r"\bColor\(|\bColor\.\w|UIColor": "use Palette",
    r"\.(foregroundStyle|tint|fill|background|stroke)\(\s*\.(?!rect|white\b|clear\b)\w+": "use Palette",
    r"cornerRadius:\s*\d": "use Metrics.Radius",
    r"(minHeight|height):\s*(44|48|56|60|72)\b": "use Metrics.Height",
    r"\.shadow\(|Gradient\(|Material\b": "no shadows, gradients or materials of our own",
    r"\.preferredColorScheme\(\.dark": "dark is for training screens, see the guide",
}
SPACES = re.compile(r"(?:spacing:\s*|\.padding\((?:[^()]*,\s*)?)(\d+)\b")


def code_problems():
    for file in sorted(APP.rglob("*.swift")):
        if "Style" in file.relative_to(APP).parts:
            continue
        for number, line in enumerate(file.read_text().splitlines(), 1):
            if line.strip().startswith("//"):
                continue
            place = f"{file.relative_to(APP)}:{number}"
            for pattern, advice in FORBIDDEN.items():
                if re.search(pattern, line):
                    yield f"{place}: {advice}\n    {line.strip()}"
            for value in SPACES.findall(line):
                if int(value) not in SPACING:
                    yield f"{place}: {value} is not a spacing step {sorted(SPACING)}"


def text_problems():
    for file in sorted(APP.rglob("*.xcstrings")):
        for key, entry in json.loads(file.read_text())["strings"].items():
            localizations = entry.get("localizations", {})
            if "de" not in localizations:
                yield f"{file.name}: no German text for '{key}'"
            if "!" in key or "!" in json.dumps(localizations):
                yield f"{file.name}: no exclamation marks: '{key}'"


def figure_problems():
    catalog = (APP.parent.parent / "packages/TrainingCore/Sources/TrainingCore/Catalog/ExerciseCatalog.swift").read_text()
    exercises = set(re.findall(r'id: "([^"]+)"', catalog))
    figures = json.loads((APP / "Resources" / "Figures.json").read_text())
    for exercise in sorted(exercises ^ figures.keys()):
        yield f"Figures.json: '{exercise}' needs a figure and a catalog entry"
    needed = {"side": {"hip", "lean", "hand", "foot"}, "front": {"y", "el", "hand", "kn", "foot"}}
    for name, figure in figures.items():
        if missing := needed[figure["view"]] - figure["a"].keys():
            yield f"Figures.json: '{name}' misses {sorted(missing)}"


problems = [*code_problems(), *text_problems(), *figure_problems()]
print("\n".join(problems) or "Design check passed.")
sys.exit(bool(problems))
