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
    r"colorScheme|preferredColorScheme": "the iPhone decides between light and dark, a color from Palette fits both",
    r"(?<!GridLine\(\))\.foregroundStyle\((?:[^()]*[?:] )?Palette\.(ground|card|feature|celebration|plate)\b": "a surface is not a color for words",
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


# Every pair of words and what they lie on, and every thing that has to stand out from its surface.
SURFACES = ("ground", "card", "feature")
READABLE = [
    *((text, surface) for text in ("ink", "quiet") for surface in SURFACES),
    *((text, surface) for text in ("workText", "danger", "pinText") for surface in ("ground", "card")),
    ("onInk", "ink"), ("onInkQuiet", "ink"), ("ink", "rest"), ("quiet", "rest"), ("onPin", "pin"), ("onPlate", "plate"), ("ink", "track"), ("ink", "celebration"), ("quiet", "celebration"),
    # The system writes white on swipes.
    ("white", "swipeDelete"), ("white", "swipeEnd"),
]
VISIBLE = [*((thing, surface) for thing in ("ink", "plate", "work", "line") for surface in ("ground", "card")), ("swipeDelete", "card"), ("swipeEnd", "card")]


def palette():
    """The two values of every color: {"ink": (0x15181C, 0xFFFFFF)}"""
    source = (IOS / "SharedStyle/Palette.swift").read_text()
    paint = {name: int(value, 16) for name, value in re.findall(r"let (\w+): UInt32 = 0x(\w{6})", source)}
    roles = re.findall(r"let (\w+) = Color\(light: Swatch\.(\w+), dark: Swatch\.(\w+)\)", source)
    return {"white": (0xFFFFFF, 0xFFFFFF), **{name: (paint[light], paint[dark]) for name, light, dark in roles}}


def contrast(one, other):
    def brightness(color):
        parts = [(color >> shift & 0xFF) / 255 for shift in (16, 8, 0)]
        red, green, blue = (part / 12.92 if part <= 0.03928 else ((part + 0.055) / 1.055) ** 2.4 for part in parts)
        return 0.2126 * red + 0.7152 * green + 0.0722 * blue

    dark, light = sorted((brightness(one), brightness(other)))
    return (light + 0.05) / (dark + 0.05)


def color_problems():
    """Words need a contrast of 4.5 and things one of 2.6, in light and in dark."""
    colors = palette()
    for pairs, needed in ((READABLE, 4.5), (VISIBLE, 2.6)):
        for front, back in pairs:
            for index, look in enumerate(("light", "dark")):
                # A feature card is dark in both looks and a celebration light, and so is everything on them.
                words = colors[front][{"feature": 1, "celebration": 0}.get(back, index)]
                if (value := contrast(words, colors[back][index])) < needed:
                    yield f"Palette.swift: '{front}' on '{back}' has a contrast of {value:.1f} in {look}, {needed} is needed"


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
    cardio = (IOS.parent / "packages/TrainingCore/Sources/TrainingCore/Progression/Cardio.swift").read_text()
    kinds = set(re.search(r"enum CardioKind.*?case ([^\n]+)", cardio, re.DOTALL)[1].split(", "))
    cardio_figures = json.loads((APP / "Resources" / "CardioFigures.json").read_text())
    for kind in sorted(kinds ^ cardio_figures.keys()):
        yield f"CardioFigures.json: '{kind}' needs a figure and a kind of cardio"
    for name, figure in [*figures.items(), *cardio_figures.items()]:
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


problems = [*code_problems(), *color_problems(), *text_problems(), *figure_problems(), *technique_problems()]
print("\n".join(problems) or "Design check passed.")
sys.exit(bool(problems))
