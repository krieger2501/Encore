# Design guide

How Encore looks, reads and behaves. This guide is binding: if a screen needs something it does not cover, change the
guide first, in the same commit, and say why. `pnpm encore check` checks the parts a script can check.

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

Encore follows the light or dark setting of the iPhone. There is no switch in the app, and no screen decides for itself.
Every color is a **role** with one value for light and one for dark. A screen says what something is, never how it looks,
and is right in both.

**Surfaces**, from the back to the front:

| Role | Light | Dark | Use |
| --- | --- | --- | --- |
| `ground` | `#E4E7EA` | `#15181C` | Background of every screen, and controls that lie on a card |
| `card` | `#FFFFFF` | `#2A3038` | Cards, chips, controls that lie on `ground` |
| `feature` | `#15181C` | `#3A434D` | The one card that counts. Only through `.featureCard()` |
| `celebration` | `#FFC81F` | `#FFC81F` | Summary of a workout, a full week, week of a crew. Only through `.celebration()` |

**Words:**

| Role | Light | Dark | Use |
| --- | --- | --- | --- |
| `ink` | `#15181C` | `#FFFFFF` | Text. As a fill: whatever is full or selected |
| `quiet` | `#4A525B` | `#C3CBD3` | Second line |
| `onInk` | `#FFFFFF` | `#15181C` | On a fill of `ink` |
| `onInkQuiet` | `#C3CBD3` | `#4A525B` | Second line on a fill of `ink` |
| `onPin` | `#15181C` | `#15181C` | On yellow |
| `pinText` | `#15181C` | `#FFC81F` | Words that belong to something yellow |
| `workText` | `#2340E0` | `#A9B6FF` | Words about cardio |
| `danger` | `#B3261E` | `#FF9A91` | Words of a button that deletes something |

**Things:**

| Role | Light | Dark | Use |
| --- | --- | --- | --- |
| `plate`, with `onPlate` | `#15181C` | `#C3CBD3` | A weight plate that is loaded, a finished set |
| `track` | `#C3CBD3` | `#5A646F` | Free plates, tracks, rest days. Words on it are `ink` |
| `rest` | `#C3CBD3` | `#4A525B` | What is left of the rest, with words on it |
| `line` | `#7F8B97` | `#7F8B97` | Outlines, older or other people's bars, arrows. **Never text** |
| `equipment` | `#7F8B97` | `#C3CBD3` | What moves in the picture of an exercise |
| `switchOn` | `#15181C` | `#7F8B97` | A switch that is on |
| `swipeDelete`, `swipeEnd` | `#B3261E`, `#15181C` | `#D03A30`, `#66727F` | Behind the white words of a swipe |
| `pin` | `#FFC81F` | `#FFC81F` | The next action, or the current position |
| `work` | `#3F5BFF` | `#6B82FF` | Cardio, and the muscle that works |
| `workLight` | `#A9B6FF` | `#4655B8` | A muscle that got some work but not enough |
| `target` | `#FFE9A3` | `#6B5A1C` | The target range in the weight chart |
| `heart` | `#FF5A4F` | `#FF5A4F` | The heart next to a pulse |

Adding something:

1. Take the role that says what it is. `ink`, `quiet`, `card` and `ground` are enough for most screens.
2. A fill brings its own color for words: `onInk`, `onPin`, `onPlate`. Never `card` or `ground` for words.
3. On `.featureCard()` use the same roles as everywhere. The card gives everything on it the dark values.
   `.celebration()` gives everything on it the light ones.
4. Only if no role fits, add one to `Palette` with both values, to these tables and to the pairs in `cli/design.ts`.
   The check fails if words have a contrast below 4.5 in light or in dark.
5. Look at it in both. `DarkTests` takes the same pictures in the dark as `SmallPhoneTests` in light.

**Yellow means "now".** It is allowed for exactly these things:

- the one primary button of a screen
- the pin in a stack, the plate to add next, today in the strip of days, the latest point of a trend
- the dot that says Encore has an idea for the goal, on the tab Verlauf and there on Ziel. Nothing else gets a dot
- the background of the summary after a workout, of a full week and of the crew's week, where the primary button turns `ink`. They
  are yellow in the dark, too: it is the sign that a workout is done

