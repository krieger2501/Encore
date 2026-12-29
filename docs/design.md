# Design guide

How Encore looks, reads and behaves. This guide is binding: if a screen needs something it does not cover, change the
guide first, in the same commit, and say why. `python3 scripts/check_design.py` checks the parts a script can check.

The [mockups](mockups/README.md) show every screen and what is still missing. They say what a screen contains, this guide
says how it is built. All values live in `ios/Encore/Style`
and `ios/SharedStyle`, for the Watch in `ios/EncoreWatch/Style`. Screens never contain
their own colors, fonts, radii or heights.

## The idea

Encore looks like the things you hold in a gym: **weight plates, a stack, a yellow pin.** Flat, heavy, calm, and readable
from a bench at arm's length with sweaty hands.

Ask these questions about every screen, in this order:

1. **What do I do next?** Visible within a second, and it is yellow.
2. **Can I do it with one thumb, tired?** The main action is at the bottom, at least 60 pt high.
3. **What does the number mean?** Numbers are the largest thing after the headline and always carry a unit or a label.
4. **What can go?** If removing something does not hurt, remove it.

## Color

| Name | Value | Use |
| --- | --- | --- |
| `Palette.ground` | `#E4E7EA` | Background of light screens |
| `Palette.card` | `#FFFFFF` | Cards, chips, tab bar. Text on `ink` |
| `Palette.ink` | `#15181C` | Text, plates, selected controls, background of training screens |
| `Palette.quiet` | `#4A525B` | Second line on light surfaces |
| `Palette.steel` | `#C3CBD3` | Free plates, tracks, rest days. Second line on dark surfaces |
| `Palette.darkSteel` | `#7F8B97` | Outlines, switched-off controls, older or other people's bars. **Never text** |
| `Palette.raised` | `#2A3038` | Cards and controls on training screens |
| `Palette.pin` | `#FFC81F` | The next action, or the current position |
| `Palette.work` | `#3F5BFF` | Cardio, and the muscle that works |
| `Palette.workText` | `#2340E0` | The same meaning as text on light surfaces |

Four exceptions exist: `Palette.target` (`#FFE9A3`) for the target range in the weight chart, `Palette.heart` (`#FF5A4F`) for the
heart next to a pulse, `Palette.workLight` (`#A9B6FF`) for a muscle that got some work but not enough, and `Palette.danger`
(`#B3261E`) for the words of a button that deletes something.

**Yellow means "now".** It is allowed for exactly these things:

- the one primary button of a screen
- the pin in a stack, the plate to add next, today in the strip of days, the latest point of a trend
- the background of the summary after a workout and of the crew's week, where the primary button turns `ink`

Yellow is never text on a light surface (contrast 1.6), never a selection, a badge, a warning or decoration. A list of
choices without a primary button, like the exercise questions in the import, has no yellow at all.

**Blue means cardio or a working muscle.** It is not a link color, not an accent and not "you" in a comparison.
You are `ink`, others are `darkSteel`.

There is no green for good and no red for bad. A better value is shown as a number and in words. Red only appears
on destructive buttons.

### Light and dark

This is a decision per screen, not the system's dark mode:

- **Dark (`ink`)** while lifting or doing cardio: set, barbell, swap, cardio. Also the very first screen. Cards are `raised`, second lines `steel`.
- **Light (`ground`)** for everything else, including the plain logbook mode (`LogbookView`).
- **Black** on the Watch.

## Type

Archivo, a variable font with free weight and width. Always through `.textStyle(...)`, which also scales with the text
size set on the iPhone.

| Style | Size / weight / width | Use |
| --- | --- | --- |
| `.display` | 56 / 850 / 112 | Name of the training day, summary of a workout. Once per screen |
| `.title` | 36 / 850 / 108 | Headline of every other screen, at most two lines |
| `.section` | 20 / 850 / 100 | Title inside a large card |
| `.headline` | 17 / 750 / 100 | Names in lists and cards, chips, small buttons |
| `.action`, `.training` | 18 and 22 / 850 / 100 | Primary button, and the larger one on training screens |
| `.body` | 16 / 500 / 100 | Explanations |
| `.caption` | 14 / 500 / 100 | Second line, hints, chart labels. **Nothing is smaller**, except the tab bar of iOS |
| `.number` | 24 / 850 / 78 | Values at the end of a row |
| `.plate` | 20 / 850 / 78 | The number on a plate or dumbbell |
| `.numberMedium` | 32 / 850 / 78 | The result a card is about |
| `.numberTitle` | 40 / 850 / 78 | Two or three totals next to each other |
| `.numberLarge` | 56 / 850 / 78 | Timer, repetitions, average weight |
| `.clock` | 136 / 850 / 78 | The clock during cardio |
| `.numberHero`, `.numberHeroSmall` | 104 and 76 / 850 / 78 | The load of the current set, the small one if it has a decimal |

- Wide is for words, narrow is for numbers. Never the other way round.
- Units are smaller than their number and `quiet` or `steel`: **45** kg.
- Left-aligned. Only buttons, plates and values under a bar are centered.
- No italics, no capitals for emphasis, no letter spacing of your own.

