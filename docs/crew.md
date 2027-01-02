# Crew

Training together without comparing bodies or weights. This page says what a crew is, what it may know, and how app and
server work together. The screens are in [mockups](mockups/README.md).

## The idea

- **Your people, not a network.** No search, no followers, no public profiles. Whoever has the code gets in.
- **Several crews per person.** The gym friends want a duel, the family only wants to know that you are fine. Every crew starts with
  duel and goal and can switch them off in its settings, and in every crew you decide again what it sees and what you are called.
- **You against yourself.** Points come from beating your own last time. Nobody has to lift what somebody else lifts.
- **Everything still works without it.** Crew is a module that can be switched off, and nothing is sent before
  you create or join one. Offline, the app shows the last state.

## What a crew does

| Part | How it works |
| --- | --- |
| **Weekly duel** | Everybody can fill twelve plates per week, see below |
| **Shared goal** | All kilograms of a month together, compared with something heavy. The next thing is always a bit heavier than last month |
| **Just being there** | With duel and goal off, the crew only shows on which days somebody trained |
| **News** | Reached goals, new plates, a new gym, a new face. One tap cheers |
| **Shared gyms** | One person sets up the machines, the others take them over. Settings and weights stay private |
| **Notices** | Off until you say yes, in every crew. When somebody cheers for you, and one reminder on Sunday, see below |
| **Shared plans** | One plan per person, as it was when it was shared. The others look at it and can use it as their own |

### Twelve plates

The duel has to be fair between two and five workouts a week, and between beginners and people with years of training.

- Every planned workout can bring three points: one for doing it, one for the first exercise that got better, one from three
  better exercises on. A first time on a machine counts as better.
- Points are divided by what the plan you began the week with allows and turned into twelve plates. Somebody with two planned workouts can fill
  all twelve, just like somebody with five.
- More workouts than planned do not add anything. A rest day never costs anything.
- Somebody on a break is not in the duel. Their column says so and stands last.
- The week starts on Monday, everywhere.

A tap on the columns explains this in three lines. In the first week one sentence below them says what brings plates.

After a workout the summary says what it brought: the plates, and one sentence about the next person. With several duels it is the
crew where the most happened. A workout that brings nothing is not mentioned.

### Notices

Rare on purpose, without a sound and without a number on the icon. The crew page asks once, later it is a switch in the settings of
the crew. There are only two:

- **Somebody cheers for you.** Once per person and piece of news, even if they take it back and cheer again.
- **Sunday between 10 and 12, German time,** if somebody is one to three plates ahead of you. At most one per week, for the crew where
  the least is missing. Nobody on a break gets it or is named in it. The server does not know whether another workout is planned.

`CrewScore` in `TrainingCore` calculates this on the iPhone. The server only stores the result.

## What the server knows

| Known | Never sent |
| --- | --- |
| A random token per iPhone, stored as a hash | Mail address, phone number, Apple Account |
| Your name in this crew, chosen by you | Single sets, weights, repetitions |
| Plates per week, if shared | Body weight, waist, pulse, steps |
| Training days of a week, if shared | Location, time of day |
| That you are on a break this week, if plates or days are shared | Why, since when, or until when |
| Kilograms per month as one sum, if shared. Others only see the sum of the whole crew | Notes and personal machine settings |
| Reached goals as the name of the exercise, plates for workouts, weeks and tonnes | How much was lifted for it |
| Machines of a gym that you share yourself: name, exercise and what is on the plates, with unit, places for plates and empty weight. Also dumbbells, bars and plates of that gym, and which bars it does not have | Exercises you added yourself, and machines for them |
| A plan that you share yourself: names and weekdays of its days, exercises, sets and repetitions | Weights, notes, later changes, and exercises you added yourself |
| The address of your iPhone at Apple, only as long as a crew may send you notices | Whether you read them |

Notices go through Apple, as with every app. Apple gets the name of the person, the name of the crew and the number of plates, and the
app turns that into a sentence. A server without a key from Apple does not offer notices, and neither does an app that was built
without a paid developer account.

The settings only offer what does something in this crew: plates with the duel, kilograms with the goal, training days without the
duel. The server does not keep the rest, and forgets it when the crew switches duel or goal. Whoever switches both off shares
their own training days from then on. The others decide that for themselves.

Switching something off deletes what was already sent. Leaving a crew deletes everything of you in it, and "Delete account" does
that for all crews at once. The two memberships of one person have different identifiers, so crews cannot find out about each other.

## Rules

- At most twelve people per crew and ten crews per person.
- A code looks like `HANTEL-482719`, works for seven days, and can be replaced at any time, which makes the old one useless.
  The server allows few attempts per hour. Removing somebody makes the code useless too, so they cannot come back with it.
- An invitation is a link to `/join/` with the code. Without the app it opens a page that shows the code and a button. The page
  never says whether the code exists, because messengers fetch every link for a preview.
- The server keeps five weeks and three months of numbers, 100 pieces of news and 20 gyms per person and crew.
- Whoever creates a crew looks after it: name, duel and goal, removing somebody. If that person leaves, the one who has been there
  longest takes over. An empty crew disappears.
- Whoever is not in a crew cannot find out that it exists.

## Server

`server/` is a small TypeScript service with Postgres, see its [README](../server/README.md). It answers one question with everything
the app shows: `GET /v1/crews`. All other calls change exactly one thing. Sending the same thing twice never counts twice, so the
app can simply send its numbers again whenever it is online.

## Open

- Notices are built, but need a paid Apple developer account, see [infra](../infra/README.md#notices). Nobody has seen one arrive yet.
- A new iPhone gets the token through the iCloud keychain. Without it, one has to join again.
- Links that open the app right away need a paid Apple developer account, see [infra](../infra/README.md#links-that-open-the-app).
  Until then an invitation opens a page with a button.
