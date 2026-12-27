# Prototype: one body for every note

Throwaway, not for merging. It answers [Can you write first, then apply a template, and have it land properly?](https://github.com/pablotoledo81/almanac/issues/26)

- `index.html`: the mockups. Open it in a browser. `page.src.html` is the same page without the stylesheet copied in.
- `../vault`: the changed templates, lists and styling, with made-up notes. Not tried in Obsidian.

## One Related list

For [What does one Related list look like on every kind of note?](https://github.com/pablotoledo81/almanac/issues/28)

- `related.html`: the chosen layout, C by role, on every kind of note. Add `?variant=today`, `A` (by kind) or `B` (flat) to see the others. `related.src.html` is the same without the stylesheet copied in.
- `Related.base` has a view for each: `Related` (by role, the one the notes use), `Related by kind` and `Related flat`. Tried on a phone, apart from the last spacing and fold arrow fixes.

## A Reference in a list

For [How should a Reference look in a list?](https://github.com/pablotoledo81/almanac/issues/30)

- `reference.html`: icon ideas in all four sets, with switches for the end of the row and a quieter name. `?variant=A` (label), `B` (book), `C` (page) or `today`. `reference.src.html` is the same without the stylesheet copied in.

Chosen: the book (a diamond in Shapes, R in Monograms), nothing at the end, the name as on a Leaf. The icons and styling are in `../vault`. Not tried in Obsidian.

## The final templates

For [What goes in the default template, and in each kind's template?](https://github.com/pablotoledo81/almanac/issues/33)

- `../vault/Templates/Almanac` has the agreed templates: Seed is the default template, and holds the body and shared properties, and a kind sets only `type` and `state`. The layouts are gone.
- `Trees/Long list` has 40 Leaves, to check that a long list draws every row.
- Set the default template by hand: Settings → Files and links. Not tried in Obsidian.
- The header reads as a phrase, state then kind ("Thirsty Tree"), in the state's colour with the state in bold. Not tried in Obsidian.
