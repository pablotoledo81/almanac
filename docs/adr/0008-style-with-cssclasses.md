# 8. Style notes with `cssclasses`

Accepted 2026-12-08.

## Context

An Almanac note should look like one, and you should see at a glance whether it's a Tree, a Shoot or a Leaf. Obsidian's styling can't read a note's `type`, so something else has to tell it.

An earlier build worked it out from what was on the page, using `:has()` in the CSS. That needed no extra property. But Obsidian advises against `:has()` for performance, and it ran on every note as you typed. The Almanac is meant to grow for years, so it can't slow down as it does.

## Decision

Every Tree, Shoot and Leaf carries a look class in Obsidian's `cssclasses` property, and the CSS keys on that. It's Obsidian's documented way to style individual notes.

## Rejected

- **Working the page out with `:has()`**, for the reasons above.
- **Leaving notes unstyled, and styling only the views in them.** It loses the kind above the title and the section headings.

## What it costs

The class can go missing. Templates set it, so nobody types it, and Odd notes lists any note without one. Where the styling still leans on undocumented Obsidian behaviour: [the Obsidian research](../research/obsidian.md).
