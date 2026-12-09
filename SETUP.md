# Almanac v2.2 setup

No plugins. Works on desktop and phone. Check you're in the right vault before running anything: sandboxes often sit next to real vaults.

- A fresh vault: sections 1, 2, 3, 4.
- Moving a v2.1 vault (or an earlier 2.2 build) onto v2.2: section 6, then 3 and 4.

## 1. Get the files

On GitHub, **Code → Download ZIP** on `main` (or the `2.2` release) and unzip it. (Or `git clone https://github.com/pablotoledo81/almanac`.) Keep the unzipped folder: the scripts run from it.

## 2. Open a fresh vault (5 min)

1. Copy the `vault` folder to where the vault should live, and rename it. For iCloud on a Mac that's `~/Library/Mobile Documents/iCloud~md~obsidian/Documents/`. (The `.obsidian` folder inside is hidden in Finder; it holds the settings and must come along. Copying the whole `vault` folder brings it.)
2. Obsidian → Open folder as vault → that folder.
3. Already set for you: new notes go to `Seeds/`, templates folder `Templates`, **Ctrl+T** = Insert template, properties hidden in notes (edit them in the side panel), notes open in **Reading view** (Ctrl+E switches to editing; to change it: Settings → Editor → Default view for new tabs), property types, the views pages bookmarked (Home first), and four CSS snippets: two hide `Templates/` and `Bases/`, `almanac-ledger` draws the Almanac's look (rows, state colours, flags, the Views footer; it also hides the toolbar on views embedded with `|no-toolbar`), and `almanac-icons-plants` draws the icons. Three other icon sets ship too (`almanac-icons-shapes`, `-firs`, `-monograms`): to switch, turn Plants off and one other on; only one at a time. If the snippets don't apply: Settings → Appearance → CSS snippets → turn them on.
4. Phone: open the same vault in Obsidian. Settings → Toolbar → add "Insert template". Then the Lock Screen widget: long-press the Lock Screen → Customize → Lock Screen → add a widget → Obsidian → **Create new note** (pick this vault).

## 3. Use

- **Capture**: Ctrl+N (or the Lock Screen widget) → a short title → done. It lands in `Seeds/` with no type: a Seed. URLs and detail go in the body; titles can't hold `: / \ ? * " < > |`.
- **Sort** (open `Views/Shed`: the Seeds list): open the note → Ctrl+T → **Tree**, **Shoot**, **Leaf** or **Reference**. Then set `related` in the side panel (type `[[` to pick a note; add more than one if you like). A Tree names any Trees it's related to (either end will do: the link shows on both). A Shoot or Leaf names the Tree or Shoot it's for, or nothing for a Loose Leaf. That's all: no moving.
- **File**: now and then, run `sort-notes` (section 5) to move sorted notes from `Seeds/` into their folders. Optional: the views don't care where a note sits.
- **States**: Ctrl+T → Healthy, Thirsty, Drowning, Active, Waiting, Dormant, Done or Pruned. Done and Pruned also stamp today into `done`. Done your bit and waiting on someone, or blocked? **Waiting** (say on what in the body if you like, and set `visit_due` for when to chase). Dormant is for resting on purpose: for a while, or for good.
- **Dates**: set `visit_due` when you want a nudge: a Tree's next Visit, when to wake a Dormant Shoot or Leaf, or when to chase a Waiting one. When it passes, the note shows under "Due a visit" on Home. It's a promise to look, not a deadline.
- **Templates hold no placeholders or sections**: write first, then Ctrl+T; whatever a template adds lands below your text. Leaf: properties only. Shoot: properties and its Leaves. Tree: properties and its three views.
- **Layouts**: a Tree or Shoot that wants headings: Ctrl+T → `Layouts/…` (Tree, Shoot, Leaf). Delete what you don't need. They're suggestions, not rules.
- **Home** (`Views/Home`, the first bookmark): a list of every page, then **Due a visit** (Trees, then Shoots and Leaves, whose `visit_due` has come). Every other page ends with a **Views** footer to jump between them.
- **Pages**: `Trees` (every Tree, in three sections: Visit due, Next visit, Dormant), `Shoots` (Active and Waiting, Waiting first, then every Done Shoot, newest first, with its `related`), `Leaves` (**Active**: open Leaves (Active and Waiting) plus those done since the last working day, grouped by Shoot or Tree under quiet labels (Leaves with neither under **Loose leaves**); in each group the done ones first in the order you did them, then Waiting, then Active: standup at work; then **Done**: Leaves done before that, newest first, to clear out by deleting them), `Dormant` (Dormant Shoots and Leaves), `Shed` (housekeeping: **Seeds** to sort, **Odd notes** to fix, and **Pruned**, the soft delete, one list sorted Trees, Shoots, Leaves (the icon shows which), newest first within each, to delete for good or bring back).
- **Seasonal walk**: now and then, look at all your big Trees together (the `Trees` page, or a Tree of its own related to them, with a `visit_due`).
- **Visit**: open the note. Under the title: its state, any flag, and its dates. On a Tree: look over Open leaves, Shoots (Done and Pruned ones are hidden: Done ones are on the `Shoots` page, Pruned ones on `Shed`) and Related trees (every Tree linked to it, from either end), each a row with its icon in the state colour and "Visit due" when the date has passed; pass over whatever doesn't matter today; set its health state; if you keep a Visit log, add a dated line near the top of its body (`- 2026-12-01 · Thirsty · one hobby getting all the time`); set `visit_due`. A Tree shows only its own Shoots and Leaves: to show a Shoot on another Tree too, add that Tree to the Shoot's `related`. On a Shoot: every Leaf it has ever had, oldest first (finished ones say "Done 3 Nov"), then Related.
- **Where things go in a note**: a template adds a header line (`Header.base`) and its views where the cursor is. Applied to a new note it lands under the title, as it should; if you've written first, it lands below your text (move the header line to the top if you like: it's the one `![[Header.base…]]` line).