Yellow is never text on a light surface (contrast 1.6), never a selection, a badge, a connection between two things, a
warning or decoration. A badge wants nothing from the user, so it is grey. A list of
choices without a primary button, like the exercise questions in the import, has no yellow at all.

**Blue means cardio or a working muscle.** It is not a link color, not an accent and not "you" in a comparison.
You are `ink`, others are `line`.

There is no green for good and no red for bad. A better value is shown as a number and in words. Red only appears
on destructive buttons.

### Where it is always dark

The Watch, the card on the Lock Screen and the Dynamic Island are black or `#15181C` in both settings. They only know the
dark values of the same roles.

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
- Units are smaller than their number and `quiet`: **45** kg.
- German has long words. Names of exercises go through `Text.hyphenated(_:)`, so a word that does not fit breaks at a
  syllable with a hyphen and never just anywhere. VoiceOver and the search still get the plain name.
- Left-aligned. Only buttons, plates and values under a bar are centered.
- No italics, no capitals for emphasis, no letter spacing of your own.

## Space and shape

- Spacing steps: **2, 4, 6, 8, 12, 16, 20, 24**. Nothing in between.
- Screen margin 20. Cards have 16 inside. 12 between cards, 8 between choices of one group, 4 between plates.
- Radii: plates 4, chips and small buttons 12, groups of controls 16, cards and primary buttons 20.
- Lines: 1 separates rows, 3 marks the choice (`Metrics.selectionLine`). Nothing in between.
- Depth comes from three layers and nothing else: `ground` below, `card` on it, `ink` for the one card that counts.
- Heights: 44 for anything you can touch, 56 for plus and minus while training, 60 for rows and primary buttons, 72 for
  the primary button on training screens.
- Flat. No shadows, gradients, glass or blur of our own. The tab bar, sheets and menus bring their own from iOS.
- Rows inside a card are separated by a 1 pt line in `ground` that starts at the text. No line after the last row.

### Motion

| Token | Value | Use |
| --- | --- | --- |
| `Motion.quick` | 0.2 s, snappy | A selection, a number that changes |
| `Motion.move` | 0.3 s, snappy | A pin that slides, a plate that lands, a card that comes or goes |
| `Motion.pose` | 1.4 s, ease in and out | The figure of an exercise |

Everything goes through `Motion`, and it is off with Reduce Motion. Nothing bounces, nothing moves to get attention.

## Building blocks

Use these before inventing something new.

