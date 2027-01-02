# Almanac v2.2 setup

No plugins. Works on desktop and phone. Needs **Obsidian 1.16 or later** on every device. Check you're in the right vault before running anything: sandboxes often sit next to real vaults.

The scripts that moved older vaults or plain notes onto 2.2 are gone from `main`. If you need them, they are in tag `2.2.3`, with their instructions.

## 1. Get the files

On GitHub, **Code → Download ZIP** on `main` and unzip it. (Or `git clone https://github.com/pablotoledo81/almanac`.) Keep the unzipped folder: the scripts run from it.

## 2. Open a fresh vault (5 min)

1. Copy the `vault` folder to where the vault should live, and rename it. For iCloud on a Mac that's `~/Library/Mobile Documents/iCloud~md~obsidian/Documents/`. (The `.obsidian` folder inside is hidden in Finder; it holds the settings and must come along. Copying the whole `vault` folder brings it.)
2. Obsidian → Open folder as vault → that folder.
3. Already set for you: new notes go to `Seeds/`, templates folder `Templates`, properties hidden in notes (edit them in the side panel), notes open in **Reading view** (Ctrl+E switches to editing; to change it: Settings → Editor → Default view for new tabs), property types, the views pages bookmarked (Home first), and four CSS snippets: two hide `Templates/` and `Bases/`, `almanac-ledger` draws the Almanac's look (rows, state colours, flags, the Views footer; it also hides the toolbar on views embedded with `|no-toolbar`), and `almanac-icons-plants` draws the icons. Three other icon sets ship too (`almanac-icons-shapes`, `-firs`, `-monograms`): to switch, turn Plants off and one other on; only one at a time. If the snippets don't apply: Settings → Appearance → CSS snippets → turn them on.
4. Choose the template for new notes: Settings → Files and links → **Default template for new notes** → `Templates/Almanac/Seed`. This gives every plain new note its header, Description and Related.
5. Give **Insert template** a hotkey of your own, as you'll use it a lot: Settings → Hotkeys → search for "Insert template". The Almanac doesn't set one. Without it, use the command palette (Ctrl+P).
6. Phone: open the same vault in Obsidian, and check that the default template is set there too. Settings → Toolbar → add "Insert template". Then the Lock Screen widget: long-press the Lock Screen → Customize → Lock Screen → add a widget → Obsidian → **Create new note** (pick this vault).

## 3. Use

- **Capture**: Ctrl+N (or the Lock Screen widget) → a short title → done. It lands in `Seeds/` with no type: a Seed. URLs and detail go under **Description**; titles can't hold `: / \ ? * " < > |`.
- **Write first, then choose a kind**: a new note already has its header, Description and Related. A kind template only sets properties, so nothing you've written moves, wherever the cursor is.
- **Sort** (open `Views/Shed`: the Seeds list): open the note in editing view (Ctrl+E, or the pencil on the phone) → Insert template → **Tree**, **Shoot**, **Leaf** or **Reference**. Then set `related` in the side panel (type `[[` to pick a note; add more than one if you like). A Tree names any Trees it's related to (either end will do: the link shows on both). A Shoot or Leaf names the Tree or Shoot it's for, or nothing for a Loose Leaf or Loose Shoot. If it names more than one, put the main one first: that's the one it's grouped under on the `Shoots` and `Leaves` pages. That's all: no moving.
- **File**: now and then, run `sort-notes` (section 5) to move sorted notes from `Seeds/` into their folders. Optional: the views don't care where a note sits.
- **States**: in editing view, Insert template → Healthy, Thirsty, Drowning, Active, Waiting, Dormant, Done or Pruned. Done and Pruned also stamp today into `done`. Done your bit and waiting on someone, or blocked? **Waiting** (say on what in the body if you like, and set `visit_due` for when to chase). Dormant is for resting on purpose: for a while, or for good.
- **Dates**: set `visit_due` when you want a nudge: a Tree's next Visit, when to wake a Dormant Shoot or Leaf, or when to chase a Waiting one. When it passes, the note shows under "Due a visit" on Home. It's a promise to look, not a deadline.
- **Change a kind**: apply the other kind's template. It keeps `related` and `visit_due`, and sets `state` back to Healthy or Active. A Reference has no state and is never due a Visit, so if you change a note to one, clear its `state` and `visit_due` too. Odd notes lists any you miss.
- **Unsort a note**: clear its `type`, and it's a Seed again. Don't apply Seed to it, as that adds a second header, Description and Related.
- **Bare notes**: Quick capture and the share sheet don't add the header, Description or Related. To add them, open the note in editing view, select all and cut, Insert template → **Seed**, then paste under Description. If the note was already sorted, check that its `type` is still there. Seed sets `created` to today, so put back an older date if there was one. **Odd notes** on `Shed` lists sorted notes that missed Seed. If one already has its header and Related, it has only lost its class: add `alm-note` to `cssclasses` in the side panel.
- **Home** (`Views/Home`, the first bookmark): a list of every page, then **Due a visit** (Trees, then Shoots and Leaves, whose `visit_due` has come). Every other page ends with a **Views** footer to jump between them.
- **Pages**: every page but Home and `Shed` shows one kind of note.
  - `Trees`: every Tree, in three sections: Visit due, Next visit, Dormant.
  - `Shoots`: **Active** (Waiting first, then by `visit_due`), **Dormant** (by `visit_due`), then **Done** (newest first).
  - `Leaves`: **Active** (those done since the last working day, in the order you did them, then Waiting, then Active: standup at work), **Dormant** (by `visit_due`), then **Done** (those done before that, newest first, to clear out by deleting them).
  - `Shed`: housekeeping. **Seeds** to sort, **Odd notes** to fix, and **Pruned**, the soft delete, to delete for good or bring back. Pruned is one list: Trees, Shoots, then Leaves and Seeds (the icon shows which), newest first within each.
