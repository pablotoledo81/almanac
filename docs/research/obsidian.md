# Obsidian: where the Almanac follows its advice, where it doesn't, and why

Read this before upgrading Obsidian, or when something looks wrong after an update. It records every place the Almanac relies on something Obsidian doesn't document, or departs from Obsidian's published advice, so the reasons don't have to be rediscovered.

Checked against (December 2026):
- Bases help: [syntax](https://obsidian.md/help/bases/syntax), [functions](https://obsidian.md/help/bases/functions), [create a base](https://obsidian.md/help/bases/create-base)
- [Properties](https://obsidian.md/help/properties) (`cssclasses`)
- [Theme guidelines](https://docs.obsidian.md/Themes/App+themes/Theme+guidelines) and the [theme checklist](https://docs.obsidian.md/oo/theme)

Minimum Obsidian version: **1.10.3** (formulas that return HTML from `html()` render from then on).

## What follows the advice

- **Core plugins only** (Templates, Bases); no community plugins.
- **Per-note styling uses `cssclasses`**, Obsidian's own property for "styling individual notes using CSS snippets". Every Tree, Shoot and Leaf carries `alm-tree`, `alm-shoot` or `alm-leaf`; views pages carry `alm-view` or `alm-home`. The templates set it, so it's never typed by hand. (Before 2026-12-08 the CSS worked out the page from its content with `:has()`; changed for performance, below.)
- **Colours are CSS variables**, set under `body.theme-light` and `body.theme-dark`; hex values appear only in the tokens block of `almanac-ledger.css`.
- **No `!important`**, so your own snippets can still override the Almanac's.
- **No remote assets**: icons are SVG data inside the CSS.
- **Padding, not margins, for vertical space** in anything Live Preview draws (the checklist: the editor measures line heights).
- **No `file.backlinks`** in any view (the Bases docs call it performance heavy). Views find what's linked through each note's own `related`.
- **Property types** are set in `.obsidian/types.json` (dates as dates, `related` as a list).

## Where it departs, and why

### 1. `:has()` (the checklist: "Don't use `:has()` unless absolutely necessary")

Down from 48 to 14 uses (2026-12-08), then 15 with the Related list. None of them looks at a whole page any more, so typing in a note doesn't make the browser re-check them across the page. What's left:
- **Inside one row of a list** (`.bases-list-item … :has(…)`): to find which cell holds which formula (the icon, the state word, the muted second line) and to style a row by its kind and state. Bases gives cells no class or attribute of their own, so there's no other hook. Each check looks only inside one row of an embedded Almanac view.
- **The edit button on an embedded view** (`.cm-embed-block:has(.bases-embed[alt~="no-toolbar"])`): only on Almanac pages, only for that block.
- **An empty Related list** (`.bases-embed[alt~="alm-related"]:not(:has(.bases-list-item, .bases-group-heading))`): to say "Nothing related" when it has no rows or groups. Bases gives an empty list no class of its own. The check looks only inside that one list.
- **Hiding `Bases/` and `Templates/` in the file explorer** (`hide-bases.css`, `hide-templates.css`): the explorer has no other hook for one folder. Only the explorer's folder rows are checked.

If Obsidian ever gives Bases cells a class or `data-` attribute naming their property, replace the row-level `:has()` with it.

### 2. Words after `|` in an embed (`![[Leaves.base#Active|no-toolbar alm-subgroups]]`)

The Bases docs only show `![[File.base#View]]`. Obsidian puts the text after `|` in the embed's `alt` attribute, and the CSS keys on it: `no-toolbar` (hide the toolbar and frame, draw Ledger rows), `alm-header` (a note's header line), `alm-subgroups` (quiet group labels), `alm-related` (says "Nothing related" when the list is empty). There's no documented way to style one embedded view differently from another.
**If it breaks** (an embed shows a toolbar and plain rows): check what the embed element's `alt` attribute now holds (Developer tools), and change the `[alt~="…"]` selectors.

### 3. Bases' internal class names

The rows and headings are styled through Bases' own elements: `.bases-embed`, `.bases-view`, `.bases-list-group`, `.bases-list-item`, `.bases-list-property`, `.bases-group-heading`, `.bases-group-value`, `.collapse-indicator` (a group's fold arrow), `.bases-toolbar`, `.bases-header`, and the variables `--bases-embed-width`, `--bases-embed-transform`, `--bases-embed-border-width`, `--bases-embed-border-radius`. The theme guidelines warn that class names and nesting change between versions. Bases is new and changing quickly, so this is the most likely thing to break.
**If it breaks**: the views still work and show the same notes; they only look plainer. Open Developer tools on a list, compare its elements with the names above, and update `almanac-ledger.css`.

### 4. Formulas that build HTML (`html()`, `escapeHTML()`)

Documented, but the Almanac leans on them: every row's icon, state word, flag and second line is HTML built by a formula, with classes (`alm-mark`, `alm-k-<kind>`, `alm-s-<state>`, `alm-end`, `alm-sub`, …) that the CSS colours. Anything from a note (names, states) passes through `escapeHTML()`. Needs Obsidian 1.10.3 or later.

### 5. Grouping a view by a formula (`groupBy: property: formula.group`)

The docs only show grouping by a note property. The Trees page (Visit due, Next visit, Dormant), Leaves → Active ("Loose leaves") and the Related list (For, Growth, See also) group by formulas, and this works in practice. Group order is alphabetical by name (the names on the Trees page and in the Related list are chosen for that).
**If it breaks**: group by the property instead (`related` on Leaves, which brings back "None" for Leaves with no Shoot or Tree). On Related, take the grouping out: the icons still tell the kinds apart.

### 6. Shared formulas are copied into every base

Bases can't share formulas between files, so the shared ones (`mark`, `end`, `namesThis`, `stateRank`, …) are repeated in each `.base` file and must be kept identical. Change them everywhere at once (a search and replace across `Bases/`).

## Robustness choices

- **Unresolved links**: `asFile()` is documented only for links that point to a real note, so every lookup checks it first: `if(value.asFile(), value.asFile().path == this.file.path, false)`.
- **The working-day check** uses the ISO weekday number (`format("E")`), not the day's name, which Moment.js translates into the app's language.
- **Missing look class**: the Odd notes view on Shed lists any Tree, Shoot or Leaf without its `alm-<kind>` class (e.g. after changing `type` by hand). Apply its template again to fix it.
- **Property names** are 9 characters or fewer so the phone shows them in full. `cssclasses` (10) is Obsidian's own name and can't be changed; properties are hidden in notes anyway.

## What core Obsidian can't do

Limits that shaped the design, found while building it:

- **No dropdown property.** Any value can go in `state`, hence the Odd notes view.
- **No creating a note from a template in one step**, and no naming a note from its content.
- **No moving a note automatically** when its properties change.
- **No opening a page at startup**, so Home is the first bookmark.
- **No roll-ups of any depth in Bases.** A formula can read a linked note's properties, but only a fixed number of links away.
- **No setting to hide a view's toolbar**, or to lock a view against edits. CSS hides the toolbar.
- **Long property names are cut off on the phone.** 9 characters show in full.
- **Titles can't hold** `: / \ ? * " < > |`, so URLs go in the body.

## What `sort-notes` relies on

Links resolve by note name, regardless of case, so moving a note doesn't break `[[links]]` to it. Names must stay unique. A link written with a folder path (`[[Seeds/Note]]`) can break.

## Performance to watch as the vault grows

- Every embedded view scans the whole vault, then filters. A Tree opens about five (its header, Open leaves, Shoots, Related trees and Related); Home one; the Leaves page two. At a few thousand notes this should still be quick. If opening a Tree gets slow, the first candidate is `Header.base` (a whole-vault scan to show one note's own properties).
- Pruning and deleting old Done Leaves (Shed, and the Leaves page's Done list) keeps the vault, and every view, smaller.

## After upgrading Obsidian: a two-minute check

1. Open Home, a Tree and the Leaves page, in Reading view and Live Preview, on the desktop and the phone.
2. Rows are full width with the icon in front and the state word at the right; no toolbars on embedded views; the eyebrow (VIEW, ALMANAC) sits above a page's title.
3. Leaves → Active shows quiet group labels and Loose leaves; the Trees page groups Visit due, Next visit, Dormant in that order.
4. Shed → Odd notes is empty (or lists only what you expect).

Anything off: look it up in sections 2, 3 and 5 above first.
