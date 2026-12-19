# Almanac

Obsidian templates for the Almanac: caring for life and work for balance, not productivity.

A hand-run Obsidian system for noticing where attention goes across the lasting areas of life and work. It holds the areas of life you care about, the projects and actions that feed them, and nudges you to look in on each of them from time to time, so your choices about where time and attention go are more conscious. It is a manual system first: everything works by hand, on desktop and phone. Core Obsidian only: Templates and Bases, no community plugins.

## Goals

1. **A trusted place to capture thoughts.** Getting a thought in costs a title and nothing more.
2. **Balance.** You can see when time, attention or energy goes disproportionately to one area while another is neglected.
3. **Less overwhelm.** Above all, the Almanac must not create more work and admin. Dormant helps most so far: it's an agreement with yourself not to do something for now. How else the Almanac can reduce overwhelm is still an open question.

It's not for hard deadlines and appointments (use a calendar) or admin nudges (use a task app).

## What's here

**This is v2.2**: a simpler shape than v2.1, proved by a week of hand-run use and locked on 2026-12-08.

- `vault/`: a ready-to-open vault (settings included). Templates, views and the views pages.
- `scripts/`: `sort-notes` files notes into folders by kind; `migrate-2.1-to-2.2` moves a v2.1 vault (or an earlier 2.2 build) onto v2.2. Each comes as `.sh` (Mac) and `.ps1` (Windows).
- `SETUP.md`: opening the vault, daily use, and migrating a v2.1 vault.
- Already have a vault of plain notes? `SETUP.md` section 7 adopts it onto the Almanac (`adopt-2.2`, `merge-2.2`, `check-2.2` in `scripts/`).
- `SPEC.md`: the specification: what v2.2 is, how every part behaves, and why. Enough to rebuild it from.
- `OBSIDIAN-NOTES.md`: where the Almanac follows Obsidian's advice, where it relies on undocumented behaviour, and why. Read it before upgrading Obsidian.

Needs **Obsidian 1.10.3 or later**.

**This repo holds templates, views, scripts and documentation only. Nothing personal or work-related, ever; examples are generic.**

Versions are git tags: `2.0` (first prototype), `2.1` (from its feedback), `2.2` (after the retro and a week of use).

## Words (v2.2)

| Kind | What it is | Example |
| --- | --- | --- |
| **Tree** | Something that lasts and needs care: an area of life, at any size. Trees link to other Trees. | Family, Holidays, Pensions, a work stream |
| **Shoot** | Something that ends: a project. | Plan a summer holiday |
| **Leaf** | A single action. Leaves feed Shoots; Shoots feed Trees. | Book the ferry |
| **Reference** | Kept to be found, never tended. | A recipe |

The question when sorting a note: does it last (Tree), does it end (Shoot), is it one action (Leaf), or is it just for keeping (Reference)?

- **Related**: notes link in `related`. **Trees link to other Trees, with no hierarchy**: Self-care related to Health and Hobbies, Holidays related to Family and Leisure. Link once, from either end; the link shows on both Trees. A Shoot or Leaf names the Tree or Shoot it's for, or nothing (a Loose Leaf): the kind of note gives the direction.
- **Seed**: any note with no `type` yet. New notes land in `Seeds/`. Sorting a Seed = giving it a type (and `related`): it grows into a Tree, Shoot, Leaf or Reference. `sort-notes` then files it into its folder; until it runs, nothing breaks, because the views go by `type`. (Not v2.1's Seed, which was a template of its own.)
- **Visit**: looking properly at one note, of any kind.
- **`visit_due`**: the one date. When to Visit a note: a Tree's next Visit, when to wake a Dormant Shoot or Leaf, or when to chase a Waiting one. It's a promise to look, not a deadline. A passed date shows the note under "Due a visit" on Home; it never changes the state.
- **Seasonal walk**: looking at all your big Trees together, to see where attention is going and what's being neglected. Done by hand: from the Trees page, or from a Tree of its own related to the big Trees, with a `visit_due`.
- **Visit log**: optional: a dated line in a Tree's body, written on a Visit, newest first. No layout or heading needed.
- **What a Tree shows**: its own open Leaves, its own Shoots (not Done or Pruned) and its Related Trees (linked from either end). A Shoot shows its whole history of Leaves, then what its `related` names; a Leaf shows what its `related` names. To show a Shoot on another Tree as well, name both in its `related`.

### The look (Ledger)

Every note and views page reads the same way, top to bottom: kind, title, state and flags, dates, your writing, what grows here, Related. Lists are rows on hairlines under small headed sections; no cards.

- **Colour only means state**, on the kind's icon and the state word: a tree for a Tree, a sprout for a Shoot, a leaf for a Leaf (outlined while open, solid when Done or Pruned).
- **Flags** are a clock and a bold word: "Visit due" on any note past its `visit_due`. The muted line under a row says "visit due 9 Dec".
- **Home** (`Views/Home`, first bookmark) links to every page and shows what's due a visit; every other views page ends with the **Views** footer.
- **Pages**: Trees, Shoots (Active and Waiting, then Done), Leaves (Active: open or recently done, grouped by Shoot or Tree; then Done), Dormant, and **Shed** for housekeeping: Seeds to sort, Odd notes, Pruned.
- Each Tree, Shoot and Leaf carries a **look class** in `cssclasses` (`alm-tree`, `alm-shoot`, `alm-leaf`; views pages `alm-view` or `alm-home`), Obsidian's own hook for styling a note. The templates set it; you never type it. If a note loses it (say you change `type` by hand), Odd notes on Shed says so: apply its template again.
- Drawn by two CSS snippets: `almanac-ledger` (the look) and one icon set: `almanac-icons-plants` (default), `-shapes`, `-firs` or `-monograms`. Turn on exactly one icon set.

**Names** (locked 2026-12-08): Tree, Shoot, Leaf (was Task), Seed (a note with no type yet); water as the metaphor for care; Drowning (was Overwatered); `related` (was `parents`; Trees no longer form a hierarchy). "Tending" is no longer a term.

**Property names are kept short** (9 characters or fewer) so the mobile app doesn't cut them off: `type`, `state`, `related`, `visit_due`, `created`, `done`. (`cssclasses` is Obsidian's own name, so it's the one exception; properties are hidden in notes anyway.) Renames are done by the migration script, never by hand.

### States

| State | Tree | Shoot | Leaf | Means |
| --- | --- | --- | --- | --- |
| Healthy | yes | | | getting the right attention (set on a Visit) |
| Thirsty | yes | | | getting too little |
| Drowning | yes | | | getting too much (was Overwatered) |
| Active | | yes | yes | being worked on; new Shoots and Leaves start here |
| Waiting | | yes | yes | the next move is someone else's: you've done your bit, or it's blocked; still shown with what's in flight. Set `visit_due` for when to chase |
| Done | | yes | yes | finished (stamps `done`); old Done Leaves are deleted from the Leaves page's Done list |
| Dormant | yes | yes | yes | resting on purpose, for a while or for good, maybe with a date to wake |
| Pruned | yes | yes | yes | not needed any more: a soft delete (stamps `done`); not used on Done notes |

Any state template can be put on any note. The **Odd notes** view on Shed lists anything that doesn't fit (a Tree that's Done or Waiting, a Leaf that's Thirsty, a note with no state, an unknown type), so you don't have to remember the rules. Reference has no state.
