# Concept

What Encore should become. The [mockups](mockups/README.md) show how it looks, the [design guide](design.md) says why,
and [decisions](decisions.md) holds the technical choices. Example numbers are made up.

## In short

Encore is an iPhone training tracker: a fast logbook with modules that can be switched on one by one.
Four decisions carry everything else:

- **History belongs to the machine, not to the exercise.** A chest press in one gym and a chest press in another have
  their own loads, steps and records. A shared trend still shows whether the exercise moves forward.
- **Fixed rules instead of an AI coach.** Every suggestion can be recalculated by hand and explains itself in one line.
- **Holding is progress.** While getting leaner, the same strength at a lower body weight is a success.
- **Friends see training, never body weight.** That is built in and not a setting.

## Modules

Every part is one switch, and nothing is deleted by switching it off. There are no modes on top of that: five switches in
the settings are easier to understand than presets that change them. Protein, energy and waist belong to the goal, so they
are switched on its page and disappear together with it.

| Module | At the start |
| --- | --- |
| Sets, rest timer, gyms and machines, swapping | always on |
| Suggestion for the next weight | on |
| Cardio | on |
| Sets per muscle | on |
| Crew | off |
| Goal for the body and weight | on, without a goal until somebody chooses one |
| Protein, energy, waist | off |

Off means off: no cards, no notifications, no health queries, no influence on suggestions.

## Exercises and machines

- A set is always logged on one machine in one gym. The machine remembers its name, steps, add-on weight, the personal
  setup ("Seat 4, narrow grip"), a photo and its own history.
- Dumbbells, barbells and body weight are the same everywhere and have one history.
- **Shared trend:** a new machine joins at the current level of the exercise. After that only its own change counts.
- **A gym has kinds of machines**, not one entry per exercise. A cable tower is one machine, no matter how many exercises
  are done on it. Flat and incline are versions of the same kind, and a gym can have two of the same.
- **One cable tower has one set of weights**, for every exercise and on both sides. A second tower is a machine of its own, with its
  own name, weights and history.
- **The way to a gym:** with one gym its name on Today opens its page. With several it opens one list: a tap takes the gym, "Edit"
  opens its page.
- **Missing in this gym:** the workout takes the closest exercise that works here. The plan stays as it is.
- **Several machines for one exercise:** Encore takes the one that was used last.
- **Swap:** for a machine that is taken or an exercise that does not suit. "Swap" at the top shows other machines for the same
  exercise first, then the closest exercises this gym has. A swap counts for today. The plan is changed in the plan.
- **Gym by location:** optional. The app learns the place at a workout and later chooses the gym when it is opened. Encore
  offers it once, when the second gym is saved. With one gym it has no use, so there is no switch and no look at the location.
- **Free weights differ, too.** Dumbbells go up in equal steps, in two, or are entered one by one. Bars that a gym does not have are
  switched off. Exercises with them are replaced there like the ones of a missing machine.
- **Plates:** for barbells the app draws one side of the bar. Yellow is what goes on next. It takes as few
  plates as possible, rather four of 20 than a mix. The warm-ups follow from that, so plates are only ever added.
  Plates of one size are counted: "4 × 20 + 2.5 + 1.25".
- **Kinds of load:** a stack with a pin, dumbbells, a bar with plates, a Smith machine with a bar of its own weight, a
  machine loaded with plates, body weight with more or less, and time. Kettlebells count as dumbbells, bars with a fixed
  weight as a stack. Bands are left out, their load can't be compared.
- **Plate-loaded machines** show the sum of all plates, like "20 + 10 each side = 60 kg". The machine itself only counts if
  its weight was entered.
- **Uneven stacks:** one types what is printed on the first plates, the rest follows. If the numbers are pounds rounded to
  kilograms, Encore finds the pounds behind them (23, 27, 32 is 50, 60, 70 lb). Any plate can be changed, alone or with all
  above it. If there is a history for the machine, Encore suggests the plates from it. Dumbbell racks can change their
  step once, for example 1 kg up to 10 and 2 kg after that.
- **Kilograms and pounds:** a machine keeps the unit printed on it. Encore converts for the history.
- **Time:** planks and carries are held. After tapping start there are five seconds
  to get into position. The last time plus five seconds is the next goal.
- **Pairs:** two exercises of a day can be done in turns, one set of each, then the rest. They are tied together in the
  plan day, and the set screen shows both.
- **Notes:** a machine keeps its setup, an exercise can have a note. A note shows up only the next time, or always.
- **One side at a time:** left and right together are one set, logged once.
- **Own exercises:** when the search finds nothing, the name is taken over. One taps the muscles on the body, picks the
  equipment and the closest figure. After that it counts like any other.
