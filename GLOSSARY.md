# Glossary

The Almanac's words, and the ones it avoids. Why it has its own words: [ADR 1](docs/adr/0001-garden-language.md).

## Kinds of note

Told apart by how they behave over time, not by where they sit. Each note says what it is in its `type`.

**Tree**: something lasting that needs care: an area of life or work, at any size (Health, Holidays, Pensions, a work stream). The test: would it still matter if every current piece of work in it finished?
_Avoid_: area, domain, branch, sub-tree

**Shoot**: something that ends: a project, usually feeding one or more Trees.
_Avoid_: project, initiative

**Leaf**: a single action. It names the Shoot or Tree it's for, or nothing. A Leaf that needs its own steps and history has become a Shoot. With colleagues it's still a task or a ticket.
_Avoid_: task, action, to-do (inside the Almanac)

**Loose Leaf**: a Leaf that names nothing (buy cheese). It's placed nowhere on purpose, and doesn't count towards balance.
_Avoid_: errand, unsorted task

**Loose Shoot**: a Shoot that names nothing. Like a Loose Leaf, it's placed nowhere on purpose, and doesn't count towards balance.
_Avoid_: standalone project, unsorted project

**Reference**: kept to be found, never tended, such as a recipe or a list. It has no state, is never due a Visit, and names nothing.
_Avoid_: note (as a kind), resource

**Seed**: any note with no `type` yet. Not a kind. New notes land in `Seeds/`, and sorting one turns it into a Tree, Shoot, Leaf or Reference.
_Avoid_: inbox item, idea, someday

## Links

**Related** (`related`): the one link property. Between Trees it has no direction: link from either end and it shows on both. A Shoot or Leaf names the Tree or Shoot it's for.
_Avoid_: parent, child, part of, under (between Trees)

**Growth**: Shoot or Leaf activity on a Tree, or Leaf activity on a Shoot. In Related, it's the group of notes that name this one and aren't Done or Pruned.

## Rhythms

**Capture**: getting a thought in with a title and nothing more. It lands as a Seed.

**Sorting**: giving a Seed its `type` and its `related`. Moving notes into folders is a separate, optional chore.
_Avoid_: processing, triage

**Visit**: looking properly at one note, of any kind. On a Tree: look over its Leaves, Shoots and related Trees, set its health, and choose when to look again. A glance doesn't count.
_Avoid_: review, inspection, check-in, tending

**Visit log**: optional dated lines in a Tree's body, newest first: a gut-feel answer to "how's it going here?"
_Avoid_: remarks, journal

**Seasonal walk**: now and then, looking at all the big Trees together to see where attention is going.
_Avoid_: quarterly review, planning

## States

One per note, always a judgement, never worked out from activity. A Reference has none.

| State | On | Means | Avoid |
|---|---|---|---|
| **Healthy** | Trees | getting roughly the attention it needs | thriving, on track |
| **Thirsty** | Trees | getting less than it needs | neglected, behind |
| **Drowning** | Trees | getting more than is good for it, or for the others | overwatered, overgrown |
| **Active** | Shoots, Leaves | being worked on now | growing, in progress |
| **Waiting** | Shoots, Leaves | the next move is someone else's: you've done your bit, or it's blocked | blocked, on hold |
| **Done** | Shoots, Leaves | finished | harvested, complete |
| **Dormant** | all three | resting on purpose, for a while or for good | paused, parked, someday |
| **Pruned** | all three | let go on purpose, for the good of the rest: a soft delete for things not done | cancelled, abandoned |

Trees' health is set only on a Visit.

## Dates and flags

**Visit due** (`visit_due`): the one date you set. It says when to look at a note again: a Tree's next Visit, when to wake something Dormant, or when to chase something Waiting. Once it passes, the note is flagged until you look. It's a promise to look, not a deadline.
_Avoid_: due date, deadline, overdue
