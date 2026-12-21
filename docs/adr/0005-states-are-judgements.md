# 5. States are judgements; Visit due is a flag

Accepted 2026-11-23, updated 2026-12-20.

## Context

The Almanac is meant to show which areas are thriving and which are neglected. The obvious way is to count activity: lots of finished tasks means healthy, and silence means neglected.

But activity is a poor guide to how an area of life is doing. Daily meditation leaves no trace in a task list. A Tree with nothing going on might be neglected, quietly fine, or resting on purpose. Only you can tell which, and stopping to ask is the point.

## Decision

You decide a note's state. The Almanac never works it out for you.

What it can know is whether a date you chose has passed. That shows as a flag beside the state, and never changes it. States are judgements, and flags are facts.

There is one date, `visit_due`, for every nudge: a Tree's next Visit, when to wake a Dormant note, when to chase a Waiting one. It's a promise to look, not to do. Deadlines belong in a calendar.

## Rejected

- **States worked out from activity**, for the reasons above.
- **An automatic state such as Overgrown.** It mixes facts with judgements in one place.
- **Separate due, wake and Visit dates.** The due date was never set in the trials.
- **A fixed interval between Visits.** You choose the next date each time.
- **Tracking "last done" or "last in touch".** Seeing the list is the nudge: a list of friends reminds you who you haven't seen.

## What it costs

The Almanac is only as honest as you are, and a Tree you never Visit keeps its old state.