- **Which exercises:** 139 in total, compared with public lists of what people log most. Left out on purpose: Olympic
  lifts, jumps, sleds and bands. They can be added as an own exercise.
- **Forearms and adductors** are shown on the body for an exercise, but do not count as open in the week. They work along
  in many exercises anyway.
- **Search** also knows other names (Military Press, Scott Curls) and can be limited to what the gym has.
- **Two sentences per exercise** say how to do it: how to get into position, and what to look for while moving. No videos, no
  long lists, nothing that needs a trainer to understand. They stand on the page of the exercise, next to its history.
- **Figures:** the app draws every exercise from a start and an end pose. The working muscle is blue. No image files, no
  licences of others.

## Progression

First more repetitions, then more weight. **The first set leads:** it gets the extra repetition, and it alone decides about the
next load. Whoever trains to failure is tired afterwards and does one or two fewer, so equal sets would only slow them down.
The sets after it show what they were last time, as a guide. A heavier load is only suggested if the first set is still
likely to reach the lower end of the range. The second one may fall below it for a while.
Examples for 2 sets of 5 to 8:

| Last time | Next step | Suggestion | Why |
| --- | --- | --- | --- |
| 32 kg × 7, 6 | 34 kg | 32 kg × 8, 6 | The first set is not at the top of the range yet |
| 32 kg × 8, 6 | 34 kg | 34 kg × 5–8 | 5 to 6 repetitions expected in the first set, that fits |
| 40 kg × 8, 7 | 45 kg | 40 kg until the first set has 10 | The jump is too large |
| 40 kg × 10, 8 | 45 kg | 45 kg × 5–8 | Now the jump fits |
| Twice below 5 | – | One step back | Too heavy right now |
| New machine | – | A light start, the first set is a test | Nothing to compare with yet |

Expected repetitions come from the Epley formula: load × (1 + reps ÷ 30). The step back is a rule of our own.

- **Plateau:** after three sessions without progress the app offers four ways: heavier and shorter, another exercise, one
  light session, or leave it. While getting leaner only a real drop counts.
- **After a break** of ten days without any training Encore asks once: a bit lighter, or as before? The answer counts for all
  exercises until each one was done again. One machine that waited longer than that is no break.
- **Three levels** in place of two numbers: heavy 5–8, medium 8–12, light 10–15. Encore picks one for each exercise (large ones
  heavy, small muscles light) and the plan can change it. When more weight is up is never a setting.
- **The first weight** depends on the size of the exercise, rounded down to what the machine or rack has. One arm or leg on a
  stack takes half. An empty bar stays an empty bar.

  | Size | Examples | Stack, of its heaviest weight | Each dumbbell | Plates per side |
  | --- | --- | --- | --- | --- |
  | Large | Leg press, chest press, rows | a quarter | 10 kg | 10 kg |
  | Medium | Leg extension, curls, shoulder press | a sixth | 6 kg | 6 kg |
  | Small | Lateral raise, reverse fly | a tenth | 4 kg | 4 kg |

- **Fewer sets than planned** hold nothing back. The first set leads anyway, and the ones left out keep their old numbers.
- **Another weight than suggested** gets the repetitions that fit it, from the same formula.
- **Sets per muscle:** direct work counts as one set, helping muscles as half a set.
- **Less time:** whoever has less time leaves exercises out in the list of today. Encore does not pick them, a number of minutes
  would promise more than it can know.

## During a workout

- **One hand, little attention.** Everything to tap during a set sits at the bottom in the same place, for every exercise
  and in every state: weight, repetitions, then the button. Nothing moves when a set is done or the rest begins. The picture
  above shows what to set up.
- **One strip for all sets:** warm-up, planned sets and encore side by side. A tap on a finished one corrects it.
- **One line for now:** below the strip stands what it was last time and what is new, "+1 rep". What to do today is not repeated
  there, it stands in the strip and in large numbers below. If nothing is new it only says "Like last time". During the rest the
  same place shows the time and what comes next, "Then 45 kg × 6". When the rest is over it turns white: "Go, set 2". For a
  moment the button ignores taps, so nobody logs a set that was not done.
- **One question at a time:** a question (does the stack fit, was it this machine) comes alone, before the exercise is shown.
- **After the last set** the lower half shows the next exercise with its machine, setup and load, because the walk there
  and the setting up happen during the rest.
