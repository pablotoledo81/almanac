# Obsidian notes: where the Almanac follows Obsidian's advice, where it doesn't, and why

Read this before upgrading Obsidian, or when something looks wrong after an update. It records every place the Almanac relies on something Obsidian doesn't document, or departs from Obsidian's published advice, so the reasons don't have to be rediscovered.

Checked against (December 2026):
- Bases help: [syntax](https://obsidian.md/help/bases/syntax), [functions](https://obsidian.md/help/bases/functions), [create a base](https://obsidian.md/help/bases/create-base)
- [Properties](https://obsidian.md/help/properties) (`cssclasses`)
- [Theme guidelines](https://docs.obsidian.md/Themes/App+themes/Theme+guidelines) and the [theme checklist](https://docs.obsidian.md/oo/theme)

Minimum Obsidian version: **1.10.3** (formulas that return HTML from `html()` render from then on).

## What follows the advice

- **Core plugins only** (Templates, Bases); no community plugins.
- **Per-note styling uses `cssclasses`**, Obsidian's own property for "styling individual notes using CSS snippets". Every Tree, Shoot and Leaf carries `alm-tree`, `alm-shoot` or `alm-leaf`; views pages carry `alm-view` or `alm-home`. The templates set it and the migration adds it, so it's never typed by hand. (Before 2026-12-08 the CSS worked out the page from its content with `:has()`; changed for performance, below.)
- **Colours are CSS variables**, set under `body.theme-light` and `body.theme-dark`; hex values appear only in the tokens block of `almanac-ledger.css`.
- **No `!important`**, so your own snippets can still override the Almanac's.
- **No remote assets**: icons are SVG data inside the CSS.
- **Padding, not margins, for vertical space** in anything Live Preview draws (the checklist: the editor measures line heights).
- **No `file.backlinks`** in any view (the Bases docs call it performance heavy). Views find what's linked through each note's own `related`.
- **Property types** are set in `.obsidian/types.json` (dates as dates, `related` as a list).

## Where it departs, and why

### 1. `:has()` (the checklist: "Don't use `:has()` unless absolutely necessary")

Down from 48 to 14 uses (2026-12-08). None of them looks at a whole page any more, so typing in a note doesn't make the browser re-check them across the page. What's left:
- **Inside one row of a list** (`.bases-list-item … :has(…)`): to find which cell holds which formula (the icon, the state word, the muted second line) and to style a row by its kind and state. Bases gives cells no class or attribute of their own, so there's no other hook. Each check looks only inside one row of an embedded Almanac view.
- **The edit button on an embedded view** (`.cm-embed-block:has(.bases-embed[alt~="no-toolbar"])`): only on Almanac pages, only for that block.
- **Hiding `Bases/` and `Templates/` in the file explorer** (`hide-bases.css`, `hide-templates.css`): the explorer has no other hook for one folder. Only the explorer's folder rows are checked.

If Obsidian ever gives Bases cells a class or `data-` attribute naming their property, replace the row-level `:has()` with it.

### 2. Words after `|` in an embed (`![[Leaves.base#Active|no-toolbar alm-subgroups]]`)

The Bases docs only show `![[File.base#View]]`. Obsidian puts the text after `|` in the embed's `alt` attribute, and the CSS keys on it: `no-toolbar` (hide the toolbar and frame, draw Ledger rows), `alm-header` (a note's header line), `alm-subgroups` (quiet group labels). There's no documented way to style one embedded view differently from another.
**If it breaks** (an embed shows a toolbar and plain rows): check what the embed element's `alt` attribute now holds (Developer tools), and change the `[alt~="…"]` selectors.

### 3. Bases' internal class names

The rows and headings are styled through Bases' own elements: `.bases-embed`, `.bases-view`, `.bases-list-group`, `.bases-list-item`, `.bases-list-property`, `.bases-group-heading`, `.bases-group-value`, `.bases-toolbar`, `.bases-header`, and the variables `--bases-embed-width`, `--bases-embed-transform`, `--bases-embed-border-width`, `--bases-embed-border-radius`. The theme guidelines warn that class names and nesting change between versions. Bases is new and changing quickly, so this is the most likely thing to break.
**If it breaks**: the views still work and show the same notes; they only look plainer. Open Developer tools on a list, compare its elements with the names above, and update `almanac-ledger.css`.

### 4. Formulas that build HTML (`html()`, `escapeHTML()`)

Documented, but the Almanac leans on them: every row's icon, state word, flag and second line is HTML built by a formula, with classes (`alm-mark`, `alm-k-<kind>`, `alm-s-<state>`, `alm-end`, `alm-sub`, …) that the CSS colours. Anything from a note (names, states) passes through `escapeHTML()`. Needs Obsidian 1.10.3 or later.

### 5. Grouping a view by a formula (`groupBy: property: formula.group`)

The docs only show grouping by a note property. The Trees page (Visit due, Next visit, Dormant) and Leaves → Active ("Loose leaves") group by formulas, and this works in practice. Group order is alphabetical by name (the Trees page's names are chosen for that).
**If it breaks**: group by the property instead (`related` on Leaves, which brings back "None" for Leaves with no Shoot or Tree).

### 6. Shared formulas are copied into every base

Bases can't share formulas between files, so the shared ones (`mark`, `end`, `namesThis`, `stateRank`, …) are repeated in each `.base` file and must be kept identical. Change them everywhere at once (a search and replace across `Bases/`).

## Robustness choices

- **Unresolved links**: `asFile()` is documented only for links that point to a real note, so every lookup checks it first: `if(value.asFile(), value.asFile().path == this.file.path, false)`.
- **The working-day check** uses the ISO weekday number (`format("E")`), not the day's name, which Moment.js translates into the app's language.
- **Missing look class**: the Odd notes view on Shed lists any Tree, Shoot or Leaf without its `alm-<kind>` class (e.g. after changing `type` by hand). Apply its template again to fix it.
- **Property names** are 9 characters or fewer so the phone shows them in full. `cssclasses` (10) is Obsidian's own name and can't be changed; properties are hidden in notes anyway.

## What the adoption scripts rely on (SPEC.md §17)

The adoption scripts write Obsidian's settings files and move notes from outside the app. These are the behaviours they rely on that Obsidian's help doesn't document (or documents only in a changelog), found while building them. Most were observed, not promised: check them after an upgrade if adoption is still to come.

- **Settings files are plain JSON, written whole by the app.** Obsidian rewrites a whole file when one of its settings changes, so an edit made while the app is open can be undone. Hence: Obsidian closed for every `--apply`. Unknown keys in `app.json` and `appearance.json` are expected to survive the app's own rewrites (not documented; not yet seen to fail).
- **`core-plugins.json` has two shapes.** Current vaults hold an object of `id: true/false`; older ones an array of the ids that are on. The scripts keep whichever shape they find and leave `core-plugins-migration.json` alone (a staff member on the forum says the app keeps both files current for older app versions). Whether a change to only one of the two survives is still to verify.
- **`attachmentFolderPath: "./"`** in `app.json` means "the same folder as the current file" (the setting's label in the app; the value is undocumented).
- **A snippet's name in `enabledCssSnippets`** is its file name without `.css` (observed).
- **The templates hotkey's command id** is `templates:insert-template` (as the shipped `hotkeys.json` has it).
- **Property types match regardless of case** in `types.json`: `Related` and `related` are one property to Obsidian, so a clash stops the adoption rather than adding a second entry.
- **Links resolve by name, regardless of case.** Moving a note doesn't break `[[links]]` to it, which is why notes can be filed by kind at all. It's also why the tools treat `kitchen` and `Kitchen` as one name when looking for clashes, and why a link written with a folder path (`[[Inbox/Note]]`) is only reported, not rewritten.
- **Bookmarks are stored by path.** The app updates them when it moves a note itself, but not when a script does, so `adopt-2.2` updates bookmarks to the notes it moves.
- **Hidden folders aren't indexed.** Obsidian ignores folders whose names start with `.`, so the scripts don't count notes in them (`.trash` included).
- **A byte-order mark at the start of a note is stripped** when Obsidian reads it (changelog, 1.1.13). The scripts keep any byte-order mark and CRLF line endings as they found them, and put the front matter after the mark.
- **The config folder can be renamed per device**, and the choice isn't stored in the vault. The scripts stop if they find any `.obsidian*` folder besides `.obsidian`.

Still to verify by hand, before adopting a real vault: whether an external edit to a settings file is reloaded, ignored or overwritten while the app is open (the scripts sidestep it by requiring Obsidian closed); whether "Insert template" lists `Templates/Layouts/`; and which wins when Mod+T is bound to both a new tab and Insert template (the scripts accept the takeover).

## Performance to watch as the vault grows

- Every embedded view scans the whole vault, then filters. A Tree opens about five (its header, Open leaves, Shoots, Related trees and Related); Home one; the Leaves page two. At a few thousand notes this should still be quick. If opening a Tree gets slow, the first candidate is `Header.base` (a whole-vault scan to show one note's own properties).
- Pruning and deleting old Done Leaves (Shed, and the Leaves page's Done list) keeps the vault, and every view, smaller.

## After upgrading Obsidian: a two-minute check

1. Open Home, a Tree and the Leaves page, in Reading view and Live Preview, on the desktop and the phone.
2. Rows are full width with the icon in front and the state word at the right; no toolbars on embedded views; the eyebrow (TREE, VIEW…) sits above the title.
3. Leaves → Active shows quiet group labels and Loose leaves; the Trees page groups Visit due, Next visit, Dormant in that order.
4. Shed → Odd notes is empty (or lists only what you expect).

Anything off: look it up in sections 2, 3 and 5 above first.