## 4. First check (10 min): what to look for

Make a Tree "Example A", a Tree "Example B" with `related` = Example A, a Shoot with `related` = Example B, and a Leaf with `related` = the Shoot.
- Example A shows Example B as a row under **Related trees**, with no toolbar above it, **and Example B shows Example A** (linked from one end, shown on both). Neither shows itself. The row is a green tree icon, the name, and "Healthy" in green at the right (needs Obsidian 1.10.3 or later; if you see raw `<span …>` text, say so). Set Example B's `visit_due` in the past: its row shows a clock and **Visit due**; clear it and the flag goes.
- Each note has a small eyebrow (TREE, SHOOT, LEAF) above its title and, under it, its state, flag and dates.
- The Shoot shows on Example B as a row with a teal sprout and "Active", and not on Example A. Make it Dormant: it goes grey. Make it Done: it leaves Example B.
- Every views page except Home ends with the Views footer, its own name in bold. Light and dark mode both look right.
- A note that only mentions Example B in its body (not in `related`) does not show on it.
- The Leaf shows on the Shoot (and stays there when Done) and on `Leaves` under the Shoot (Done first, oldest first). Done before the last working day, it moves down to Done on `Leaves`.
- Put Waiting on the Leaf: its icon turns pink and it says "Waiting"; it stays on `Leaves` → Active, above the Active Leaves in its group, and on the Shoot. On `Leaves` → Active the group names are small muted labels, not headings with a rule; a Leaf with no `related` sits under **Loose leaves**, and the Shoot's name still opens the Shoot.
- Put Thirsty on the Leaf (or Waiting on a Tree): it appears under Odd notes on `Shed`. Put Active back: it goes.
- Each note's properties (side panel) include `cssclasses` with `alm-tree`, `alm-shoot` or `alm-leaf`. Remove it from the Leaf: the Leaf appears under Odd notes ("No look class") and loses the Ledger look; apply the Leaf template again (Ctrl+T → Leaf): it's back.
- A note you open shows in Reading view; check what a brand-new note does (Ctrl+N, and from the Lock Screen widget): if it opens in Reading view too, Ctrl+E (or the pencil on the phone) to write.
- Set a `visit_due` in the past on any note: it appears under Due a visit on Home, and its header says "visit due".
- A note made from the Lock Screen widget lands in `Seeds/`.
- Insert a kind template into a note that already has text: nothing but properties (and, for a Shoot or Tree, its views) is added, below your text.

## 5. The sorting script (by hand)

Files each typed note into `Trees/`, `Shoots/`, `Leaves/` or `Reference/`. Dry run first (shows what would move, changes nothing); then the same with `--apply` / `-Apply`. It never deletes or overwrites; a name clash is reported and left alone. Log in `<vault>/.almanac/logs/`.

- **Mac**: Terminal → `cd` into the unzipped repo's `scripts` folder (type `cd `, drag the folder in, Enter), then
  `bash sort-notes.sh "<vault path>"` and then `bash sort-notes.sh "<vault path>" --apply`
  (Drag the vault folder into Terminal to type its path.)
- **Windows**: PowerShell in the repo's `scripts` folder, then
  `powershell -ExecutionPolicy Bypass -File sort-notes.ps1 -Vault "<vault path>"` and then the same with `-Apply`.

Best run when the phone isn't editing (iCloud).

## 6. Moving a v2.1 vault onto v2.2

