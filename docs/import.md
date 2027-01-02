# Import from other apps

Each source app gets one connector (`HistoryConnector`) that turns its file into `ImportedHistory`.
Everything after that, gyms, exercises and the summary, is the same for all sources.

## What is taken over

| Data | Import | Reason |
| --- | --- | --- |
| Workouts with sets, loads, reps, date, duration | yes | The history that suggestions and trends build on |
| Reserve (RIR), supersets, drop sets | read, not saved | Nothing uses them yet |
| Current plan | yes, if wanted | Only the newest one makes sense. Supersets become exercises in turns. Off by default when there is a plan in Encore already, unless the files contain nothing else |
| Body weight | yes, if wanted | Off by default when it comes from Apple Health already |
| Held exercises | yes, if Encore counts that exercise in seconds | A plank yes, an unknown exercise no |
| Old plans, body fat, empty sets, warm-ups, cardio | no | Not used anywhere |

## Guided import

1. **Source**: a card for each app shows where the export button is, then choose the files. The app recognises each one by
   its content, whatever card is selected. During the setup there is a fourth card for a backup of Encore, so a new iPhone
   is ready without any question.
2. **Selection**: history, current plan and body weight, each with a switch.
3. **Gyms**, only with two or more of them: the app suggests groups by the loads, the user picks a gym for each or leaves
   it open. With one gym nothing is guessed, the machines ask.
4. **Exercises**, only if something is unclear: exact name matches are done already, frequent unknown ones are asked. The
   rest keeps its old name.
5. **Done**: what came along, which exercises are missing in the plan and how many lines could not be read. Nothing is
   written before the tap on "Import" in the last step. Workouts and body weights can be undone as a whole, here and later
   in the settings. The plan stays, because it may have been changed since.

Sets without a known gym wait at their exercise. The first time it is trained on a real machine, the app asks "Was it this
machine?" and hands them over on yes. Importing the same file twice adds nothing.

## Alpha Progression

Profile, settings, account, data export. German app language, UTF-8 with byte order mark, CRLF, semicolons, decimal comma.

### Workouts

A list of blocks, newest workout first, with an empty line between them:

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

### Plans

```
"Sample Plan";2026-01-01
"Tag 1 · Torso"
"1. Brustpresse · Maschine";"2 Sätze";"6 Wdh"
"2. Seitheben · Kabelzug · Superset 1";"2 Sätze";"8 Wdh"
```

- One plan after the other. The one with the latest date counts.
- The number of repetitions is the least to do. Encore adds an upper end: 5 becomes 5 to 8, 8 becomes 8 to 12.
- No rest days in the file. Encore adds one after each day for up to three training days, otherwise after every second.
- Exercises that nobody matched are left out and named at the end.

### Measurements

Blocks with a heading, then `DATUM;KG` or `DATUM;%`. Only `Körpergewicht` is used.

Other app languages use other words and are not supported yet.

## Hevy

Profile, settings, export and import data, export workouts. One CSV file with one line per set, newest workout first:

```
title,start_time,end_time,description,exercise_title,superset_id,exercise_notes,set_index,set_type,weight_kg,reps,distance_km,duration_seconds,rpe
Sample,"5 May 2025, 18:00","5 May 2025, 19:05",,Chest Press (Machine),,,0,normal,40,8,,,
```

- Months are read in English and German.
- `weight_lbs` instead of `weight_kg` for users with pounds.
- `set_type`: `warmup` is left out, `dropset` counts as a drop set, everything else is a normal set.
- Neighbours with the same `superset_id` are a superset.

## Strong

Settings, Export Strong Data. The app has to be set to English, because the names of the columns follow its language.
One line per set again, with commas or semicolons:

```
Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
2025-05-05 18:00:00,Sample,1h 5m,Chest Press (Machine),1,40,8,0,0,,,
```

- `Set Order` is a number, `W` for a warm-up, `D` for a drop set or `F` for failure. `Rest Timer` and `Note` are not sets.
- The unit is in the header (`Weight (lbs)`), in a column `Weight Unit`, or missing. **Then the loads are read in
  the unit from the settings**, because nothing in the file tells.
- `Duration` is written like `1h 5m` or in seconds.

## What Hevy and Strong have in common

- The equipment is in brackets behind the name: `Bench Press (Barbell)`. Many names have none. `ExerciseMapper` knows the
  common names of both apps and ignores case, hyphens and apostrophes.
- `(Assisted)` becomes a negative load, `(Weighted)` and exercises without any load count on top of the body weight.
- Cardio is left out. A line that cannot be read is counted and shown at the end.
- Neither file contains plans or the body weight.

## Finding the gym

The export never names the gym, but loads leave traces. See `GymSuggester`:

1. Dumbbells in 2 kg steps, in 2.5 kg steps, or loads converted from pounds are a direct clue.
2. Other workouts are compared by the machine loads they share with workouts up to 180 days away.
3. Without clear agreement the workout stays unassigned.

Two gyms with the same dumbbell steps cannot be told apart, so the result is always a suggestion.
