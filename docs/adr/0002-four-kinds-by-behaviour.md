# 2. Four kinds of note, told apart by behaviour

Accepted 2026-12-08.

## Context

The Almanac holds very different things side by side: areas that last a lifetime, projects that finish, single actions, and things worth keeping. It has to tell them apart, because you treat them differently.

Early versions sorted them by level, as a ladder from area down to task. In use, that meant stopping to ask "which level is this?", and the answer was often unclear. Are holidays an area, part of one, or a project?

## Decision

A note's kind says how it behaves over time, not where it sits. "Does this end?" settles most cases.

- A **Tree** lasts.
- A **Shoot** ends.
- A **Leaf** is one action.
- A **Reference** is kept to be found, and never tended.

A note with no type yet is a **Seed**. You can write a thought down without deciding what it is, and sort it later in one step.

## Rejected

- **Levels (Tree, Branch, Shoot, Task).** One idea took three notes, three templates and hand-linking. See [ADR 3](0003-trees-relate.md).
- **One middle note between Tree and Leaf.** Only its state would tell a project from a lasting area or a reference.
- **Seed as a kind, with its own template.** It was one more template to apply before the real one.