| Block | Rules |
| --- | --- |
| **Plate** | A rectangle with radius 4 stands for one unit of something real: a load step, a point, a session, a day. Full is `ink`, or `plate` where it is a real weight. Free is `track`, or `card` with its number on it. Never a plate as pure decoration |
| **Stack** | Plates on top of each other, 44 high while training so each can be tapped. The pin marks the chosen load, a hollow grey pin the last one |
| **Set controls** | On training screens weight, repetitions and the main button keep their place at the bottom, whatever happens above. Plus and minus are 72 wide |
| **Set strip** | One field per set, 56 high: finished is `plate`, the current one has a line in `ink`, the rest is `card`. Warm-up sets come with one field for what follows, and shrink to a narrow "Warm" with a tick |
| **Line for now** (`SetNote`) | 64 high below the strip. During the rest it is filled with `rest` from the left and drains. When the rest is over it is a fill of `ink` until the set is done. The only one of that size on a training screen |
| **Pair** (`PairDivider`, `PairLabel`) | Exercises in turns: the line between two rows carries a repeat sign and “Im Wechsel”. In the list of a running workout, where rows can be moved, their plates hang on one line |
| **List of today** (`ExerciseList`) | The place for everything that only counts for today. Swipe deletes, holding moves, and only the exercise that is up has plus and minus for its sets |
| **Three levels** (`LevelBar`) | Heavy, medium, light with their repetitions below, 60 high, like segments |
| **Days** (`DayStrip`, `DayPlate`) | Seven real days with their weekday. Yellow is today, `ink` with a tick is done, an outline comes next, dashed was missed. A day without training is only a line, never a plate. Long names are cut, their letter stays: “Ganzk. A”. In lists of the plan 14 high and without ticks |
| **Primary button** (`.buttonStyle(.primary)`) | One per screen, at the bottom, full width. Says what happens: "Satz 1 fertig", not "OK" |
| **Secondary button** (`.buttonStyle(.outlined)`) | 3 pt line in `ink`, no fill. At most one next to a primary button |
| **Quiet main button** (`.buttonStyle(.quiet)`) | `ink` with white text, for body data. The app never pushes anyone to enter their weight |
| **Text button** (`.buttonStyle(.textLink)`) | Underlined words for the way around: "Ich wähle selbst". 44 high like everything else, although only the words are visible |
| **Delete button** (`.buttonStyle(.danger)`) | Red words over the whole width, 44 high, at the end of a page. Asks first if there is history behind it |
| **Close button** (`CloseButton`) | A chip at the top left of everything that opens on top: "Abbrechen" if something would be lost, otherwise "Fertig". The same in sheets with and without a navigation bar |
| **Badge** (`Badge`) | One or two words behind a name: "Heute dran", "3 Siege". Radius 4, `ground` on cards, `track` on `ground`. Not to tap |
| **Totals** (`StatRow`) | Two or three numbers in columns of the same width, so long ones never touch |
| **Search field** (`SearchField`) | 52 high, magnifier on the left, one tap clears it. Appears from ten entries on |
| **Next card** (`NextExerciseCard`) | After the last set of an exercise: figure, name, setup, load. It takes the place of the steppers, because there is nothing left to set |
| **Question** (`TrainingQuestion`) | One question during a workout takes the whole screen below the name: picture, question, one sentence, two answers at the bottom. Never a second primary button next to it |
| **Chip** (`.chip()`, `ChipButton`) | 44 high. `card`, selected `ink` with `onInk` |
| **Segments** | Two to four fixed views or modes in one bar, five if they are as short as "3-mal" or "2,5 kg", `track` with an `ink` marker. More options become scrolling chips |
| **Choice card** | A card that can be selected gets a 3 pt line in `ink`. The first, recommended one is selected already. For the goal of the body that is always "Just train" |
| **Hint** (`Hint`) | One or two sentences below a group of settings, never inside the card |
| **Row** (`TwoLineLabel`) | Name, second line, value on the right. A chevron only if it opens another screen |
| **Dumbbell** (`DumbbellPicker`) | One large dumbbell that grows with its load, below it the rack to scroll. The pin hangs under the choice |
| **Loaded bar** (`BarbellPicture`, summary) | Plates in their real order and size. More than five are drawn as one block per size with its count, like “8 × 25”. The row never gets wider than the screen, and the figure next to it always has the same size: the person is as large on every machine. In the summary every exercise is a plate, wins are large and full |
| **Figure tile** (`FigureTile`) | An exercise with its picture, two per row. For choosing exercises and machines. A badge above the figure marks our suggestion, which is selected already |
| **Cardio tile** (`CardioKinds`) | A kind of cardio with its picture 88 high, two per row, so all seven are one page. A tap chooses and goes on, there is no button below |
| **Kind tile** (`KindTile`) | A kind of machine, four per row, so a whole gym is one page. Solid with a line if it is here, faded if not, a number if there are several. A tap opens its versions in a sheet with one switch each |
| **Single dumbbells** | Five on a shelf, each with a small cross. A tap takes one away, a dashed field below adds one |
| **Dashed field** | Adds one more of what stands above it. Always last, never the main action of a screen. Only a day without any exercise is one large dashed field, and the primary button does the same |
| **Weekly stack** | One stack per kind of training that fills up from below. Strength `ink`, cardio `work` |
| **Weeks in a row** (`WithStreak`, `StreakView`) | At the end of the line below the headline on Today, in `ink` with three plates. Nothing below two weeks, never yellow, never a warning. Behind it one column per week, and a lifebuoy where the joker helped |
| **Disc** (`Disc`) | A round plate with a number: something to earn. Full when reached, a dashed outline before |
| **Staircase** (`StairsChart`) | Loads of an exercise over time, one plate per step of the machine. The next step is dashed |
| **Columns** (`PlateColumns`, `CrewColumns`) | Plates per day, month or person. In a crew you are `ink`, the others `line` |
| **Muscle map** (`MuscleMap`) | Front and back of the body. `work` enough, `workLight` started, `track` open |
| **Training day** (`DayFigure`) | The same body from one side, in `work` what the day trains. A day for the back is seen from behind |
| **Avatar** (`Avatar`) | First letter of a name, 44 high. No photos of people |
| **Step header** (`StepHeader`) | Headline and at most one sentence of a guided step |
| **Dot** (`HintDot`) | 12 wide, `pin`, without a number. Leads from the tab to the segment and is gone when the idea was answered. VoiceOver says it in words |
| **Switch** | The switch of iOS, tinted `ink` |
| **Progress of steps** (`StepBar`) | One short bar per step at the top next to the back arrow |