- **A best set** is named right away, in the line with the rest. Best means the strongest set on this machine so far.
- **Rest fits the exercise:** 3:00 for large leg exercises, 2:30 for pressing and pulling, 1:30 for small ones and after a
  round of exercises in turns, one minute after the last warm-up set. One tap adds 30 seconds. The settings can make it the
  same for all. There is no time per exercise.
- **Warm-up:** one or two light sets before the first exercise for a muscle, at about 55 and 75 % of the load, if that is
  at least 15 kg. They are never saved and never count. One tap skips them. Meanwhile the strip says
  what they lead to, afterwards they shrink to a tick.
- **The very first set of an exercise** has a button for how to do it in the line below the sets, also when a rest just ended. It is
  gone after that set, the "i" at the figure stays. With the body alone nothing can be made lighter, so Encore says instead: swap
  the exercise if the lower end of the range is too much.
- **A new machine** starts light, and the first set is a test: as many clean repetitions as possible, 15 at most. The number finds the
  load of the second set, so nobody has to guess how many more would have been possible. In the range means the same load, more or
  fewer a load that fits by the Epley formula. At 15 nobody knows how many were left, so the next load is the one where somebody with
  nothing left still gets into the range. A step is never much more than a third.
  - **No number stands there before the set**, because a beginner would take it for the goal and stop: "20 × ?". The line says "As many
    as you can do cleanly", below it "15 at most, then enter them". The first tap on plus or minus shows a number to count from.
    "Set 1 done" without one asks "How many did you do?" and saves nothing. The Lock Screen has no button until then, and on the Watch
    the crown has to be turned first.
  - **With a bar, squats and dumbbells for the legs** the test ends at 10 and asks for as many as are safe. The range is not shown.
  - **The body alone and time** are no test, there is nothing to make lighter.
  - **Whoever picks another weight** knows theirs: a normal set, and the weight stays.
  - **The test does not count afterwards.** If it led to another load, the next workout builds on the second set and is compared with that.
- **Before a large step** (more than 10 %) Encore asks after the last set how many more would have been possible. "None" repeats the
  load once more. Otherwise nobody is asked for effort, also not right after a test.
- **Encore:** one more set after the planned ones, as often as wanted. It counts like every other set, but never
  holds the next suggestion back.
- **Every set can be corrected**, today and long after the workout. Suggestions, records and goals follow.
- **Changing today** happens in the list of exercises, not on the set screen: more or fewer sets for the exercise that is up,
  delete with a swipe, move by holding, add. Pulled out of a pair an exercise is on its own. Everything there counts for today
  only, so nobody is asked about the plan afterwards. Only a free workout can become a day of it.
- **Giving up** a workout with sets asks what should happen to them: save and finish, keep training, or delete everything.
- **Lock Screen:** the next set with one button to finish it, then the rest. Changes to load or repetitions happen in the app.

## Without a plan

- **Free workout:** under "What do you train today?". It starts with what is still open this week and what one does often.
  After each exercise Encore suggests what fits next. Sets count like any others.
- **Share a plan** as a file, over any app: days, exercises, sets and repetitions, own exercises included. No loads, no names, no
  gyms, and no server. Whoever opens it sees the plan first and then decides. It is added to the own plans.
- **Start from anywhere:** Siri, Spotlight and the Action button can start the training that is up.
- **How often:** the setup asks for the workouts per week and shows one plan for the answer, not a list to compare: 2 and 3 full
  body, 4 Torso/Limbs, 5 push, pull, legs, upper and lower body, 6 Push/Pull/Legs twice. It starts with 3. Next to it there is only
  an own plan, for every other rhythm.
- **A suggestion with an opinion:** the setup says openly that this is how we would train. Two sets everywhere, the third one is the
  encore. Large exercises are heavy, small ones lighter. No plan leaves out a muscle, and from three workouts on every muscle gets
  at least four sets a week. Everything can be changed.
- **Another plan later:** the page of the plan leads to the same question and the same suggestions, to the file of a friend, and to
  an own plan, empty or as a copy. It starts with how often one trains now. Fixed days stay fixed. The plan from before is kept.
- **No weekdays in the setup:** the days follow each other. Fixed weekdays are on the page of the plan, for those who want them.

## For advanced lifters, later

Reps in reserve for every set, drop sets and a light week every six weeks. All off at first, on a page of their own in the
settings, so nobody else has to understand them.

## Which training is up

- **Today says what is up**, with a strip of seven real days below it: yesterday, today and the next five. Yellow is always
  today, never just the day on screen.
- **In order** is the start: the days of the plan follow each other, whatever the weekday. A missed day waits, and everything
  behind it moves along.
- **Fixed days** give every training a weekday. A missed one stays open until the end of the week and can be caught up on any day.
  The plan shows the week once: a tap opens the training, the arrows change the day. Below are only trainings without a day.
