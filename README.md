# Almanac

Obsidian templates for the Almanac: tending life and work for balance, not productivity.

A hand-run Obsidian system for noticing where attention goes across the lasting areas of life and work. It holds the areas of life you care about, the projects and actions that feed them, and nudges you to look in on each of them from time to time, so your choices about where time and attention go are more conscious. It is a manual system first: everything works by hand, on desktop and phone. Core Obsidian only: Templates and Bases, no community plugins.

**This branch (`prototype-2.2`) is the v2.2 prototype**: a trial of a simpler shape, not yet a release. `main` is still v2.1.

- `vault/`: a ready-to-open vault (settings included). Templates, views and the views pages.
- `scripts/`: `sort-notes` files notes into folders by kind; `migrate-2.1-to-2.2` moves a v2.1 vault onto this prototype. Each comes as `.sh` (Mac) and `.ps1` (Windows).
- `SETUP.md`: opening the vault, daily use, and migrating a v2.1 vault.

**This repo holds templates, views, scripts and documentation only. Nothing personal or work-related, ever; examples are generic.**

Versions are git tags: `2.0` (first prototype), `2.1` (from its feedback), `2.2` (after the retro, once this prototype passes).

## Words (v2.2 prototype)

| Kind | What it is | Example |
| --- | --- | --- |
| **Tree** | Something that lasts and needs care: an area of life, at any size. Trees link to other Trees. | Family, Holidays, Pensions, a work stream |
| **Shoot** | Something that ends: a project. | Plan a summer holiday |
| **Leaf** | A single action. Leaves feed Shoots; Shoots feed Trees. | Book the ferry |
| **Reference** | Kept to be found, never tended. | A recipe |

The question when sorting a note: does it last (Tree), does it end (Shoot), is it one action (Leaf), or is it just for keeping (Reference)?

- **Related**: notes link in `related`. **Trees link to other Trees, with no hierarchy**: Self-care related to Health and Hobbies, Holidays related to Family and Leisure. Link once, from either end; the link shows on both Trees. A Shoot or Leaf names the Tree or Shoot it's for, or nothing (a Loose Leaf): the kind of note gives the direction.
- **Inbox**: any note with no `type`. New notes land in `Inbox/`. Sorting a note = giving it a type (and `related`). `sort-notes` then files it into its folder; until it runs, nothing breaks, because the views go by `type`.
- **Visit**: looking properly at one note, of any kind. **Tending**: going through the views and deciding what to Visit and what to do.
- **`visit_due`**: the one date. On a Tree, when a Visit is due; on a Dormant Shoot or Leaf, when to wake it. A passed date shows the note in "Due a look"; it never changes the state.
- **Visit log**: optional dated lines on a Tree (in the Big Tree layout), written on a Visit, newest first.
- **What a Tree shows**: its own open Leaves, its own Shoots (not Done or Pruned) and its Related Trees (linked from either end). A Shoot shows its whole history of Leaves, then what its `related` names; a Leaf shows what its `related` names. To show a Shoot on another Tree as well, name both in its `related`.

### The look (Ledger)

Every note and views page reads the same way, top to bottom: kind, title, state and flags, dates, your writing, what grows here, Related. Lists are rows on hairlines under small headed sections; no cards.

- **Colour only means state**, on the kind's icon and the state word: a tree for a Tree, a sprout for a Shoot, a leaf for a Leaf (outlined while open, solid when Done or Pruned).
- **Flags** are a clock and a bold word: "Visit due" on a Tree past its `visit_due`, "Due a look" on a Shoot or Leaf past it.
- **Home** (`Views/Home`, first bookmark) shows what needs a look and links to every page; every other views page ends with the **Views** footer.
- Drawn by two CSS snippets: `almanac-ledger` (the look) and one icon set: `almanac-icons-plants` (default), `-shapes`, `-firs` or `-monograms`. Turn on exactly one icon set.

**Names on trial** (may change at v2.2): Leaf (was Task), Drowning (was Overwatered), `related` (was `parents`; Trees no longer form a hierarchy).

**Property names are kept short** (9 characters or fewer) so the mobile app doesn't cut them off: `type`, `state`, `related`, `visit_due`, `created`, `done`. Renames are done by the migration script, never by hand.

### States

| State | Tree | Shoot | Leaf | Means |
| --- | --- | --- | --- | --- |
| Healthy | yes | | | getting the right attention (set on a Visit) |
| Thirsty | yes | | | getting too little |
| Drowning | yes | | | getting too much (on trial; was Overwatered) |
| Active | | yes | yes | being worked on; new Shoots and Leaves start here |
| Done | | yes | yes | finished (stamps `done`) |
| Dormant | yes | yes | yes | resting on purpose, maybe with a date to wake |
| Pruned | yes | yes | yes | let go: a soft delete (stamps `done`) |

Any state template can be put on any note. The **Odd notes** view at the bottom of Tending lists anything that doesn't fit (a Tree that's Done, a Leaf that's Thirsty, a note with no state, an unknown type), so you don't have to remember the rules. Reference has no state.