### Figures and icons

- Exercises are drawn figures in two poses, never photos or generated images: body `ink`,
  equipment `track`, `line` and `equipment`, working muscle `work`. Always through `ExerciseFigure`.
- Only the figure of the current exercise moves: 1.4 seconds per direction, five repetitions, then it rests. Never with
  Reduce Motion. Lists and grids show the start.
- A new exercise needs a pose in `Resources/Figures.json`. The design check fails without one.
- The same person does cardio, one still picture per kind in `Resources/CardioFigures.json`, always through `CardioFigure`. The
  belt of the treadmill rises with the incline.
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
  A single gym opens right away, a list only comes with the second.
- Verlauf has four segments: Woche, Übungen, Jahr, Ziel. Ziel only with that module, and only about the body: goals for an exercise are under Jahr.
- Settings open from the gear at the top right of Heute, later from the profile.
- Use the navigation of iOS: `TabView`, `NavigationStack`, sheets with "Abbrechen" on the left. No custom versions.
- One page per thing: an exercise has the same page wherever it is opened, with "Ausführung" and "Verlauf". It starts with
  the half that fits the place it was opened from.
- A page of settings shows what is set, without opening anything. More than seven switches move to a page of their own.
- The headline of a page is part of its content, never the large title of iOS. It keeps its size and margin that way.
- Short edits are sheets, places you come back to are pushed screens. Never a sheet for the current set.

Order of a screen, from top to bottom:

1. Where am I: chip, back arrow or step bar
2. Headline
3. One sentence, only if the headline is not enough
4. The one picture or number the screen is about
5. Details as cards

6. Primary button

A screen has to look finished. If there is room left, make its picture larger or say what comes next, but never add filler.

## Behavior

- **While training, everything takes one tap.** Loads and repetitions are filled in. No confirmation, no keyboard.
- One decision at a time. A question replaces what it interrupts, it never sits next to another primary button. The
  running rest stays visible in it.
- What cannot be changed right now is not shown greyed out, its space shows what comes next.
- A figure that opens something carries a small "i" (`InfoMark`). So does a chart or line that explains itself after a tap.
- Mistakes can be undone, a finished set opens with a tap. Ask before removing something with history, not before saving.
- Saved immediately, offline included. No loading indicators for local data.
- Suggestions explain themselves in one line and can always be ignored. The user's choice is never commented on.
- A switched-off module leaves no trace: no empty card, no hint, no notification.
- Haptics: a light tap when a set is saved, success for a record, a warning when the pause ends. Nothing else vibrates.
- Movement shows a change (the pin slides, a plate lands), takes at most 0.3 seconds, and is off with Reduce Motion.
- Empty states say what goes here and offer the first step as the primary button. The way around it is a text button above.
- Errors say what happened, that the data is safe, and what to do. No codes.

## Words

German first, English as the source language in code. Every text needs both.

