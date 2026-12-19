# 6. One state property, unrestricted

Accepted 2026-12-08.

Every Tree, Shoot and Leaf has one `state`. Trees take health states (Healthy, Thirsty, Drowning), and Shoots and Leaves take work states (Active, Waiting, Done). Any of them can be Dormant or Pruned.

Nothing stops you putting the wrong state on a note. Core Obsidian has no dropdown property, so a restriction would need a plugin. The Odd notes view lists combinations that don't fit, so nobody has to remember the rules.

**Waiting is separate from Dormant.** Waiting is short-term and still in flight: the next move is someone else's. Dormant means resting on purpose, perhaps for good. One list mixing "back next Tuesday" with "maybe never" would grate.

## Rejected

- **The same states for every kind.** Some make no sense: a Tree is never Done.
- **Two state properties.** They would split big and small Trees, which are one kind.
- **Blocked**, as a state of its own. It's covered by Waiting.