Two ways. **Into a new vault** (recommended): the script copies the v2.1 vault to a new folder and migrates only the copy; the v2.1 vault is never touched, so it stays as it was to compare with or go back to. **In place**: the vault keeps its name and is migrated where it stands, after a full backup copy is made next to it.

1. **Quit Obsidian** on every device that has this vault open (phone too: iCloud mustn't sync half a migration). Confirm the vault's full path.
2. **Dry run** (shows every note it would change, and how; changes nothing):
   - Into a new vault, Mac: `bash migrate-2.1-to-2.2.sh "<v2.1 vault path>" "<new vault path>"`
   - Into a new vault, Windows: `powershell -ExecutionPolicy Bypass -File migrate-2.1-to-2.2.ps1 -Vault "<v2.1 vault path>" -Destination "<new vault path>"`
   - In place: the same without the new vault path / `-Destination`. With `--apply` / `-Apply` it asks you to type `y` first.
   The new vault's folder must not exist yet: the script never overwrites anything. For iCloud, put it next to the old one in `~/Library/Mobile Documents/iCloud~md~obsidian/Documents/`, with a new name.
3. **Apply**: the same with `--apply` / `-Apply`. Into a new vault: it copies, then migrates the copy. In place: it copies the whole vault to `<vault>-backup-v2.1-<date-time>` next to it first, then migrates. Either way the log is in the migrated vault's `.almanac/logs/`.
4. Open the migrated vault (a new vault: Obsidian → Open folder as vault): `Views/Shed` → check **Odd notes** (anything the script couldn't map, such as a Tree still "Uneven") and **Seeds** (notes with no type yet).
5. Happy? Delete the old vault or the backup folder whenever you like.

**Already on 2.2?** Run it again in place (dry run first). On a 2.2 vault it renames any old property names, adds any missing `visit_due`, brings notes up to the Ledger look (below), and reinstalls Templates, Bases and the `Views/` pages (overwriting local edits to them; they're in the backup).

What it does: Seed → no type (a Seed is now just a note with no type yet, in `Seeds/`); Task → Leaf; Branch → Tree; `shoot`/`branch`/`tree` → `related`, and on a 2.2 vault `parents` → `related`; `next_visit_on` → `visit_due`, `created_on` → `created`, `finished_on` (or `finished`) → `done` (short names fit on the phone; a value is never overwritten); every Tree, Shoot and Leaf gets a `visit_due`; Blocked → Waiting; Overwatered → Drowning; `due_on`, `visited_on`, `interval_days` retired, with any value written at the end of the note ("Migrated from v2.1: …"), so nothing is lost; old view embeds swapped for the new ones; `## Tree Remarks` → `## Visit log`; the v2.1-only templates and views removed, including the old `Tending.md` (they're in the backup); the v2.2 Templates, Bases and Views installed; new notes → `Seeds/`; every typed note filed into its folder.

The Ledger look, on every Tree, Shoot and Leaf: the header line goes under the title, and the look class (`alm-tree`, `alm-shoot` or `alm-leaf`) is added to `cssclasses` (other classes are kept; an `alm` class from another kind, or from an earlier build, is removed); a Tree's sections become Open leaves, Shoots, Related trees; a Shoot's Leaves get a `## Leaves` heading; Shoots and Leaves get a `## Related` section. `Views/` pages are replaced with the new ones (each with the Views footer), `Views/Home` is added and bookmarked first, and the `almanac-ledger` and Plants icon snippets are turned on (`quiet-views` is folded in and removed). Nothing else in a note's body changes.

What it leaves for you: headings in old note bodies (Roots, North Stars, Goals…: delete what you don't want); bookmarks other than Home (a fresh vault has them all).

Rerunning it on a 2.2 vault also renames `Views/Parked` to `Views/Dormant` (and its bookmark) and removes `Views/Tending (v2.1)`. Since the retro (2026-12-07) it also: removes the `Tending`, `Standup` and `Pruned` pages and `Inbox.base` (in the backup), adds `Shed` and bookmarks it in Pruned's place, removes the Tending and Standup bookmarks, moves untyped notes from `Inbox/` to `Seeds/` (and removes `Inbox/` if empty), sets new notes to go to `Seeds/`, and swaps old embeds in your own notes (`Leaves.base#Standup`, `#Open` or `#In flight` → `#Active`, `Inbox.base#Inbox` → `Seeds.base#Seeds`, `Due.base#Due a look` → `#Due a visit`). Since the lock (2026-12-08) it also replaces the Big Tree and Small Tree layouts with one Tree layout (the old ones are in the backup). It doesn't change the Reading view setting on an existing vault: set it by hand if you want it (section 2).

The **Windows** versions follow the Mac scripts rule for rule, but are tested less: always do the dry run first, and if anything errors, nothing has been changed until the backup line appears.
