# Almanac 2.2: specification

This is the specification for the Almanac as tagged `2.2`. It says what the Almanac is, what it must do, how each part behaves, and why the main choices were made. It is written so that 2.2 could be rebuilt from this document alone. Where it and the files in `vault/` and `scripts/` disagree, the files are what shipped. Fix whichever one is wrong, and say which in the commit.

Companion documents:
- `README.md` introduces the Almanac.
- `SETUP.md` covers installation and daily use.
- `OBSIDIAN-NOTES.md` records where the build relies on Obsidian behaviour that isn't documented, and what to check after an Obsidian upgrade.

Contents:
1. Purpose
2. Constraints
3. The model
4. Properties
5. States
6. Dates and flags
7. Templates
8. Views
9. Pages
10. A note's layout
11. The look (Ledger)
12. Vault settings
13. Scripts
14. Decisions and why
15. Known limits and open items
16. Acceptance checks

---

## 1. Purpose

The Almanac is an Obsidian vault design that shows where attention goes across the lasting areas of life or work. With it, neglected areas get noticed and over-tended ones get eased back. It deliberately avoids the language and habits of productivity systems.

It has three goals:
1. **A trusted place to capture thoughts.** Getting a thought in costs a title and nothing more.
2. **Balance.** It should be visible when time, attention or energy goes disproportionately to one area while another is neglected.
3. **Less overwhelm.** Above all, the Almanac must not create more work and admin.

It is **not for**:
- hard deadlines and appointments, which belong in a calendar
- admin nudges, especially recurring ones, which belong in a task app

Rule of thumb: anything with a hard deadline goes to the calendar or task app. Something you care about that has no hard deadline goes in the Almanac.

The same design serves a personal Almanac and a work Almanac. Only the Trees differ.

## 2. Constraints

These are requirements. A rebuild that breaks one of them is not the Almanac.

- **Manual first.** Everything works by hand, on desktop and on the phone, with no script or assistant running. Scripts, and any assistant layer added later, are optional extras.
- **Core Obsidian only.** It uses the core Templates and Bases plugins, CSS snippets and settings files. There are no community plugins and nothing custom-built. It must cost nothing in performance or stability.
- **Obsidian 1.10.3 or later**, because formulas return rendered HTML through `html()`.
- **Follow Obsidian's official advice where it exists.** Every departure is recorded in `OBSIDIAN-NOTES.md`.
- **Phone first.** The desktop shows the same layout in the readable line width, not a different design. Touch targets are at least 44 px.
- **Light and dark mode** both work.
- **Short property names.** Every property name the Almanac defines is 9 characters or fewer, so the mobile app shows it in full. `cssclasses` is Obsidian's own name and the one exception.
- **Templates hold no placeholders and no pre-written sections.** People write first and apply a template afterwards. So a template adds only properties and view embeds. Headings are opt-in, through layouts (§7).
- **The model, not a method.** The design defines kinds, links, states and dates. It doesn't prescribe how anyone should use them.
- **Generic content only** in this repository. Nothing personal or work-related, and examples are generic.

## 3. The model

### Kinds

A note's kind says **how it behaves over time**, not where it sits. Each note states its kind in `type`, in lower case.

| Kind | `type` | What it is | Test |
|---|---|---|---|
| **Tree** | `tree` | Something lasting that needs care: an area of life or work, at any size (Health, Holidays, Pensions, a work stream). | Would it still matter if every current piece of work in it finished? |
| **Shoot** | `shoot` | Something that ends: a project, usually feeding one or more Trees. | Does it end? |
| **Leaf** | `leaf` | A single concrete action. A Leaf that needs its own steps and history has outgrown being a Leaf and is a Shoot. | Is it one action? |
| **Reference** | `reference` | Something kept to be found and never tended, such as a recipe or a list. It has no state, no date, and names nothing. | Is it only for keeping? |

- **Seed:** any note with no `type` yet. A Seed isn't a kind: it has no template and no `type`. New notes land in `Seeds/` as Seeds.
- **Loose Leaf:** a Leaf that names nothing (buy cheese). It is deliberately placed nowhere. It isn't a Seed, and it doesn't count towards balance.

Big and small Trees are one kind with the same states. There are no Branches, sub-trees or hierarchy levels.

### Links

There is one link property, `related`, a list of links to other notes.