- **Something else today:** a tap on the name of the day shows all trainings. In order, one question decides about the day that
  was up: it comes afterwards, or it is left out. The strip shows what that means before anything is chosen. After a finished
  training the next one is selected, not the one that was just done.
- **Does everything get its turn?** The plan shows the body with the sets of a week. Four sets are enough, less than one is a gap,
  and a tap on a missing muscle suggests an exercise and the training it fits into: one with a lot for the same part of the
  body, rather one that leaves the muscle out so far, then the shorter one. This is only on the page of the plan, because it is
  about the whole week.

## Several plans

- **One is active, the others wait.** Whoever has one plan sees nothing of this. From the second one on, the page of the plan shows the
  name of the active one, and the others below it. Every plan has the same page and can be changed there, also before it is used.
- **One question to switch:** after this round, or now. After the round is selected, so no training is left out. If nothing of the
  round was trained yet, it is now. With fixed days the change comes on Monday.
- **A round** is once through the plan, its last rest day included. A workout that runs is finished first.
- **A change that is planned** stands on the page of the plan, where it can be taken back, and as one line on Today. The strip of
  days and the widget show the days of the next plan already.
- **A plan starts at its first day,** also when it comes back. Only if nothing was trained in between it goes on where it was.
- **Weights and history belong to the exercise,** so they go on in every plan. Each level keeps its own numbers. The first time at
  another level, Encore works out the weight from the last one.
- **Weeks in a row and the duel** count a week with the plan of its own time, never with a plan that came later.
- Encore never switches on its own every few weeks. People know best when they want something else.
- The active plan cannot be deleted. A plan without any exercise makes room by itself.

## The first minutes

Goal, plan and gym, then the first training can start. The gym is large or small, in words that somebody new recognises, and is
called "My gym" until somebody gives it a name. "Just train" is selected at first, so nobody is pushed towards changing
their body. Nobody has to know in front of the couch how heavy the stack in the gym is:
standing at a machine for the first time, Encore asks once whether its weights are right, and whether the machine exists at all.
A new gym only asks for the machines that the plan needs. Encore says right away what it will do instead of a missing one.
A small gym has few machines, so what the plan needs and the list lacks counts as missing from the start and is replaced. It can be
added on the page of the gym. At home there is nothing until somebody says so, and Encore asks for the dumbbells and bars right
away, because every home is different. In a large gym Encore asks instead, at the first set.
Whoever likes can look at all machines and weights right away.

- **Tracked somewhere else before?** The import is a quiet link on the welcome page, before any question. It brings a plan along, so
  only the gym is asked afterwards, and how often only if the file has no plan. No gym exists yet, so the import does not ask
  which one it was. The machines settle that at the first set.

- **Everything is new:** an exercise without a history says "2 sets, 8 to 12 reps" in words and "New" in place of a weight. The short
  form "2 × 8–12" comes later, next to a weight.
- **An own plan starts empty.** The setup does not promise a workout then. Today says "No exercise yet", its yellow button opens
  the day in the plan, and as long as nothing is in it a link leads back to the ready-made plans.
- **An empty history** leads to the workout. The import is a link above that, because most people bring nothing along.

## History and goals

- **Week:** which muscles had enough, what got better, what happened on which day. It looks back. What comes next is on Today.
- **Exercises:** the staircase of an exercise, one plate per step of its machine, with the next one already drawn.
- **All workouts** by month, with a filter for each day of the plan.
- **Year:** everything moved, compared with something heavy, one plate per workout.
- **Goals** are plates to earn: a load and repetitions for one exercise. The app says how far it is and, from the pace so
  far, about when. No date to miss. Reached goals and round numbers (100 workouts, 50 tonnes) stay as plates.
  They stand under Year and on the page of the exercise. The goal for the body has a page of its own, without them.

## Cardio and body

- The first time Encore asks what it is, with a picture for each of the seven kinds. Afterwards it opens with the last one, and
  "Other kind" leads back to the pictures. Steady or intervals comes after that and is small, because most people never need it.
- Nothing is noted for later. Cardio has its card on Today, and the week only looks back: how many of the 150 minutes are done.
- Cardio follows the last set or fills a rest day. It runs with a clock or is entered afterwards: duration, speed, incline
  and how it felt. Easy means a small step up, too hard a small step down.
- Intervals: warm-up, fast and easy parts in rounds, cool-down. Sounds and the Lock Screen say what comes next. The goal is 150 minutes of moderate activity per week.
- A goal (leaner, hold, build) changes what counts as good:

