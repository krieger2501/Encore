<div align="center">

<img src="docs/images/hero.webp" width="100%" alt="Encore: the set after the last set. Two screens, picking a weight on a stack and the workout of today.">

**A training tracker for the iPhone that remembers every machine in every gym<br>and tells you what comes next, and why.**

iOS 27 · Swift and SwiftUI · English and German · Works offline, without an account

</div>

## One tap per set

Load and repetitions are filled in already, next to what you did last time. Do the set, tap once, rest. The clock knows that
squats need longer than lateral raises.

<img src="docs/images/workout.webp" width="100%" alt="Warming up, the rest with the next exercise, and swapping an exercise when the machine is taken">

- **Warm up without thinking.** Light sets before the first exercise for a muscle, one tap to skip them.
- **Feeling strong? Add an encore.** One more set, as often as you like.
- **First time on a machine?** Do as many clean repetitions as you can. Encore finds the weight for the next set from that.
- **Machine taken?** Encore offers what this gym has for the same muscle.
- **Little time?** Swipe exercises away in the list. It only counts for today.
- **How does it go again?** Two sentences and a moving figure for every exercise, one tap away.
- **A note for next time,** like “elbows closer”. It shows up at the next set of that exercise.
- **Made a mistake?** Tap the set and correct it, today or next month.

## Without opening the app

Finish a set and see the rest on the Lock Screen. The widget on the Home Screen shows the next workout and your week.

<img src="docs/images/lock-screen.webp" width="100%" alt="Two cards on the Lock Screen, finishing a set and the rest with the next exercise, and the widget with the next workout">

## A plan that bends

- **Three questions to the first workout.** Say how often you train and take our suggestion for it, or build your own plan.
- **Your days, or whichever day it is.** Trainings follow each other or have fixed weekdays. Miss one and nothing is lost.
- **Several plans.** Switch after this round or right away. Each one keeps its changes, and your weights come along.
- **Nothing left out.** The plan shows which muscle is missing, and which exercise would fit where.
- **No plan today?** Start with any exercise, and Encore suggests what your week still needs.
- **Weeks in a row, not days.** Rest days never break them, and time off does not either.

## Every machine has its own history

45 kg on one chest press is not 45 kg on another. Encore keeps loads, steps and seat settings per machine and gym, and still
shows whether the exercise as a whole gets stronger.

<img src="docs/images/history.webp" width="100%" alt="The week with trained muscles, the progress on one machine, and a year with 742 tonnes">

- **Even the weird machines.** Uneven stacks, plates you put on yourself, the Smith machine, two cable towers, kilograms or pounds.
  Type what is on the first plates, the rest follows.
- **140 exercises, and your own.** Search by name or muscle. What is missing takes two questions to add.
- **Plain rules instead of a black box.** First more repetitions, then more weight, and only if the jump makes sense. Every
  suggestion says why in one line.
- **Every workout, easy to find.** All of them by month, and each exercise with its whole story.
- **Plates to earn.** Set a goal for an exercise and see about when you get there.
- **Your old workouts come along.** Import them from Alpha Progression, Hevy or Strong.

## Not only lifting, and not only you

<table>
<tr>
<td width="50%"><img src="docs/images/cardio.webp" width="100%" alt="Intervals on the treadmill with a clock"></td>
<td width="50%"><img src="docs/images/crew.webp" width="100%" alt="The weekly duel of a crew"></td>
</tr>
<tr>
<td valign="top">

**Cardio with a clock**

Seven kinds, steady or in intervals. A sound tells you when to change, and the next session adapts to how this one felt.

</td>
<td valign="top">

**A crew, not a network**

A weekly duel against your own last time, so beginners can win too. One person sets up the gym, everybody has it. Plans can be
shared as well, or sent as a file without any crew.

</td>
</tr>
<tr>
<td width="50%"><img src="docs/images/goal.webp" width="100%" alt="Week 6 of 12 with the goal to get leaner: strength held in 9 of 10 exercises, 0.4 kg less per week"></td>
<td width="50%"><img src="docs/images/watch.webp" width="100%" alt="A set and the rest after it on the Apple Watch"></td>
</tr>
<tr>
<td valign="top">

**Leaner, hold or build**

Encore looks at your average weight and your strength, and proposes a change when something drifts. You decide.

</td>
<td valign="top">

**On the Apple Watch, too**

The next set, the rest and your pulse on the wrist. Still to be proven in a real gym.

</td>
</tr>
</table>

## Your data stays yours

- Everything is stored on the iPhone. Export it as one file whenever you like.
- Apple Health and the location are optional and asked for separately.
- A crew only sees what you share with it. Your weights, your body data and where you are never leave the iPhone.
  [What a crew knows](docs/crew.md)

## What comes next

Encore works, but it is not in the App Store yet. Before that, it has to prove itself on real iPhones in real gyms.

- **For advanced lifters:** repetitions in reserve, drop sets and a planned light week, all off at first.
- **TestFlight, then the App Store.** Invitations then open the app right away, and a crew can send a notice when somebody cheers.

The [mockups](docs/mockups/README.md) show every screen and say what is built. What changed is in the [changelog](CHANGELOG.md).

## Behind the scenes

The [concept](docs/concept.md) explains what Encore wants to be, the [design guide](docs/design.md) why it looks like this, and the
[decisions](docs/decisions.md) how it is built. Everything about running, testing and changing it is in
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

All rights reserved. You are welcome to read the code, but there is no permission to copy, change or distribute it.

The typeface Archivo belongs to the Archivo Project Authors and comes under the
[SIL Open Font License](ios/WatchLink/Archivo-OFL.txt).
