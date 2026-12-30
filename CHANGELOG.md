# Changelog

What changed for people who use Encore, and what changed underneath. Newest on top.

## Unreleased: the overhaul

### Flows that are shorter or clearer now

- **A new gym** only asks for the machines of the plan. Tap what is missing, and Encore says what it takes instead.
- **All machines of a gym** are one page of pictures instead of a list with one line per exercise. Behind each kind are its
  versions, and a second machine of the same kind takes a few taps. What is switched off can be switched on again, with its history.
- **A machine that this gym does not have** no longer stops a workout: Encore takes the closest exercise, the plan stays as it is.
- **First set on a new machine:** the question about its weights comes alone, with the stack as a picture and two answers. Before, it
  sat above a second main button, and on a small iPhone its answers were cut off.
- **Between two exercises:** after the last set the lower half shows the next one with machine, setup and load. The greyed-out
  controls are gone.
- **During the effort question** the rest keeps running where you can see it.
- **Another day today:** after a workout the next training is selected, no longer the one that was just done.
- **One page per exercise:** how to do it and where it leads, the same from Today, during a set and in the history.
- **Settings** fit on one screen and say what is set. Switches and data have pages of their own.
- **A day of the plan** has its name as the headline, a tap changes it.

### New

- **How to do it:** two sentences for each of the 135 exercises, in German and English.
- **All workouts** by month with a filter, and a search in the exercises.
- **Share a plan** as a file. Whoever opens it sees it first and then decides.
- **A free workout can become a day** of the plan.
- **A new best** is named and felt right after the set.
- **Siri, Spotlight and the Action button** start the training that is up.

### Easier to read and to hit

- Several buttons only reacted on their letters, the arrow back to Today on 18 × 11 points. All of them are 44 high now.
- Long German names break at a syllable with a hyphen, no longer in the middle of a word.
- Totals stand in columns of the same width and never touch.
- Yellow only means "now": badges, connections and pencils are grey.
- Pages start at the same margin with the same headline, everything that opens on top closes with the same button, and placeholders are
  dark enough.

### Underneath

- The set screen was one view with 18 pieces of state. It is a model with one phase (`SetSession`) and four small views now.
- `AppSettings` and `AppModel+Progress` took half of `AppModel` over. Lists no longer read the database again for every line.
- `ExerciseInfo` and `ExerciseDetail` became `ExercisePage`, and the settings share one set of parts.
- `LookTests` walk through the main screens with the accessibility audit: normal, with large text and on the smallest iPhone.
