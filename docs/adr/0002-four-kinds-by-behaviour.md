# 2. Four kinds of note, told apart by behaviour

Accepted 2026-12-08.

A note's kind says how it behaves over time, not where it sits: a Tree lasts, a Shoot ends, a Leaf is one action, and a Reference is kept to be found. "Does this end?" settles most cases without a judgement about levels.

A note with no type yet is a Seed. That makes capture free, and sorting a single step.

## Rejected

- **Levels (Tree, Branch, Shoot, Task).** One idea took three notes, three templates and hand-linking. See [ADR 3](0003-trees-relate.md).
- **One middle note between Tree and Leaf.** Only its state would tell a project from a lasting area or a reference.
- **Seed as a kind, with its own template.** It was a template to apply before applying the real one.
