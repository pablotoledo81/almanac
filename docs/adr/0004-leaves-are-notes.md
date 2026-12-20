# 4. Leaves are notes that point, and can be loose

Accepted 2026-11-25, updated 2026-12-08.

## Context

Tasks usually live as a checklist inside the project or area they belong to. That makes where a task sits decide what it's for. You have to choose a home before you can write it down, and cut and paste when you change your mind.

It also assumes every task has a home. Plenty don't. Buying cheese isn't care for any part of your life. It just needs doing.

## Decision

Each action is its own note, a Leaf, and names what it's for. Trees and Shoots show their Leaves through a view, rather than holding them.

A Leaf can also name nothing. These Loose Leaves are there to be done, and don't count towards balance. If a group of them starts to matter, that's a sign it deserves a Tree or a Shoot.

## Rejected

- **Checklist lines on the parent**, for the reasons above.
- **Lines in daily notes.** This needs a plugin, and scatters open actions across past days.
- **A catch-all Tree such as Life admin.** Catch-alls quietly become the biggest Tree of all, and hide the balance you're trying to see.
- **Permanent Shoots such as Shopping.** A Shoot ends. These never would.

## What it costs

There's one file per action, so old Done Leaves need clearing out now and then ([ADR 9](0009-not-an-archive.md)).
