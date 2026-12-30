#!/usr/bin/env python3
"""Checks the app against docs/design.md. Run from anywhere: python3 scripts/check_design.py"""

import json
import re
import sys
from pathlib import Path

IOS = Path(__file__).resolve().parent.parent / "ios"
APP = IOS / "Encore"
WATCH = IOS / "EncoreWatch"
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
    for file in sorted([*APP.rglob("*.swift"), *WATCH.rglob("*.swift")]):
        if "Style" in file.relative_to(IOS).parts:
            continue
        for number, line in enumerate(file.read_text().splitlines(), 1):
            if line.strip().startswith("//"):
                continue
            place = f"{file.relative_to(IOS)}:{number}"
            for pattern, advice in FORBIDDEN.items():
                if re.search(pattern, line):
                    yield f"{place}: {advice}\n    {line.strip()}"
            for value in SPACES.findall(line):
                # The Watch scales its few spaces with the case, see WatchMetrics.
                if WATCH not in file.parents and int(value) not in SPACING:
                    yield f"{place}: {value} is not a spacing step {sorted(SPACING)}"


def text_problems():
    for file in sorted([*APP.rglob("*.xcstrings"), *WATCH.rglob("*.xcstrings")]):
        for key, entry in json.loads(file.read_text())["strings"].items():
            localizations = entry.get("localizations", {})
            # Xcode lists the empty text of controls without a label, too.
            if key and "de" not in localizations:
                yield f"{file.name}: no German text for '{key}'"
            if "!" in key or "!" in json.dumps(localizations):
                yield f"{file.name}: no exclamation marks: '{key}'"


def figure_problems():
    catalog = (IOS.parent / "packages/TrainingCore/Sources/TrainingCore/Catalog/ExerciseCatalog.swift").read_text()
    exercises = set(re.findall(r'id: "([^"]+)"', catalog))
    figures = json.loads((APP / "Resources" / "Figures.json").read_text())
    for exercise in sorted(exercises ^ figures.keys()):
        yield f"Figures.json: '{exercise}' needs a figure and a catalog entry"
    needed = {"side": {"hip", "lean", "hand", "foot"}, "front": {"y", "el", "hand", "kn", "foot"}}
    for name, figure in figures.items():
        if missing := needed[figure["view"]] - figure["a"].keys():
            yield f"Figures.json: '{name}' misses {sorted(missing)}"


def technique_problems():
    """Every exercise says in two sentences how it is done, in both languages."""
    figures = json.loads((APP / "Resources" / "Figures.json").read_text())
    technique = json.loads((APP / "Resources" / "Technique.json").read_text())
    for exercise in sorted(figures.keys() ^ technique.keys()):
        yield f"Technique.json: '{exercise}' needs two sentences and a catalog entry"
    for exercise, texts in technique.items():
        for language in ("de", "en"):
            sentences = texts.get(language, [])
            if len(sentences) != 2 or any(not 0 < len(sentence) <= 120 or "!" in sentence for sentence in sentences):
                yield f"Technique.json: '{exercise}' needs two short sentences in '{language}'"


problems = [*code_problems(), *text_problems(), *figure_problems(), *technique_problems()]
print("\n".join(problems) or "Design check passed.")
sys.exit(bool(problems))