## Space and shape

- Spacing steps: **2, 4, 6, 8, 12, 16, 20, 24**. Nothing in between.
- Screen margin 20. Cards have 16 inside. 12 between cards, 8 between choices of one group, 4 between plates.
- Radii: plates 4, chips and small buttons 12, groups of controls 16, cards and primary buttons 20.
- Heights: 44 for anything you can touch, 56 for plus and minus while training, 60 for rows and primary buttons, 72 for
  the primary button on training screens.
- Flat. No shadows, gradients, glass or blur of our own. The tab bar, sheets and menus bring their own from iOS.
- Rows inside a card are separated by a 1 pt line in `ground` that starts at the text. No line after the last row.

## Building blocks

Use these before inventing something new.

| Block | Rules |
| --- | --- |
| **Plate** | A rectangle with radius 4 stands for one unit of something real: a load step, a point, a session, a day. Full is `ink`, `steel` on dark screens. Free is `steel`, `raised` on dark screens. Never a plate as pure decoration |
| **Stack** | Plates on top of each other, 44 high while training so each can be tapped. The pin marks the chosen load, a hollow steel pin the last one |
| **Set controls** | On training screens weight, repetitions and the main button keep their place at the bottom, whatever happens above. Plus and minus are 72 wide |
| **Set strip** | One field per set, 56 high: finished is `steel`, the current one has a white line, the rest is `raised` |
| **Pair** (`PairDivider`, `PairLabel`) | Exercises in turns: the line between two rows carries a repeat sign and “Im Wechsel” |
| **Days** (`DayStrip`, `DayPlate`) | Seven real days with their weekday. Yellow is today, `ink` with a tick is done, an outline comes next, dashed was missed. A day without training is only a line, never a plate. In lists of the plan 14 high and without ticks |
| **Primary button** (`.buttonStyle(.primary)`) | One per screen, at the bottom, full width. Says what happens: "Satz 1 fertig", not "OK" |
| **Secondary button** (`.buttonStyle(.outlined)`) | 3 pt line in `ink`, no fill. At most one next to a primary button |
| **Quiet main button** (`.buttonStyle(.quiet)`) | `ink` with white text, for body data. The app never pushes anyone to enter their weight |
| **Chip** (`.chip()`, `ChipButton`) | 44 high. White, selected `ink` with white text. On dark screens `raised`, selected white |
| **Segments** | Two to four fixed views or modes in one bar, `steel` with an `ink` marker. More options become scrolling chips |
| **Choice card** | A card that can be selected gets a 3 pt line, `ink` on light and white on dark. The first, recommended one is selected already. For the goal of the body that is always "Just train" |
| **Hint** (`Hint`) | One or two sentences below a group of settings, never inside the card |
| **Row** (`TwoLineLabel`) | Name, second line, value on the right. A chevron only if it opens another screen |
| **Dumbbell** (`DumbbellPicker`) | One large dumbbell that grows with its load, below it the rack to scroll. The pin hangs under the choice |
| **Loaded bar** (`BarbellPicker`, summary) | Plates in their real order and size. In the summary every exercise is a plate, wins are large and black |
| **Figure tile** (`FigureTile`) | An exercise with its picture, two per row. For choosing exercises and machines |
| **Weekly stack** | One stack per kind of training that fills up from below. Strength `ink`, cardio `work` |
| **Disc** (`Disc`) | A round plate with a number: something to earn. Full when reached, a dashed outline before |
| **Staircase** (`StairsChart`) | Loads of an exercise over time, one plate per step of the machine. The next step is dashed |
| **Columns** (`PlateColumns`, `CrewColumns`) | Plates per day, month or person. In a crew you are `ink`, the others `darkSteel` |
| **Muscle map** (`MuscleMap`) | Front and back of the body. `work` enough, `workLight` started, `steel` open |
| **Avatar** (`Avatar`) | First letter of a name, 44 high. No photos of people |
| **Step header** (`StepHeader`) | Headline and at most one sentence of a guided step |
| **Switch** | The switch of iOS, tinted `ink` |
| **Progress of steps** (`StepBar`) | One short bar per step at the top next to the back arrow |

### Figures and icons

- Exercises are drawn figures in two poses, never photos or generated images: body `ink`, white on dark screens,
  equipment `steel` and `darkSteel`, working muscle `work`. Always through `ExerciseFigure`.
- Only the figure of the current exercise moves: 1.4 seconds per direction, five repetitions, then it rests. Never with
  Reduce Motion. Lists and grids show the start.
- A new exercise needs a pose in `Resources/Figures.json`. The design check fails without one.
- A machine shows the user's own photo, or the figure of its exercise as long as there is none.
- Icons are SF Symbols in the weight of the text next to them. An icon alone needs an accessibility label.
- No emoji in the interface. Badges written by the crew may contain them.

### Charts

- The headline says what the chart shows: "12 % stärker seit September". The chart is the proof.
- At most three horizontal lines and four labels per axis. No legend if the rows below can carry the mark.
- Machines are told apart by shape: filled circle, hollow square, hollow triangle. Not by color.
- Zero is part of every bar. Trends may start at their first value.

