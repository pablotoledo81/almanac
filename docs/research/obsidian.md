# Obsidian: where the Almanac follows its advice, where it doesn't, and why

Read this before upgrading Obsidian, or when something looks wrong after an update. It records every place the Almanac relies on something Obsidian doesn't document, or departs from Obsidian's published advice, so the reasons don't have to be rediscovered.

Checked against (December 2026):
- Bases help: [syntax](https://obsidian.md/help/bases/syntax), [functions](https://obsidian.md/help/bases/functions), [create a base](https://obsidian.md/help/bases/create-base)
- [Properties](https://obsidian.md/help/properties) (`cssclasses`) and [Templates](https://obsidian.md/help/plugins/templates)
- [Obsidian 1.16.2 release notes](https://obsidian.md/changelog/2026-12-22-desktop-v1.16.2/)
- [Theme guidelines](https://docs.obsidian.md/Themes/App+themes/Theme+guidelines) and the [theme checklist](https://docs.obsidian.md/oo/theme)

Minimum Obsidian version: **1.16**, for the default template. (Formulas that return HTML from `html()` need 1.10.3.)

## What 1.16 makes possible

- **A default template for new notes** (Settings → Files and links). The Almanac's is Seed, so the header, Description and Related are there before you write. There's one per vault, so it can't offer a choice of kinds.
- **It covers** the New note button, the file explorer, Canvas, and links to notes that don't exist yet. The New note widget uses it too, though the release notes don't say so. The quick switcher hasn't been tried.
- **It doesn't cover** Quick capture or the share sheet. Those can have templates of their own, but would need a second copy of Seed kept in step.
- **Insert template has to be used in editing view.** The command palette no longer offers it in Reading view, where the inserted text was lost.
- **A template inserted at the very start of a note** now goes below the properties and above your text. The Almanac doesn't use this: Seed's Related would land above your text too.

## What follows the advice

- **Core plugins only** (Templates, Bases); no community plugins.
- **Per-note styling uses `cssclasses`**, Obsidian's own property for "styling individual notes using CSS snippets". Every note made from the Seed template carries `alm-note`; views pages carry `alm-view` or `alm-home`. The Seed template sets it, so it's rarely typed by hand. (Before 2026-12-08 the CSS worked out the page from its content with `:has()`; changed for performance, below.)
- **Colours are CSS variables**, set under `body.theme-light` and `body.theme-dark`; hex values appear only in the tokens block of `almanac-ledger.css`.
- **No `!important`**, so your own snippets can still override the Almanac's.
- **No remote assets**: icons are SVG data inside the CSS.
- **Padding, not margins, for vertical space** in anything Live Preview draws (the checklist: the editor measures line heights).
- **No `file.backlinks`** in any view (the Bases docs call it performance heavy). Views find what's linked through each note's own `related`.
- **Property types** are set in `.obsidian/types.json` (dates as dates, `related` as a list).

## Where it departs, and why

### 1. `:has()` (the checklist: "Don't use `:has()` unless absolutely necessary")

Down from 48 to 14 uses (2026-12-08), then 18 with the Related list and the space under the header. None of them looks at a whole page any more. What's left:
- **Inside one row of a list** (`.bases-list-item … :has(…)`): to find which cell holds which formula (the icon, the state word, the muted second line) and to style a row by its kind and state. Bases gives cells no class or attribute of their own, so there's no other hook. Each check looks only inside one row of an embedded Almanac view.
- **The edit button on an embedded view** (`.cm-embed-block:has(.bases-embed[alt~="no-toolbar"])`): only on Almanac pages, only for that block.
- **The space under a note's header** (three rules with `:has(.bases-embed[alt~="alm-header"])`): to bring Description up close to the header, in both views. Nothing else marks the paragraph or block that holds it. In Reading view the browser checks each paragraph and block of the note, but only for the header line inside it.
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

Documented, but the Almanac leans on them: every row's icon, state word, flag and second line is HTML built by a formula, with classes (`alm-mark`, `alm-k-<kind>`, `alm-s-<state>`, `alm-end`, `alm-sub`, …) that the CSS colours. Anything from a note (names, states) passes through `escapeHTML()`.

### 5. Grouping a view by a formula (such as `groupBy: property: formula.leafGroup`)

The docs only show grouping by a note property. The Trees page (Visit due, Next visit, Dormant), the Related list (For, Growth, See also) and the Shoots and Leaves pages (the first note in `related`) group by formulas. It works in practice on the Trees page. Group order is alphabetical by name (the names on the Trees page and in the Related list are chosen for that).

On the Shoots and Leaves pages the formula gives a link (`related[0]`) for most notes, and plain text, "(Loose shoots)" or "(Loose leaves)", for the rest. A link is what lets you tap the label to open the note. The bracket is there to sort the loose notes first. **Neither the mix nor that order has been tried in Obsidian yet.**
**If it breaks**: group by the property instead (`related` on Shoots and Leaves, which brings back "None" for notes that name nothing, and a group for each combination of names). On Related, take the grouping out: the icons still tell the kinds apart.

### 6. Shared formulas are copied into every base

Bases can't share formulas between files, so the shared ones (`mark`, `end`, `namesThis`, `stateRank`, …) are repeated in each `.base` file and must be kept identical. Change them everywhere at once (a search and replace across `Bases/`). A list that needs something different gets a formula with its own name.

### 7. How applying a template merges properties

The docs say a template's properties are merged with the note's, but not which value wins. The Almanac relies on what happens in practice:
- **A value in the template replaces the note's.** The state templates need this, and it's why applying a kind resets `state`.
- **An empty property in the template leaves a filled one alone.** Seen with `visit_due`. Adding Seed to a note that's already sorted relies on it.
- **`cssclasses` is added to, not replaced.** So only Seed sets it, and a kind template never does.

**If it breaks**: check a note's properties after applying Leaf, then Done, to one with `related` and `visit_due` filled in.

### 8. The page around a note's header

The space between the header and Description relies on how Obsidian wraps an embed: a `p` inside a `div` in Reading view, with the next heading in the `div` after it, and a `.cm-embed-block` followed by the heading's line in editing view. So in the Seed template, the header line has to sit straight above `## Description`, with no blank line. The header also has its minimum height taken off. That's safe only there, because it's always one row: Bases uses heights to decide how many rows to draw.
**If it breaks**: the gap under the header grows, and nothing else changes. The rules are in sections 4 and 7 of `almanac-ledger.css`.

## Robustness choices

- **Unresolved links**: `asFile()` is documented only for links that point to a real note, so every lookup checks it first: `if(value.asFile(), value.asFile().path == this.file.path, false)`.
- **The working-day check** uses the ISO weekday number (`format("E")`), not the day's name, which Moment.js translates into the app's language.
- **Seed template not applied**: the Odd notes view on Shed lists any sorted note without `alm-note`, such as one made with Quick capture. It checks the class, not the header itself. `SETUP.md` has the steps to fix one.
- **Property names** are 9 characters or fewer so the phone shows them in full. `cssclasses` (10) is Obsidian's own name and can't be changed; properties are hidden in notes anyway.

## What core Obsidian can't do

Limits that shaped the design, found while building it:

- **No dropdown property.** Any value can go in `state`, hence the Odd notes view.
- **No choosing a kind as you make a note**, on every device. There's one default template, so a kind is a second step. And no naming a note from its content.
- **No moving a note automatically** when its properties change.
- **No roll-ups of any depth in Bases.** A formula can read a linked note's properties, but only a fixed number of links away.
- **No setting to hide a view's toolbar**, or to lock a view against edits. CSS hides the toolbar.
- **Long property names are cut off on the phone.** 9 characters show in full.
- **Titles can't hold** `: / \ ? * " < > |`, so URLs go in the body.

Opening a page at startup used to be on this list, which is why Home is the first bookmark. Obsidian now has a setting for it (Default file to open), which the Almanac doesn't use.

## What `sort-notes` relies on

Links resolve by note name, regardless of case, so moving a note doesn't break `[[links]]` to it. Names must stay unique. A link written with a folder path (`[[Seeds/Note]]`) can break.

## Performance to watch as the vault grows

- Every embedded view scans the whole vault, then filters. A note opens two (its header and Related); Home one; the Shoots, Leaves and Shed pages three each. At a few thousand notes this should still be quick. If opening a note gets slow, the first candidate is `Header.base` (a whole-vault scan to show one note's own properties).
- Pruning and deleting old Done Leaves (Shed, and the Leaves page's Done list) keeps the vault, and every view, smaller.

## After upgrading Obsidian: a two-minute check

1. Make a new note: it opens with a header, Description and Related. Then open Home, a Tree, and the Shoots and Leaves pages, in Reading view and Live Preview, on the desktop and the phone.
2. Rows are full width with the icon in front and the state word at the right; no toolbars on embedded views; the eyebrow (VIEW, ALMANAC) sits above a page's title.
3. Every section on the Shoots and Leaves pages shows quiet group labels, with (Loose shoots) or (Loose leaves) first, and tapping a name opens that note; the Trees page groups Visit due, Next visit, Dormant in that order.
4. Shed → Odd notes is empty (or lists only what you expect).

Anything off: look it up in sections 2, 3, 5, 7 and 8 above first.
