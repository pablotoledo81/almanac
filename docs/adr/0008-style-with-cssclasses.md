# 8. Style notes with `cssclasses`

Accepted 2026-12-08, updated 2026-12-28.

## Context

An Almanac note should look like one. Obsidian's styling can't tell an Almanac note from any other, so something has to mark it.

An earlier build worked it out from what was on the page, using `:has()` in the CSS. That needed no extra property. But Obsidian advises against `:has()` for performance, and it ran on every note as you typed. The Almanac is meant to grow for years, so it can't slow down as it does.

## Decision

Every note made from the Seed template carries one shared class, `alm-note`, in Obsidian's `cssclasses` property, and the CSS keys on that. It's Obsidian's documented way to style individual notes. The class is the same for every kind, and the note's header shows which kind it is.

## Rejected

- **Working the page out with `:has()`**, for the reasons above.
- **A class for each kind.** We did this at first, to show the kind above the title. But Obsidian adds to `cssclasses` when you apply a template, so a Leaf that became a Shoot kept both classes. The header reads the kind from `type`, so it can't go stale.
- **Leaving notes unstyled, and styling only the views in them.** It loses the styled title and section headings.

## What it costs

The class can go missing. The Seed template sets it, so nobody types it, and Odd notes lists any sorted note without it. Where the styling still leans on undocumented Obsidian behaviour: [the Obsidian research](../research/obsidian.md).
