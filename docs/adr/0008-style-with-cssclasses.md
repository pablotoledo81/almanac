# 8. Style notes with `cssclasses`

Accepted 2026-12-08.

Every Tree, Shoot and Leaf carries a look class in Obsidian's `cssclasses` property, and the CSS keys on it. It's Obsidian's documented way to style individual notes.

An earlier build worked out the page from its content with `:has()`, which avoided the extra property. Obsidian advises against that for performance, and it ran on every note as you typed. The Almanac is meant to grow for years, so performance won.

## What it costs

The class can go missing. Templates set it, so nobody types it, and Odd notes lists any note without one. Where the styling still leans on undocumented Obsidian behaviour: [the Obsidian research](../research/obsidian.md).