| Goal | Weight trend per week | Success |
| --- | --- | --- |
| Leaner | −0.25 to −1 % | Strength held |
| Hold | ±0.25 % | Small steps |
| Build | +0.15 to +0.5 % | More weight or repetitions |

- The seven-day average is large, single days are small dots. There is no target weight and no reminder to weigh in.
  A tap on the chart opens the latest values, to delete a wrong one.
- Waist is optional and off at first. A guide leads to the same spot every time.
- **The goal suggests, the user confirms.** If the trend does not fit, Encore proposes one change with the reason. Nothing
  changes by itself. The first two weeks stay quiet, because the trend still shows the time before. After a "no" the same idea
  rests for two weeks.

| Goal | What happened | Proposal |
| --- | --- | --- |
| Leaner | Too fast. Always comes first | Eat a little more, and one cardio session less if there are more than two |
| Leaner | Fewer than 60 % of the exercises kept their strength | Hold for four weeks |
| Leaner | No change for three weeks | One more cardio session, four at most. Never less food |
| Build | Weight goes down | Eat a little more |
| Build | A main muscle gets fewer than eight sets in a week | One more set of the exercise with the fewest |

- **Holding counts as a win** while getting leaner, in the summary and the history. The crew duel stays the
  same for everybody.
- **Today does not show the goal.** It lives in the history. When Encore has an idea or the weeks are over, a dot on the tab leads there.
- **Review** after twelve weeks: strength, weight and waist, then keep going, hold or build. After getting leaner, four weeks of
  holding come first.
- No food diary, no barcode scanner. Two small extras are off until somebody switches them on: a daily tick for protein, and
  an estimate of the daily energy from the weight trend. The estimate needs three weeks with eight values and is always a range.
- If another app writes eaten calories to Apple Health, one row shows them and names the source. It is offered once when
  such data is found and stays invisible otherwise.
- **Time off** for holidays or illness, with or without an end. The weeks of a goal stand still, the crew sees that somebody is
  away but not why, and weeks in a row are not lost. After ten days Encore asks if the weights should start one step lighter.
  All sets stay: about three weeks off cost hardly any strength or muscle.

## Weeks in a row

- **A week counts, not a day.** It is full with as many training days as the plan has in seven days, on whichever days. A rest day costs
  nothing, and more training than planned brings nothing. Cardio alone does not count.
- **A joker** is earned with four full weeks, one at most. It saves one missed week on its own and does not count as a week.
- Time off ends nothing. The running week cannot end anything either, and a week in which the plan changed needs the smaller number.
- Nobody knows the plan of the time before Encore, so there one workout makes a week. That way an import brings its weeks along.
- **Small on Today, large once a week:** one word next to the headline from two weeks on, and a page of its own after the workout that
  makes the week full. When a run ends, Encore says nothing. The next full week is a new run, with the best one so far to beat.
- **On the Home Screen** a widget shows the next workout, the week and the weeks in a row. It never says that something is missing.
- No levels, points or leagues.

## Crew

Small groups with an invitation link, not a public network. One person can be in several, each with its own rules and its
own view of that person. [Crew](crew.md) has all rules and what the server knows.

- **Shared gyms:** if one person sets up a machine, everyone has it. Photos, personal setups and what somebody lifts stay
  private.
- **Weekly duel:** points for beating your own last time, so beginners can win. Extra sessions give no extra points.
- **Shared plans:** everybody can show their plan to the crew, without weights. Whoever likes it adds it to their own.
- **Shared goal, cheering.** No streak in the crew: a rest day counts as done, and nobody lets others down.
- Body weight, goal, protein and notes never leave the iPhone.

## Apple Watch and Apple Health

- Everything works without a Watch. With one, the iPhone can stay in the pocket: start, set, rest, cardio and how it felt.
  Weight and repetitions change with the Digital Crown, and a tap on the wrist says that the rest is over.
- The iPhone has to be near, because it keeps the plan and the history. Swapping exercises and the summary stay there too.
- The pulse shows during rest and cardio. If the age is known from Apple Health, cardio says light, moderate or hard.
- Written: strength and cardio workouts. Read, each asked for separately and only when its module is on: steps, pulse
  during cardio, body weight.
- A lower pulse at the same speed is called a good sign, not proof. Calories from the Watch are not shown.

## Before the App Store

Everything above is built, except the page for advanced lifters. What is missing for version 1.0:

- The Watch app and the crew in daily use, with real people in real gyms.
- TestFlight, and with it links that open the app and notices from a crew.
- A note in the app that suggestions are not medical advice.

Later maybe: more exercises, Android.