- **Between Trees it has no direction.** Link once, from either end, and the link shows on both Trees. Trees relate; none is a parent of another.
- **A Shoot or Leaf names the Tree or Shoot it's for**, or nothing. The kinds give the direction: a Leaf that names a Shoot belongs to that Shoot.
- **A Tree shows only what names it directly.** To show a Shoot on two Trees, name both in its `related`. There are no roll-ups through intermediate notes.
- Any note except a Reference may name a Reference. A Reference names nothing.
- Only `related` counts. A mention in a note's body doesn't link anything in the views.

### Rhythms

- **Capture:** create a note with a title, and you're done. It lands in `Seeds/` as a Seed.
- **Sorting:** give a Seed its `type` (by applying a kind template) and its `related`. Nothing else is needed. Filing notes into a folder per kind is a separate, optional chore (§13). The views go by `type`, not by folder.
- **Visit:** look properly at one note, of any kind, when it comes due or at any other time. A Tree Visit means:
  - look over its open Leaves, its Shoots and its related Trees
  - set its health state
  - optionally add a line to its Visit log
  - choose when to look again (`visit_due`)

  A glance doesn't count as a Visit.
- **Visit log:** optional dated lines in a Tree's body, written on a Visit, newest first. For example: `- 2026-12-01 · Thirsty · one hobby getting all the time`. It needs no heading and no layout.
- **Seasonal walk:** a practice done by hand now and then. You look at all the big Trees together (the Trees page, or a Tree of its own that relates to them and carries a `visit_due`) to see where attention is going. It has no page of its own.

## 4. Properties

Property types are set in `.obsidian/types.json`.

| Property | Obsidian type | On | Meaning |
|---|---|---|---|
| `type` | text | every typed note | `tree`, `shoot`, `leaf` or `reference`. Empty or missing means a Seed. |
| `related` | list (multitext) | Tree, Shoot, Leaf | Links to the notes this note is related to or is for (§3). |
| `state` | text | Tree, Shoot, Leaf | One state (§5). |
| `visit_due` | date | Tree, Shoot, Leaf | The one nudge date (§6). Every Tree, Shoot and Leaf carries the property, even when it's empty. |
| `created` | date | Tree, Shoot, Leaf | Stamped by the kind template. |
| `done` | date | Shoot, Leaf (and any note made Done or Pruned) | Stamped by the Done and Pruned state templates. |
| `cssclasses` | Obsidian's own | Tree, Shoot, Leaf, views pages | The **look class**: `alm-tree`, `alm-shoot`, `alm-leaf`, `alm-view` or `alm-home`. Set by templates and the migration, never typed by hand. |

Properties are hidden in notes and edited in the side panel. Renaming a property is done only by a migration script, never by hand.

## 5. States

Every Tree, Shoot and Leaf has one `state`, in title case. States are judgements. They are never inferred from activity.

| State | Tree | Shoot | Leaf | Meaning |
|---|---|---|---|---|
| Healthy | ✓ | | | Getting roughly the attention it needs. Set only on a Visit. New Trees start here. |
| Thirsty | ✓ | | | Getting less attention than it needs. |
| Drowning | ✓ | | | Getting more attention than is good for it or for the other Trees. |
| Active | | ✓ | ✓ | Being worked on. New Shoots and Leaves start here. |
| Waiting | | ✓ | ✓ | The next move is someone else's: you've done your bit, or it's blocked. It is short-term and still in flight, so it shows with Active. Its `visit_due` is when to chase. |
| Done | | ✓ | ✓ | Finished. Stamps `done`. Old Done Leaves are deleted, not kept forever. |
| Dormant | ✓ | ✓ | ✓ | Resting on purpose: an agreement with yourself not to do it for now, for a while or for good. Its `visit_due`, if set, is when to wake it. |
| Pruned | ✓ | ✓ | ✓ | No longer needed and deliberately let go. This is the soft delete, for things not done (never for Done ones). Stamps `done`. Pruned notes are deleted for good later. |

- Trees take the **health** group, and Shoots and Leaves take the **work** group. Every kind can be Dormant or Pruned. A Reference has no state.
- Attention is water: Thirsty and Drowning are opposite ends of one scale.
- **Nothing restricts which state goes on which note.** Any state template can be applied to any note. The **Odd notes** view (§8) lists every combination that doesn't fit, so nobody has to remember the rules.