## Structure

- Tabs: **Heute, Plan, Verlauf, Crew.** A tab only exists when its feature does. Crew only when it is switched on.
- Gyms and machines open from the gym chip on Heute, because the gym is a place you are in, not a section you visit.
- Verlauf has four segments: Woche, Übungen, Jahr, Körper. Körper only with that module.
- Settings open from the gear at the top right of Heute, later from the profile.
- Use the navigation of iOS: `TabView`, `NavigationStack`, sheets with "Abbrechen" on the left. No custom versions.
- Short edits are sheets, places you come back to are pushed screens. Never a sheet for the current set.

Order of a screen, from top to bottom:

1. Where am I: chip, back arrow or step bar
2. Headline
3. One sentence, only if the headline is not enough
4. The one picture or number the screen is about
5. Details as cards

A screen has to look finished. If there is room left, make its picture larger or say what comes next, but never add filler.

6. Primary button

## Behavior

- **While training, everything takes one tap.** Loads and repetitions are filled in. No confirmation, no keyboard.
- Mistakes can be undone, a finished set opens with a tap. Ask before removing something with history, not before saving.
- Saved immediately, offline included. No loading indicators for local data.
- Suggestions explain themselves in one line and can always be ignored. The user's choice is never commented on.
- A switched-off module leaves no trace: no empty card, no hint, no notification.
- Haptics: a light tap when a set is saved, success for a record, a warning when the pause ends. Nothing else vibrates.
- Movement shows a change (the pin slides, a plate lands), takes at most 0.3 seconds, and is off with Reduce Motion.
- Empty states say what goes here and offer the first step as the primary button.
- Errors say what happened, that the data is safe, and what to do. No codes.

## Words

German first, English as the source language in code. Every text needs both.

- Talk like a training partner: *du*, short, concrete, relaxed. No coach voice, no slang that dates.
- **Headlines are statements or questions, not labels**, wherever there is something to say: "Drei Siege heute",
  "Wie viel Zeit hast du?", "Butterfly steht gerade". Plain names are fine for forms: "Neues Gerät".
- At most two sentences in a row. If it needs more, the screen is wrong.
- No exclamation marks, no emoji, no dashes between clauses.
- Never blame: "Etwas zu niedrig", not "Ziel verfehlt". Holding strength while getting leaner is a success.
- Claims stay honest. A calmer pulse is "ein gutes Zeichen", not proof. No calories from the Watch.

| Say | Not |
| --- | --- |
| Gerät | Maschine, Karte, Station |
| Gym | Studio, Fitnessstudio |
| Satz, Wiederholungen (short: Wdh.) | Set, Reps |
| Pause (between sets and as a day in the rhythm), Ruhetag (in the plan) | Rest, Off-Day |
| Leaner, Halten, Aufbauen | Diät, Cut, Bulk |
| Zusatz | Mikrogewicht |
| Auszeit (holidays, illness) | Pause, Urlaubsmodus |
| Zugabe (one more set than planned) | Extrasatz, Bonussatz |
| Sichern | Speichern, OK |
| Übung tauschen | Alternative, ersetzen |

Numbers: `45 kg`, `2,5 kg`, `+15 kg` for extra weight, `45 kg × 7` for a set, `2 × 5–8` for a target, `1:48` for a timer,
`12 %` with a space. Always through the formatters, never typed by hand.

## Accessibility

- Text contrast is at least 4.5. Allowed pairs: `ink` or `quiet` on `ground` and `card`, `ink` on `pin`, white or
  `steel` on `ink` and `raised`, `workText` on `card`.
- Meaning never depends on color alone: today is also called "Heute", a selected card also has a line.
- Every layout has to work with the largest regular text size. Text wraps, numbers keep their line.
- A row reads as one sentence with VoiceOver. A stack is one adjustable control, not ten buttons.

## Lock Screen

- One card for the whole workout, `ink` background. During a set: name and load, one yellow button to finish it. During the
  rest: what comes next, the time, a yellow bar that fills up, and two quiet buttons.
- Widgets cannot use Archivo. They use the system font, heavy, and narrow for numbers. Colors come from `SharedStyle/Palette`.

## Apple Watch

- Black background, `raised` cards, one yellow button in the shape of a pill.
- One question per screen, at most two numbers. Every value works with the Digital Crown.
- Pulse with the red heart, zones as three bars in `work`. Without a known age there is only the number.
- Sizes belong to the 46 mm case. Smaller cases shrink everything alike (`WatchMetrics.scale`).
- Pause and finish of cardio are one swipe to the left, so nobody hits them while running.
- Longer choices belong to the iPhone. The Watch says so instead of offering a small version.

## Before you finish a screen

- [ ] The next step is obvious, and yellow appears only where this guide allows it.
- [ ] No values outside `Style/`, `check_design.py` passes.
- [ ] Longest German text, largest regular text size and an empty state were looked at.
- [ ] Works with one thumb. Nothing to touch is smaller than 44.
- [ ] German and English texts exist and follow the word list.
- [ ] You looked at a screenshot, not only at the code.