- **Groups on `Shoots` and `Leaves`**: every section is grouped by what each note is for, under small quiet labels that open that note. **The first note in `related` decides the group.** Any others don't show here, only on the notes themselves. To move a note to another group, put that one first. Notes that name nothing come first, under **(Loose shoots)** or **(Loose leaves)**.
- **Seasonal walk**: now and then, look at all your big Trees together. Make a Tree called "Seasonal walk", with those Trees in its `related` and a `visit_due` for the next walk. When it's due it shows on Home like any other Visit, and opening it lists them all.
- **Visit**: open the note. Under the title: its state and kind, any flag, and its dates. Look over **Related**, set its state, and set `visit_due`. If you keep a Visit log on a Tree, add a dated line near the top of Description (`- 2026-12-01 · Thirsty · one hobby getting all the time`).
- **Related**: one list, the same on every kind of note. **For** is what a Shoot or Leaf is for, whatever its state. **Growth** is the Shoots and Leaves that name this Tree or Shoot. **See also** is everything else, such as related Trees and References. A label shows only when it has something under it. Growth and See also hide Done and Pruned notes: Done ones are on the `Shoots` and `Leaves` pages, Pruned ones on `Shed`. Only `related` counts, not links in the text. To show a Shoot on another Tree too, add that Tree to the Shoot's `related`.

## 4. First check (10 min): what to look for

**A new note**
- Press Ctrl+N. The note opens with a grey acorn and "Seed" under the title, then **Description**, then **Related**, which says "Nothing related". If it's empty instead, check the default template (section 2). If it opens in Reading view, Ctrl+E (or the pencil on the phone) to write.
- Write a line under Description, then Insert template → **Leaf**. Your text stays where it is, and the header says **Active** Leaf in teal.
- Set a `visit_due` and a `related`, then Insert template → **Shoot**. The header changes, and both are still set.
- A note made from the Lock Screen widget lands in `Seeds/` and has the same three parts.

**Related**

Make a Tree "Example A", a Tree "Example B" with `related` = Example A, a Shoot with `related` = Example B, and a Leaf with `related` = the Shoot.
- Example A shows Example B under **See also**, with no toolbar above it, **and Example B shows Example A** (linked from one end, shown on both). Neither shows itself. The row is a green tree icon, the name, and "Healthy" in green at the right. If you see raw `<span …>` text, check Obsidian's version.
- Example B shows the Shoot under **Growth**, with a teal sprout and "Active". Example A doesn't show it.
- The Shoot shows Example B under **For**, and the Leaf under **Growth**. The Leaf shows the Shoot under **For**.
- Make the Leaf Dormant: on the Shoot it goes grey and says "Dormant". Make it Done: it leaves the Shoot.
- Make the Shoot Done: it leaves Example B, but the Leaf still shows it under **For**.
- A note that only mentions Example B in its text (not in `related`) doesn't show on it.
- Set Example B's `visit_due` in the past: its row on Example A shows a clock and **Visit due**, its header says so too, and it appears under Due a visit on Home. Clear it and the flag goes.

**The pages**
- Every views page except Home ends with the Views footer, its own name in bold. Light and dark mode both look right.
- Make the Shoot and the Leaf Active again. The Leaf is on `Leaves` → Active under the Shoot's name, which opens the Shoot. Group names there are small muted labels, not headings with a rule. A Leaf with no `related` sits above the other groups, under **(Loose leaves)**.
- The Shoot is on `Shoots` → Active under Example B, which opens Example B. Add Example A second in the Shoot's `related`: the Shoot stays under Example B, and now shows on Example A too.
- Make the Shoot Dormant: it moves to Dormant, between Active and Done, still under Example B. Make it Done: it moves to Done, under the same name. Make it Active again.
- Make the Leaf Waiting: its icon turns pink, it says "Waiting", and it sits above the Active Leaves in its group. Make it Done: it goes to the top of its group. Leaves done before the last working day are under Done instead.
- Put Thirsty on the Leaf: it appears under Odd notes on `Shed`. Put Active back: it goes.
- Put Pruned on a Seed: on `Shed` it moves from Seeds to Pruned. Clear its `state` and `done`: it goes back to Seeds.
- Each note's properties (side panel) include `cssclasses` with `alm-note`. Remove it from the Leaf: its title and headings lose the Ledger look, and Odd notes says "Seed template not applied". Type `alm-note` back in: it's fixed.

## 5. The sorting script (by hand)

Files each typed note into `Trees/`, `Shoots/`, `Leaves/` or `Reference/`. Dry run first (shows what would move, changes nothing); then the same with `--apply` / `-Apply`. It never deletes or overwrites; a name clash is reported and left alone. Log in `<vault>/.almanac/logs/`.

- **Mac**: Terminal → `cd` into the unzipped repo's `scripts` folder (type `cd `, drag the folder in, Enter), then
  `bash sort-notes.sh "<vault path>"` and then `bash sort-notes.sh "<vault path>" --apply`
  (Drag the vault folder into Terminal to type its path.)
- **Windows**: PowerShell in the repo's `scripts` folder, then
  `powershell -ExecutionPolicy Bypass -File sort-notes.ps1 -Vault "<vault path>"` and then the same with `-Apply`.

Best run when the phone isn't editing (iCloud).