- Talk like a training partner: *du*, short, concrete, relaxed. No coach voice, no slang that dates.
- **Headlines are statements or questions, not labels**, wherever there is something to say: "Drei Siege heute",
  "Wie viel Zeit hast du?", "Butterfly steht gerade". Plain names are fine for forms: "Neues Gerät".
- At most two sentences in a row. If it needs more, the screen is wrong.
- No exclamation marks, no emoji, no dashes between clauses.
- Never blame: "Etwas zu niedrig", not "Ziel verfehlt". Holding strength while getting leaner is a success.
- Words that people in a German gym say in English stay English: Push, Pull, Legs, Preacher Curls. Do not translate them.
- Claims stay honest. A calmer pulse is "ein gutes Zeichen", not proof. No calories from the Watch.

| Say | Not |
| --- | --- |
| Gerät (only in the name of an exercise: "an der Maschine") | Karte, Station |
| Gym | Studio, Fitnessstudio |
| Satz, Wiederholungen (short: Wdh.) | Set, Reps |
| Pause (between sets), Ruhetag (a day without training) | Rest, Off-Day |
| Leaner, Halten, Aufbauen | Diät, Cut, Bulk |
| Zusatz | Mikrogewicht |
| Auszeit (holidays, illness) | Pause, Urlaubsmodus |
| Zugabe (one more set than planned) | Extrasatz, Bonussatz |
| Sichern | Speichern, OK |
| Übung tauschen | Alternative, ersetzen |
| Push, Pull, Legs (names of training days) | Drücken, Ziehen, Beine |

Numbers: `45 kg`, `2,5 kg`, `+15 kg` for extra weight, `45 kg × 7` for a set, `2 × 5–8` for a target (“2 Sätze, 5 bis 8 Wdh.” on Today while an exercise is new), `1:48` for a timer,
`12 %` with a space. Always through the formatters, never typed by hand.

## Accessibility

- The look tests (`pnpm encore ci test looks`) walk through the main screens with the accessibility audit of Xcode: in the dark,
  with large text and on the smallest iPhone. Look at its pictures after changing a layout.
- The whole height of 44 reacts to a tap, not only the letters: `.contentShape(.rect)` on everything with room around it.
- Placeholders in text fields are `quiet`, not the light grey of iOS.
- Text contrast is at least 4.5. The allowed pairs are the ones in `cli/design.ts`, which measures them in
  light and in dark.
- Meaning never depends on color alone: today is also called "Heute", a selected card also has a line.
- Every layout has to work with the largest regular text size. Text wraps, numbers keep their line.
- A row reads as one sentence with VoiceOver. A stack is one adjustable control, not ten buttons.

## Lock Screen

- One card for the whole workout, always dark. During a set: name and load, one yellow button to finish it. During the
  rest: what comes next, the time, a yellow bar that fills up, and two quiet buttons.
- The widget on the Home Screen follows light and dark with `HomePalette`, the same roles for a place where everything else is dark. On tinted
  and clear Home Screens only opacity is left: open plates are faint, today is an outline.
- Widgets cannot use Archivo. They use the system font, heavy, and narrow for numbers. Colors come from `SharedStyle/Palette`.

## Apple Watch

- Black background, `card` cards, one yellow button in the shape of a pill.
- One question per screen, at most two numbers. Every value works with the Digital Crown.
- Pulse with the red heart, zones as three bars in `work`. Without a known age there is only the number.
- Sizes belong to the 46 mm case. Smaller cases shrink everything alike (`WatchMetrics.scale`).
- Pause and finish of cardio are one swipe to the left, so nobody hits them while running.
- Longer choices belong to the iPhone. The Watch says so instead of offering a small version.

## Before you finish a screen

- [ ] The next step is obvious, and yellow appears only where this guide allows it.
- [ ] No values outside `Style/`, `pnpm encore check` passes.
- [ ] Longest German text, largest regular text size and an empty state were looked at.
- [ ] Works with one thumb. Nothing to touch is smaller than 44.
- [ ] German and English texts exist and follow the word list.
- [ ] You looked at a screenshot, not only at the code.
