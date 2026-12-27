# Import from other apps

Each source app gets one connector (`HistoryConnector`) that turns its file into `ImportedHistory`.
Everything after that, gyms, exercises and the summary, is the same for all sources.

## What is taken over

| Data | Import | Reason |
| --- | --- | --- |
| Workouts with sets, loads, reps, date, duration | yes | The history that suggestions and trends build on |
| Reserve (RIR), supersets, drop sets | yes, where present | Cheap to keep, helps to read old sets |
| Current plan | not yet | Only the newest one would make sense |
| Body weight | not yet | |
| Old plans, body fat, empty sets | no | Not used anywhere |

## Guided import

1. **Source**: where the export button is, then choose the file.
2. **Gyms**: the app suggests groups by the loads, the user picks a gym for each or leaves it open.
3. **Exercises**: exact name matches are done already, frequent unknown ones are asked. The rest keeps its old name.
4. **Check**: what will be created. Nothing is written before the final tap, and the import can be undone as a whole.

Sets without a known gym wait at their exercise. The first time it is trained on a real machine, the app asks "Was it this
machine?" and hands them over on yes. Importing the same file twice adds nothing.

## Alpha Progression, workout export

Profile, settings, account, data export. German app language, UTF-8 with byte order mark, CRLF, semicolons, decimal comma.
The file is a list of blocks, newest workout first, with an empty line between them:

```
"Push · Day 1 · Week 2 · Sample Plan";"2026-03-05 18:10 Uhr";"1:07 Std."

"1. Brustpresse · Maschine · 6 Wdh"
#;KG;WDH
1;40;8
```

- Durations: `58 Min.`, `1 Std.`, `1:07 Std.`
- Exercise details after the equipment: `6 Wdh`, `Superset 1`, `2 Dropsets`
- Columns: `#;KG;WDH`, `#;KG;WDH;RIR` or `#;MIN.`
- Loads: `+15` is added to body weight, `-32` is assistance, `-` is a planned set that was not done
- Not included: gym, machine, notes, cardio, warm-up sets

Other app languages use other words and are not supported yet.

## Finding the gym

The export never names the gym, but loads leave traces. See `GymSuggester`:

1. Dumbbells in 2 kg steps, in 2.5 kg steps, or loads converted from pounds are a direct clue.
2. Other workouts are compared by the machine loads they share with workouts up to 180 days away.
3. Without clear agreement the workout stays unassigned.

Two gyms with the same dumbbell steps cannot be told apart, so the result is always a suggestion.
