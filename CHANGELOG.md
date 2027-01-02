# Changelog

What changed for people who use Encore, and what changed underneath. Newest on top. [How versions work](CONTRIBUTING.md#versions)

## [0.2.0](https://github.com/krieger2501/Encore/compare/v0.1.0...v0.2.0) (2027-01-02)


### New

* A shorter import that only asks what is unclear and keeps your plan ([e6742ee](https://github.com/krieger2501/Encore/commit/e6742ee33564d6d8192b16f82547b06834149ed0))
* Add a calf raise with dumbbells ([#41](https://github.com/krieger2501/Encore/issues/41)) ([252cc4b](https://github.com/krieger2501/Encore/commit/252cc4bd1712b8470ef37579b335fde0cc7442c8))
* Calmer settings, with protein and waist on the goal page ([e6742ee](https://github.com/krieger2501/Encore/commit/e6742ee33564d6d8192b16f82547b06834149ed0))
* Restore a backup right at the start on a new iPhone ([e6742ee](https://github.com/krieger2501/Encore/commit/e6742ee33564d6d8192b16f82547b06834149ed0))
* Set up a gym at home, with single dumbbells and only the bars you have ([b55eed2](https://github.com/krieger2501/Encore/commit/b55eed276232e7ebcbc03bb1dcb0717eb9ebdd46))


### Fixed

* Say that removing an import also removes its body weights ([e6742ee](https://github.com/krieger2501/Encore/commit/e6742ee33564d6d8192b16f82547b06834149ed0))
* Show the machines behind "Look at machines and weights" ([b55eed2](https://github.com/krieger2501/Encore/commit/b55eed276232e7ebcbc03bb1dcb0717eb9ebdd46))

## 0.1.0 (2027-01-02)

The first version with a number. It changes almost every screen of the app from December 2026.

### Training

- **The first set on a new machine is a test.** As many clean repetitions as possible, 15 at most, and Encore finds the next weight from
  that. No guessing how many more would have been possible.
- **The first set leads.** It gets the extra repetition and alone unlocks the next weight. Sets after it may be weaker, an encore or a
  set left out never holds anything back.
- **The first weight fits the exercise.** A lateral raise starts much lighter than a leg press.
- **Heavy, medium or light** in place of two numbers, each with weights of its own. No rest per exercise to set.
- **The line below the sets** says what it was last time and what is new. During the rest it drains and names what comes next, then it
  turns white: "Go, set 2". After the last set the lower half shows the next exercise.
- **The list of exercises changes today:** more or fewer sets, swipe to delete, hold to move. The plan stays as it is.
- **"Swap"** helps when a machine is taken or an exercise does not suit. A machine that this gym does not have no longer stops a workout.
- **Your own weight** gets repetitions that fit it.
- **After ten days without training** Encore asks once if it should start lighter.
- **Giving up a workout** asks what should happen to its sets, and can save them.
- **A new best** is named and felt right after the set.
- **How to do it:** two sentences for each of the 139 exercises, in German and English, on one page with the history of the exercise.

### Plans

- **Keep several plans and switch between them,** after the round or right away. Nothing of the other plan is lost.
- **One suggested plan per number of workouts a week,** from two to six. Every muscle gets its turn, and everything can be changed.
- **A muscle that is missing** comes with an exercise and the training it fits into.
- **Fixed days** show the week once, with arrows to move a training.
- **Share a plan** as a file or with a crew. Whoever gets it sees it first and then decides. Weights are never in it.
- **A free workout can become a day** of the plan.

### Setup, gyms and machines

- **An import comes before all questions,** so nobody chooses a plan that is replaced a minute later.
- **A new gym** is large or small, described in words, and only asks for the machines of the plan. Tap what is missing, and Encore says
  what it takes instead.
- **All machines of a gym** are one page of pictures. Behind each kind are its versions.
- **Several machines of one kind,** each with its own name, weights and history. A cable tower has one set of weights for everything
  done on it.
- **New machines:** belt squat, triceps extension, pullover and standing abduction. The Smith machine can be switched off.
- **The gym is one tap away** from Today. Recognising it is offered once, with the second gym.

### Today and history

- **Weeks in a row** count weeks and not days. Rest days and time off cost nothing, and a joker saves one missed week.
- **A widget for the Home Screen** in two sizes: the next workout, the week, and the weeks in a row.
- **Today shows less.** The goal moved to the history, and a yellow dot says when there is an idea for it.
- **An empty plan and an empty history** show the first step.
- **All workouts** by month with a filter, and a search in the exercises.
- **Cardio asks what you do,** with a picture for each of seven kinds. Steady or intervals comes after that.
- **Siri, Spotlight and the Action button** start the training that is up.

### Crew

- **The weekly duel explains itself,** and the summary of a workout says what it brought.
- **A new crew** only asks for two names, and an invitation is a link.
- **Notices,** if you want them: when somebody cheers, and on Sunday when somebody is only a few plates ahead. They need a paid Apple
  account behind the app.
- **Settings** only show what does something in this crew. What a crew has no use for is not kept on the server.

### Easier to read and to hit

- **Light or dark, like the iPhone,** also while training.
- Everything to touch is at least 44 high, and placeholders are dark enough to read.
- Long German names break at a syllable.
- Yellow only means "now". Pages share one margin, one headline and one way to close.
- Settings fit on one screen and say what is set.

### Underneath

- Every color is a role with a value for light and one for dark. The contrast of every pair is measured.
- The set screen has one state (`SetSession`), settings and progress left `AppModel`.
- `LookTests` walk through the main screens with the accessibility audit: normal, dark, with large text and on the smallest iPhone.
- `pnpm encore` is one command for every tool, the same on a Mac and on GitHub.