## 6. Dates and flags

- **`visit_due` is the one date.** It is a promise to look, not a deadline. It is set only where a nudge is wanted:
  - a Tree's next Visit
  - when to wake a Dormant note
  - when to chase a Waiting one

  A hard deadline worth noting on a Shoot is written in the Shoot's body, and also belongs in the calendar or task app.
- `created` and `done` are automatic stamps, not nudges.
- **Visit due** (the flag) is true when `visit_due` is set, is today or earlier, and the state is neither Done nor Pruned. Dormant notes still come due, which is how they wake.
  - The flag never changes the state. It is shown next to the state.
  - It puts the note under **Due a visit** on Home.
  - It is cleared by visiting the note and choosing a new date, or no date.
- "Visit due" is the single word for this on every kind. There is no separate wording for Shoots and Leaves.

## 7. Templates

Templates live in `Templates/` (date format `YYYY-MM-DD`; Ctrl+T inserts a template). Each one adds only front matter and view embeds, and lands wherever the cursor is.

### Kind templates

| Template | Front matter | Body |
|---|---|---|
| **Tree** | `type: tree`, `related:` (empty), `state: Healthy`, `visit_due:` (empty), `created: {{date}}`, `cssclasses: [alm-tree]` | Header embed; `## Open leaves` + `Leaves.base#On this Tree`; `## Shoots` + `Shoots.base#On this Tree`; `## Related trees` + `Trees.base#Related Trees` |
| **Shoot** | `type: shoot`, `related:`, `state: Active`, `visit_due:`, `created: {{date}}`, `done:` (empty), `cssclasses: [alm-shoot]` | Header embed; `## Leaves` + `Leaves.base#On this Shoot`; `## Related` + `Related.base#Named here` |
| **Leaf** | `type: leaf`, `related:`, `state: Active`, `visit_due:`, `created: {{date}}`, `done:`, `cssclasses: [alm-leaf]` | Header embed; `## Related` + `Related.base#Named here` |
| **Reference** | `type: reference` | nothing |

- The header embed is `![[Header.base#Header|no-toolbar alm-header]]`.
- Every other embed is written `![[<Base>.base#<View>|no-toolbar]]`.

### State templates

There is one template per state: Healthy, Thirsty, Drowning, Active, Waiting, Done, Dormant, Pruned. Each sets `state`. **Done** and **Pruned** also set `done: {{date}}`.

### Layouts (opt-in)

Layouts are in `Templates/Layouts/` and are inserted by hand into a note that wants headings. They are suggestions: you delete what you don't need.
- **Layout - Tree:** North Stars (with a comment: "The direction this area of life is growing in. Not goals with an end: those are Shoots."), Goals, Pain points, Questions, Notes, Links.
- **Layout - Shoot:** Goals, Questions, Links.
- **Layout - Leaf:** Links.

## 8. Views

Every view is a Bases **List** view in a `.base` file under `Bases/`.

Every base filters to:
- markdown files (`file.ext == "md"`)
- outside `Templates/` and `Views/`

Each base's first displayed property after the name is the `mark` formula. That is what the CSS uses to draw a row (§11).

### Shared formulas

Bases can't share formulas between files, so each base repeats the same set. They must be kept identical across files.

| Formula | Meaning |
|---|---|
| `kclass`, `sclass` | Lower-cased `type` and `state` for CSS classes; `none` if empty. |
| `namesThis` | This row's `related` contains a link that resolves to the note the view is embedded in. Each link is checked with `asFile()` first, so unresolved links are ignored. |
| `due` | The Visit due flag (§6). |
| `mark` | `<span class="alm-mark alm-k-<kind> alm-s-<state>">`: the icon. |
| `flagText` / `flag` | `<span class="alm-flag">Visit due</span>` when due, otherwise empty. |
| `wordText` / `stateword` | `<span class="alm-word alm-s-<state>">State</span>`, or "No state". |
| `finText` | "Done 3 Nov" or "Pruned 3 Nov" for a Done or Pruned note with a `done` date. |
| `end` | The right-hand end of a row: the flag, then the state word for Trees, Shoots and anything Waiting, or `finText` for other Leaves. An open Active Leaf shows no word, because its icon carries the state. |
| `when` | `done` as "3 Nov". |
| `lookText` | "visit due 9 Dec" when `visit_due` is set. |
| `forText` | The names of the notes in `related`, comma-separated, HTML-escaped. |
| `typeRank` | Tree 0, Shoot 1, anything else 2. |
| `stateRank` | Active 0, Waiting 1, Dormant 2, Done 3, anything else 4. |

Some bases add their own formulas:
- `namedHere` (Trees, Related): the embedding note's own `related` names this row.
- `inFlight` (Leaves, Shoots): Done 0, Waiting 1, otherwise 2.
- `sub`, `subFor`, `subTree`: a muted second line. It is built from `forText` (or "loose" when `related` is empty) and/or `lookText`, joined with " · ".
- `since` (Leaves): the last working day. On a Monday that is today minus 3 days; on any other day, today minus 1 day. It uses the ISO weekday number, not the day's name.
- `group`: Trees uses Visit due, Dormant or Next visit; Leaves uses the `related` value, or "Loose leaves" when it's empty.

### The views

| Base#View | Notes included | Shows | Order |
|---|---|---|---|
| `Trees#Related Trees` | Trees, not Pruned, not this note, where `namesThis` **or** `namedHere` | mark, name, end | name |
| `Trees#All Trees` | Trees, not Pruned | mark, name, end, sub (visit due) | grouped by `group`, descending, so: **Visit due**, **Next visit**, **Dormant**; then `visit_due` ascending |
| `Shoots#On this Tree` | Shoots where `namesThis`, not Done or Pruned | mark, name, end, sub | `stateRank`, `visit_due`, name |
| `Shoots#Active Shoots` | Shoots Active or Waiting | mark, name, end, subFor | Waiting before Active, then `visit_due`, then name |
| `Shoots#Dormant Shoots` | Shoots Dormant | mark, name, end, subFor | `visit_due` |
| `Shoots#Finished` | Shoots Done | mark, name, when, subTree | `done` newest first |
| `Leaves#On this Shoot` | Leaves where `namesThis`, any state | mark, name, end | `created` oldest first (the Shoot's whole history) |
| `Leaves#On this Tree` | Leaves where `namesThis`, Active, Waiting or Dormant | mark, name, end | `stateRank`, name |
| `Leaves#Active` | Leaves Active or Waiting, plus Leaves Done on or after `since` | mark, name, end | grouped by `group` (each Shoot or Tree; **Loose leaves** for none); within a group Done first (by `done`), then Waiting, then Active |
| `Leaves#Dormant Leaves` | Leaves Dormant | mark, name, end, subFor | `visit_due` |
| `Leaves#Finished` | Leaves Done with `done` before `since`, or with no `done` | mark, name, end, subTree | `done` newest first |
| `Due#Due a visit` | Trees, Shoots, Leaves where `due` | mark, name, end | Trees, then Shoots, then Leaves; then `visit_due` |
| `Seeds#Seeds` | notes with no `type` | mark (a muted dot), name, captured date (`file.ctime`) | newest first |
| `Odd#Odd notes` | typed notes with a problem (below) | mark, name, the problem | name |
| `Pruned#Pruned` | any note Pruned | mark, name, when, sub (what it's for) | Trees, Shoots, Leaves; then `done` newest first |
| `Related#Named here` | Trees, Shoots, Leaves, References named in this note's `related`, not this note | mark, name, end | Trees, Shoots, then the rest; then name |
| `Header#Header` | this note only | mark, state word, flag, facts | n/a |

**Odd notes** shows the first problem that applies, checked in this order:
1. Unknown type
2. Reference with a state
3. No state
4. Unknown state
5. Tree in a work state
6. Health state on a shoot or leaf
7. No look class: apply its template again

Rule 7 applies to a Tree, Shoot or Leaf whose `cssclasses` lacks `alm-<type>`. Seeds aren't Odd: they have their own list.

**Header facts:**
- On a Tree: "visit due 9 Dec · in 3 days", or "· today". The line is bold when the date has passed, and hidden when no date is set.
- On a Shoot or Leaf: "created …" ("not set" if empty), then "visit due …" if set (bold when passed), then "done …" or "pruned …" if stamped.

No view uses `file.backlinks`, because it's slow. Every link is found through each note's own `related`.

## 9. Pages

The views pages live in `Views/`. Each carries a look class and is bookmarked, in this order: Home, Trees, Shoots, Leaves, Dormant, Shed. Home comes first because core Obsidian can't open a page at startup, so the bookmark is the way in.

| Page | Look class | Content, in order |
|---|---|---|
| **Home** | `alm-home` | `## Views`: an `[!alm-home]` callout listing the other five pages, each with a one-line description in italics. `## Due a visit`: `Due#Due a visit`. No footer. |
| **Trees** | `alm-view` | `Trees#All Trees` (its group headings act as the sections) |
| **Shoots** | `alm-view` | `## Active`: `Shoots#Active Shoots`; `## Done`: `Shoots#Finished` |
| **Leaves** | `alm-view` | `## Active`: `Leaves#Active`, embedded `|no-toolbar alm-subgroups` (quiet group labels); `## Done`: `Leaves#Finished`, to clear out by deleting |
| **Dormant** | `alm-view` | `## Shoots`: `Shoots#Dormant Shoots`; `## Leaves`: `Leaves#Dormant Leaves`. Dormant Trees are on the Trees page. |
| **Shed** | `alm-view` | One intro line ("Housekeeping: sort the Seeds, fix odd notes, delete for good what's been pruned."); `## Seeds`; `## Odd notes`; `## Pruned` |

Home's descriptions:
- Trees: "Every Tree, Visit due first."
- Shoots: "Active and Waiting Shoots, then Done."
- Leaves: "Open or recently done Leaves, by Shoot or Tree; then Done."
- Dormant: "Shoots and Leaves resting on purpose."
- Shed: "Housekeeping: Seeds to sort, odd notes, what's been pruned."

**The Views footer.** Every page except Home ends with a `> [!alm-views] Views` callout listing all six pages in bookmark order. Each is a link, except the current page, which is written in bold instead. Because it's a callout, it's plain markdown and easy to edit.

The Leaves page's Active section doubles as standup preparation at work: what was done since the last working day, what's waiting, and what's active, grouped by Shoot or Tree.

## 10. A note's layout

Every Tree, Shoot and Leaf reads in the same order:
1. kind
2. title
3. state and flags
4. dates
5. your writing
6. what grows here
7. Related

| Note | Sections after the header |
|---|---|
| Tree | **Open leaves** (its own Leaves: Active, Waiting, Dormant) · **Shoots** (its own Shoots, hiding Done and Pruned) · **Related trees** (both ways) |
| Shoot | **Leaves** (every Leaf it has had, any state, oldest first; finished ones say "Done 3 Nov") · **Related** (what it names) |
| Leaf | **Related** (what it names) |

- The **eyebrow** is TREE, SHOOT or LEAF (VIEW on views pages, ALMANAC on Home). It is drawn above the inline title from the look class.
- The **header** is the `Header` view of the note itself, drawn as one line: icon, state word, flag, then the facts underneath. The note's name is hidden, because the title already shows it.
- Notes open in Reading view by default.
- If a template is applied after the note was written, its header and sections land below the writing. That is acceptable: the header line can be moved by hand.

## 11. The look (Ledger)

The look comes from two CSS snippets: `almanac-ledger.css`, plus exactly one icon snippet.

### Rules

1. **Colour only ever means state.** It appears on the kind icon and the state word, never on a card, fill or background.
2. **Every kind has one icon everywhere**, drawn in its state colour:
   - a tree for a Tree
   - a sprout for a Shoot
   - a leaf for a Leaf: outlined while open (Active, Waiting, Dormant), solid when Done or Pruned
   - a small muted dot for a Seed or Reference
3. **Flags are a clock icon and a bold word in the text colour.** No box, no pill, no extra colour.
4. **Lists are rows on hairlines** under section headings with a dark rule. There are no cards anywhere.
5. **Nothing looks editable.** Properties are hidden, and embedded views have no toolbar, view name, count, frame or edit button.
6. **One sans-serif typeface** (the theme's). No monospace. Dates and numbers use tabular figures.

### Tokens

Tokens are set once per theme on `body.theme-light` and `body.theme-dark`. These are the only hex values in the Almanac's CSS. Text, muted and line colours come from the theme (`--text-normal`, `--text-muted`, `--background-modifier-border`).

| Token | Light | Dark |
|---|---|---|
| `--alm-healthy` | #1E6A3A | #6FCF97 |
| `--alm-thirsty` | #8A4600 | #F0B35A |
| `--alm-drowning` | #1C4699 | #8DB0F5 |
| `--alm-dormant` | #575B55 | #A3A7A0 |
| `--alm-active` | #0B6660 | #5FD0C6 |
| `--alm-waiting` | #9A2F5E | #EE8FB8 |
| `--alm-done` | #5A3E8C | #C3A8F0 |
| `--alm-pruned` | #6B6E69 | #8E918B |

A class `alm-s-<state>` sets `--alm-c` to that state's colour. A missing or unknown state falls back to the muted colour and still shows.

### Type

| Size / weight | Used for |
|---|---|
| 34 / 700, tight | Inline title |
| 16 / 600 | State word in a note's header |
| 15 / 600 | Row names for Trees and Shoots |
| 15 / 400 | Row names for Leaves and everything else; muted for Done and Pruned Leaves |
| 13 / 700 | Section headings (every `##` on an Almanac page), and group headings |
| 13 / 600 | State word at the end of a row |
| 12 / 700 | Flag word, with a 13 px clock |
| 12 / 400, tabular | Dates, second lines, facts |
| 11 / 600, caps, +0.1em letter-spacing | Eyebrow; quiet group labels (`alm-subgroups`, 0.08em, muted, no rule) |

### Rows

- One pattern everywhere: `[icon] Name ……… [flag] [state word or date]`, with an optional muted second line.
- Minimum height 48 px, with a hairline below. The name takes the free space; the end cell is pushed to the right.
- Empty cells are hidden.
- The icon is moved in front of the name with CSS `order`, because Bases always puts the name first.
- Rows are styled only inside embeds whose alt text contains `no-toolbar`. Embedded views stay inside the text column.
- On the phone, a 20 px inset lines the rows up with the headings.

### Pages and callouts

- An Almanac page is recognised by its look class in `cssclasses` (§4).
- The Views footer draws its links as outlined chips: 44 px tall, fully rounded, 14/500. The current page has a dark outline at 700. Chips wrap.
- Home's list draws rows 48 px tall: the name, the description underneath in muted 12 px, and a chevron.

### Icons

- Each icon is an SVG data URI used as a CSS **mask**, painted with `background-color: var(--alm-c)`. One shape therefore serves every state and both themes.
- An icon snippet defines `--alm-icon-tree`, `--alm-icon-shoot`, `--alm-icon-leaf-open` and `--alm-icon-leaf-solid` on `body`.
- Four sets ship:
  - **Plants** (`almanac-icons-plants.css`, the default): tree, sprout, leaf
  - **Shapes**: circle, rounded square, ring
  - **Firs**: fir, seedling, drop
  - **Monograms**: T, S, L
- Exactly one is turned on. Switching snippets changes every icon and nothing else.

### Other snippets

`hide-bases.css` and `hide-templates.css` hide those folders in the file explorer.

## 12. Vault settings

The `vault/` folder is a ready-to-open vault:
- **Folders:** `Seeds/`, `Trees/`, `Shoots/`, `Leaves/`, `Reference/`, `Templates/` (with `Layouts/`), `Bases/` and `Views/`.
- **`app.json`:** new notes go to `Seeds/`; properties are hidden in documents; links update on rename; notes open in Reading view (`defaultViewMode: preview`).
- **`core-plugins.json`:** Templates and Bases are on, along with the usual core plugins. Daily notes and Sync are off.
- **`templates.json`:** the folder is `Templates` and the date format is `YYYY-MM-DD`.
- **`hotkeys.json`:** Ctrl/Cmd+T inserts a template.
- **`types.json`:** as in §4.
- **`bookmarks.json`:** the six views pages, in order (§9).
- **`appearance.json`:** `hide-templates`, `hide-bases`, `almanac-ledger` and `almanac-icons-plants` are turned on.

Capture on the phone uses Obsidian's Lock Screen widget, "Create new note", which honours the new-note folder.

## 13. Scripts

Each script comes in two versions: `.sh` for macOS (bash) and `.ps1` for Windows PowerShell 5.1. The two versions follow the same rules. Every script shares these behaviours:
- **Dry run by default.** It changes nothing without `--apply` / `-Apply`.
- **It refuses to run** on a folder with no `.obsidian/` inside.
- **It never deletes or overwrites a note.** The migration does replace or remove the Almanac's own Templates, Bases and `Views/` pages; the backup or the untouched source vault keeps the old ones.
- **It logs** what it did to `<vault>/.almanac/logs/`.
- **It tolerates** a UTF-8 byte-order mark and CRLF line endings.
- **It compares values case-sensitively.**

### `sort-notes`

`sort-notes` files each typed note into its kind's folder:

| `type` | Folder |
|---|---|
| `tree` | `Trees/` |
| `shoot` | `Shoots/` |
| `leaf` | `Leaves/` |
| `reference` | `Reference/` |

- It reads `type` from the front matter only.
- It skips `.obsidian`, `.trash`, `.almanac`, `.git`, `Templates`, `Bases` and `Views`.
- It leaves Seeds and unknown types where they are.
- If a note of the same name is already in the target folder, it leaves the note where it is and reports the clash.
- Moving notes is safe because Obsidian resolves `[[links]]` by name.

It is optional: nothing breaks if it never runs. It's best run when no other device is editing the vault.

### `migrate-2.1-to-2.2`

This script moves a v2.1 vault, or an earlier 2.2 build, onto 2.2.

**Rules for this and any future migration tool:**
- **Two modes.**
  - **Into a new vault:** the destination must not exist yet. The script copies the source there and migrates only the copy.
  - **In place:** the script asks for `y`, then copies the whole vault to `<vault>-backup-v2.1-<date-time>` next to it, then migrates.
- **Note bodies are never changed** except for embed lines and the headings that go with them. Values that are retired are written at the end of the note ("Migrated from v2.1: …"), so nothing is lost.
- **Never overwrites a property.** If a note already has both the old and the new property name, the old one is left in place and logged.
- **Every Tree, Shoot and Leaf ends up with `visit_due`** (empty if unknown) **and its look class.** When the look class is added, other classes are kept, and an `alm-` class belonging to another kind is removed.
- **Anything it doesn't recognise is left alone**, and turns up under Odd notes.
- **Reruns are safe.** A second run on a migrated vault finds nothing to change in notes. It does reinstall the Templates, Bases and `Views/` pages, which overwrites local edits to them; the backup holds the old versions.
- **Moves between versions always go through a migration tool, never by hand.**

**Mapping from v2.1:**

| v2.1 | 2.2 |
|---|---|
| Seed (type) | no type (in `Seeds/`) |
| Task | Leaf; `shoot` → `related` |
| Shoot | Shoot; `branch` → `related` |
| Branch | Tree; `tree` → `related` |
| `parents` (early 2.2) | `related` |
| Blocked | Waiting |
| Overwatered | Drowning |
| `next_visit_on`, `created_on`, `finished_on` / `finished` | `visit_due`, `created`, `done` |
| `due_on`, `visited_on`, `interval_days` | retired; value written into the body |
| `## Tree Remarks` | `## Visit log` |

It brings note structure up to the Ledger:
- puts the Header embed under the title
- reorders a Tree's sections to Open leaves, Shoots, Related trees
- heads a Shoot's Leaves embed `## Leaves`
- adds a `## Related` section to Shoots and Leaves

It swaps old view embeds for new ones, keeping any `|suffix`:
- `Leaves.base#Standup`, `#Open` and `#In flight` → `#Active`
- `Inbox.base#Inbox` → `Seeds.base#Seeds`
- `Due.base#Due a look` → `#Due a visit`
- v2.1 `Tasks.base` views → their Leaves equivalents
- v2.1 Pruned views → `Pruned.base#Pruned`

It installs the 2.2 vault files:
- installs the 2.2 Templates, Bases and Views
- removes templates, pages, bases and layouts that no longer exist: the v2.1 Seed, Task, Branch and Blocked templates, `Tasks.base` and `Branches.base`; the Tending, Standup and Pruned pages; `Inbox.base`; and the Big Tree and Small Tree layouts
- renames `Views/Parked` to `Views/Dormant`
- updates bookmarks, with Home first and Shed added
- turns on the Ledger and Plants snippets
- sets new notes to go to `Seeds/`
- moves untyped notes from an old `Inbox/` to `Seeds/`
- runs the sorting step

It doesn't change the Reading-view setting in an existing vault.

## 14. Decisions and why

- **Kinds by behaviour, not position (Tree, Shoot, Leaf, Reference).** In v2.1, a fixed hierarchy (Tree → Branch → Shoot → Task) cost three notes and hand-linking per idea. It also couldn't express that many things belong to more than one area, and it forced one shape on every area of life. Asking "does this end?" settles the kind without a judgement about depth.
- **Trees relate, with no hierarchy.** Recursive Trees with a parent link were tried. Adding a cross-cutting Tree made its parents list it as their child, which wasn't true either way round. What people actually valued was seeing related Trees on a Visit. That meant giving up "everything under X" browsing.
- **One link property.** Two properties ("part of" and "related") would demand a judgement call on every link: the kind of choice that made Tree versus Branch tiring.
- **Seeds are untyped notes, not a kind.** Capture costs nothing, and sorting is a single act: give the note a type.
- **One state, two groups, nothing restricted.**
  - One identical state set made no sense for every kind.
  - Two state properties would split Trees that are really one kind.
  - Restricting values would need a plugin.
  - So any state is allowed, and the Odd notes view flags misfits.
- **Waiting, separate from Dormant.** Dormant means resting on purpose, medium to long term. "Back next Tuesday" mixed with "maybe never" would grate. Waiting is short-term and in flight, so it shows with Active work. Blocked (v2.1) and Uneven (a Tree going both ways) were dropped; a Visit log line can say which parts are thirsty.
- **One date, as a nudge, not a deadline.** Deadlines belong in the calendar. One date also keeps every view simple. `visit_due` is reused to mean "wake" for Dormant notes and "chase" for Waiting ones.
- **No Tending page.** Home shows what's due a visit. The Leaves page's Active list serves as standup. A calm set of pages replaced the dashboard.
- **Pruned as a soft delete, with its own list on Shed.** This lets you review what's queued for deletion before deleting for good.
- **Templates without placeholders.** People write first. Placeholders and pre-written sections got in the way and created admin.
- **Views by `type`, folders optional.** Nothing depends on the sorting script, so the Almanac stays fully usable by hand on the phone.
- **The Ledger look.** It replaced cards and coloured badges, which felt busy. Rows on hairlines with colour only for state are calmer, and work the same on the phone and the desktop.
- **Styling through `cssclasses`.** This is Obsidian's recommended per-note hook. An earlier build inferred the page from its content with `:has()`, which avoided the property but cost performance across the whole page. The look class is set by templates, and Odd notes catches a missing one.
- **Short property names.** The mobile app cuts off long names.

## 15. Known limits and open items

- **Balance across related Trees** can't be rolled up in core Bases. It is left to the Seasonal walk by hand, or to a future assistant layer.
- **Dormant on the kind pages:** whether to fold Dormant sections into the Shoots and Leaves pages, which would make the Dormant page unnecessary. Undecided. The Dormant page stays as it is.
- **Not built:**
  - "Also on …" (sibling notes that share a `related`), because a `containsAny` on links is unproven
  - section counts
  - a closing summary line from `sort-notes`
- **Fragile points**, listed in `OBSIDIAN-NOTES.md`: Bases' internal class names, embed alt words, grouping by a formula, and the remaining row-level `:has()`.
- **Performance:** every embedded view scans the vault and then filters, and a Tree opens about five views. If opening a Tree gets slow as the vault grows, look at `Header.base` first. Deleting Pruned notes and old Done Leaves keeps every view smaller.
- **Reducing overwhelm** (goal 3) needs more thought beyond "don't add admin". Dormant is the strongest mechanism so far.

## 16. Acceptance checks

A build meets this spec when:
- it passes the first check in `SETUP.md` §4
- it passes the after-upgrade check in `OBSIDIAN-NOTES.md`
- in light and dark mode, on phone and desktop, all of the following hold:
  - Every Tree, Shoot and Leaf state shows the right icon and colour. An unknown state shows in grey and appears under Odd notes.
  - "Visit due" shows only on notes whose `visit_due` is today or earlier and that aren't Done or Pruned.
  - Related trees shows both ways and never shows the Tree itself.
  - A body mention without `related` doesn't link anything.
  - Each views page has the footer with its own name in bold. Home has none.
  - There is no monospace anywhere, and dates line up.
  - Switching icon snippets changes every icon and nothing else.
  - Both scripts' dry runs change nothing. A rerun of the migration on a migrated vault finds nothing to change in notes.
