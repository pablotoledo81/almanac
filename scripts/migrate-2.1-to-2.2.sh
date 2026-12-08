#!/bin/bash
# Almanac: move a v2.1 vault (or an earlier 2.2 build) onto v2.2.
#
# Into a new vault (the v2.1 vault is never touched):
#   ./migrate-2.1-to-2.2.sh "/path/to/v2.1 vault" "/path/to/new v2.2 vault"            dry run
#   ./migrate-2.1-to-2.2.sh "/path/to/v2.1 vault" "/path/to/new v2.2 vault" --apply    copy, then migrate the copy
# In place:
#   ./migrate-2.1-to-2.2.sh "/path/to/vault"            dry run: shows every change, changes nothing
#   ./migrate-2.1-to-2.2.sh "/path/to/vault" --apply    backs the vault up, then migrates it
#
# Run it from inside the repo checkout (it copies the new templates and views
# from ../vault). Into a new vault: the new folder must not exist yet; the
# script copies the v2.1 vault there and migrates only the copy. In place: it
# first copies the whole vault to "<vault>-backup-v2.1-<date-time>" next to it.
# Either way it writes a log to <vault>/.almanac/logs/ in the migrated vault.
#
# What it changes, in each note's properties:
#   Seed      -> no type (a Seed is now just a note with no type yet)
#   Task      -> Leaf; `shoot` becomes `related`
#   Shoot     -> Shoot; `branch` becomes `related`
#   Branch    -> Tree;  `tree` becomes `related`
#   parents   -> related (2.2 notes from before Trees stopped being a hierarchy)
#   Blocked   -> Waiting
#   Overwatered -> Drowning
#   next_visit_on -> visit_due, created_on -> created, finished_on (or finished) -> done
#     (short names: the mobile app cuts long ones off). Never overwrites: if a
#     note already has the new name too, the old one is left for you.
#   every Tree, Shoot and Leaf gets `visit_due` (empty) if it lacks one
#   due_on, visited_on, interval_days are retired; any value is written into
#   the note's body, so nothing is lost.
# The Ledger look (on every Tree, Shoot and Leaf): the Header view goes under
#   the title; every Tree, Shoot and Leaf gets the look class `alm-<kind>` in `cssclasses` (other
#   classes kept; a stray alm class from another kind is removed); a Tree's sections become
#   Open leaves, Shoots, Related trees (Shoots as rows, not wide cards); a
#   Shoot's Leaves get a heading; Shoots and Leaves get a Related section.
# In note bodies, embeds of the old views are swapped for the new ones. Nothing
# else in a body changes.
# Anything it doesn't recognise (e.g. a Tree still "Uneven") is left as it is:
# the Odd notes view on Shed will show it.
# Then it installs the v2.2 Templates, Bases and Views (Views pages are replaced;
# Home is bookmarked first; Tending, Standup and Pruned pages are removed, Shed
# is added), turns on the almanac-ledger and Plants icon snippets (quiet-views is
# folded into almanac-ledger), updates the settings (new notes go to Seeds), moves
# untyped notes from an older 2.2 Inbox/ to Seeds/ and files every typed note into
# its folder (sort-notes.sh).

set -u
# A byte-order mark some Windows editors put at the start of a file: dropped when a note is read.
BOM="$(printf '\357\273\277')"

VAULT=""; DEST=""; MODE=""
for a in "$@"; do
  case "$a" in
    --apply) MODE="--apply" ;;
    --*) echo "Unknown option: $a (only --apply is allowed)" >&2; exit 1 ;;
    *) if [ -z "$VAULT" ]; then VAULT="$a"; elif [ -z "$DEST" ]; then DEST="$a"
       else echo "Too many paths: give the v2.1 vault, and optionally a new folder for the v2.2 vault." >&2; exit 1; fi ;;
  esac
done
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
NEW="$SCRIPT_DIR/../vault"

if [ -z "$VAULT" ] || [ ! -d "$VAULT" ]; then
  echo "Usage: $0 \"/path/to/v2.1 vault\" [\"/path/to/new v2.2 vault\"] [--apply]" >&2
  exit 1
fi
if [ ! -d "$VAULT/.obsidian" ]; then
  echo "Stopping: $VAULT has no .obsidian folder, so it doesn't look like a vault." >&2
  exit 1
fi
if [ ! -f "$NEW/Templates/Leaf.md" ] || [ ! -f "$NEW/Bases/Leaves.base" ]; then
  echo "Stopping: can't find the v2.2 templates in $NEW. Run this from the repo's scripts folder." >&2
  exit 1
fi
VAULT="$(cd "$VAULT" && pwd)"
if [ -n "$DEST" ]; then
  DEST="${DEST%/}"
  if [ -e "$DEST" ]; then echo "Stopping: $DEST already exists. Give a new folder name; nothing is ever overwritten." >&2; exit 1; fi
  DEST_PARENT="$(dirname "$DEST")"
  if [ ! -d "$DEST_PARENT" ]; then echo "Stopping: the folder $DEST_PARENT doesn't exist." >&2; exit 1; fi
  DEST="$(cd "$DEST_PARENT" && pwd)/$(basename "$DEST")"
  case "$DEST/" in "$VAULT"/*) echo "Stopping: the new vault can't be inside the old one." >&2; exit 1 ;; esac
fi
APPLY=0
[ "$MODE" = "--apply" ] && APPLY=1

TS="$(date +%Y%m%d-%H%M%S)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

LOG=""
say() {
  echo "$1"
  if [ -n "$LOG" ]; then echo "$1" >> "$LOG"; fi
}

# ---------------------------------------------------------------------------
# The note rewriter. Reads one note, writes the v2.2 version to stdout, and
# writes one summary line ("<changes>|<new type>") to SUMFILE if anything changed.
# ---------------------------------------------------------------------------
read -r -d '' REWRITE <<'AWK'
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function unq(s) { s = trim(s); gsub(/"/, "", s); gsub(q, "", s); return trim(s) }
function note(s) { if (index("; " changes "; ", "; " s "; ") == 0) changes = changes (changes == "" ? "" : "; ") s }
function section(head, embed) {
  if (out > 0 && O[out] != "") O[++out] = ""
  O[++out] = head; O[++out] = embed
}
# An Almanac look class the migration manages: alm or alm-<kind>; alm-view and alm-home are
# left alone on notes that aren't a Tree, Shoot or Leaf (the views pages).
function almc(x, w) { return (x ~ /^alm(-[a-z]+)?$/ && !(w == "" && (x == "alm-view" || x == "alm-home"))) }
function keep(s) { kept = kept (kept == "" ? "" : "; ") s }
function has_line(x,   i) { for (i = fmEnd + 1; i <= out; i++) if (trim(O[i]) == x) return i; return 0 }
function has_prefix(x,   i) { for (i = fmEnd + 1; i <= out; i++) if (index(trim(O[i]), x) == 1) return i; return 0 }
function insert_at(p, x,   i) { for (i = out; i >= p; i--) O[i + 1] = O[i]; O[p] = x; out++ }
function drop_at(p,   i) { for (i = p; i < out; i++) O[i] = O[i + 1]; delete O[out]; out-- }
# An embed of view `from`, with or without a |suffix, becomes view `to` (suffix kept).
function swap(t, from, to) {
  if (t == "![[" from "]]") return "![[" to "]]"
  if (index(t, "![[" from "|") == 1) return "![[" to substr(t, length(from) + 4)
  return ""
}
function append_section(head, embed) {
  while (out > fmEnd && O[out] == "") out--
  if (out > fmEnd) O[++out] = ""
  O[++out] = head; O[++out] = embed
}
# The Ledger: a note's header under the title; a Tree's sections in the order Open leaves,
# Shoots, Related trees; a Shoot's Leaves headed; Related on Shoots and Leaves.
# Changes only embed lines and the headings that go with them.
function ledger(   a, b, c, p, q, x) {
  if (!has_prefix("![[Header.base#")) {
    p = fmEnd + 1
    if (p <= out && O[p] != "") insert_at(p, "")
    insert_at(p, hd); note("header added")
  }
  if (newtype == "tree") {
    a = has_line(lv); b = has_line(sh); c = has_line(rt)
    if (a > 1 && b > 1 && c > 1 && O[a - 1] ~ /^## / && O[b - 1] ~ /^## / && O[c - 1] ~ /^## / && !(a < b && b < c && O[a - 1] == "## Open leaves" && O[c - 1] == "## Related trees")) {
      p = a; if (b < p) p = b; if (c < p) p = c
      p--
      # Take the three headed sections out, bottom up (each with a blank line after it) ...
      for (q = 0; q < 3; q++) {
        x = a; if (b > x) x = b; if (c > x) x = c
        if (x + 1 <= out && O[x + 1] == "") drop_at(x + 1)
        drop_at(x); drop_at(x - 1)
        if (x == a) a = 0; else if (x == b) b = 0; else c = 0
      }
      # ... and put them back where the first one was, in the new order.
      if (p <= out) insert_at(p, "")
      insert_at(p, rt); insert_at(p, "## Related trees"); insert_at(p, "")
      insert_at(p, sh); insert_at(p, "## Shoots"); insert_at(p, "")
      insert_at(p, lv); insert_at(p, "## Open leaves")
      note("Tree sections reordered: Open leaves, Shoots, Related trees")
    }
  }
  if (newtype == "shoot") {
    a = has_line(ls)
    if (a > 0 && (a == 1 || O[a - 1] !~ /^## /)) {
      if (a > fmEnd + 1 && O[a - 1] != "") { insert_at(a, ""); a++ }
      insert_at(a, "## Leaves"); note("Leaves heading added")
    }
  }
  if ((newtype == "shoot" || newtype == "leaf") && !has_line(re)) {
    append_section("## Related", re); note("Related added")
  }
}
{ sub(/\r$/, ""); if (NR == 1 && index($0, bom) == 1) $0 = substr($0, length(bom) + 1); L[++n] = $0 }
END {
  changes = ""; kept = ""; e = 0
  RN["next_visit_on"] = "visit_due"; RN["created_on"] = "created"; RN["finished_on"] = "done"; RN["finished"] = "done"
  RN["parents"] = "related"
  if (n >= 1 && L[1] == "---") {
    for (i = 2; i <= n; i++) if (L[i] == "---") { e = i; break }
  }

  # Front matter: split into entries (a key line plus its indented list lines).
  ne = 0; type = ""; hasnv = 0; hascss = 0
  if (e > 0) {
    for (i = 2; i < e; i++) {
      if (L[i] ~ /^[A-Za-z_][A-Za-z0-9_-]*:/) {
        ne++
        k = L[i]; sub(/:.*/, "", k)
        v = L[i]; sub(/^[^:]*:/, "", v)
        ek[ne] = k; ev[ne] = trim(v); es[ne] = i; ee[ne] = i
        if (k == "type") type = unq(v)
        if (k == "next_visit_on" || k == "visit_due") hasnv = 1
        has[k] = 1
      } else if (ne > 0) {
        ee[ne] = i
      }
    }
  }

  newtype = type; pkey = ""
  if (type == "seed")   { newtype = "";     note("Seed -> no type") }
  if (type == "task")   { newtype = "leaf"; pkey = "shoot";  note("Task -> Leaf") }
  if (type == "shoot")  { pkey = "branch" }
  if (type == "branch") { newtype = "tree"; pkey = "tree";   note("Branch -> Tree") }

  kind = (newtype == "tree" || newtype == "shoot" || newtype == "leaf")
  out = 0
  if (e > 0) {
    O[++out] = "---"
    for (j = 1; j <= ne; j++) {
      k = ek[j]
      if (k == "type") {
        if (type == "seed") continue
        if (newtype != type) { O[++out] = "type: " newtype; continue }
      } else if (pkey != "" && k == pkey) {
        note(k " -> related")
        if (ev[j] == "[]") { O[++out] = "related: []" }
        else if (ev[j] != "") { O[++out] = "related:"; O[++out] = "  - " ev[j] }
        else { O[++out] = "related:"; for (i = es[j] + 1; i <= ee[j]; i++) O[++out] = L[i] }
        continue
      } else if (k == "state") {
        s = unq(ev[j])
        if (s == "Blocked") { O[++out] = "state: Waiting"; note("Blocked -> Waiting"); continue }
        if (s == "Overwatered") { O[++out] = "state: Drowning"; note("Overwatered -> Drowning"); continue }
      } else if (k in RN) {
        if (RN[k] in has) { note(k " left: " RN[k] " is already set") }
        else {
          sub(/^[^:]*:/, RN[k] ":", L[es[j]]); note(k " -> " RN[k])
        }
      } else if (k == "cssclasses") {
        # The look class (Obsidian's own per-note styling hook): a Tree, Shoot or Leaf carries
        # alm-<kind> and no other alm class; any other note carries none. Other classes are kept.
        hascss = 1; want = (kind ? "alm-" newtype : ""); nk2 = 0; found = 0; dropped = 0
        if (ev[j] ~ /^\[.*\]$/) {
          nn = split(substr(ev[j], 2, length(ev[j]) - 2), P, ",")
          for (pi = 1; pi <= nn; pi++) { y = trim(P[pi]); x = unq(y); if (x == "") continue; if (almc(x, want)) { if (x == want && !found) found = 1; else dropped = 1; continue }; K2[++nk2] = y }
        } else if (ev[j] != "") {
          y = ev[j]; x = unq(y); if (almc(x, want)) { if (x == want) found = 1; else dropped = 1 } else K2[++nk2] = y
        } else {
          for (i = es[j] + 1; i <= ee[j]; i++) { y = trim(L[i]); sub(/^- */, "", y); x = unq(y); if (x == "") continue; if (almc(x, want)) { if (x == want && !found) found = 1; else dropped = 1; continue }; K2[++nk2] = y }
        }
        if ((want == "" || found) && !dropped) { for (i = es[j]; i <= ee[j]; i++) O[++out] = L[i]; continue }
        if (want != "" || nk2 > 0) {
          O[++out] = "cssclasses:"
          if (want != "") O[++out] = "  - " want
          for (pi = 1; pi <= nk2; pi++) O[++out] = "  - " K2[pi]
        }
        note(want != "" ? "look class set" : "Almanac cssclasses removed")
        continue
      } else if (k == "due_on" || k == "visited_on" || k == "interval_days") {
        s = unq(ev[j])
        note(k " retired")
        if (s != "") {
          if (k == "due_on") keep("due " s)
          if (k == "visited_on") keep("last visited " s)
          if (k == "interval_days") keep("visit every " s " days")
        }
        continue
      }
      for (i = es[j]; i <= ee[j]; i++) O[++out] = L[i]
    }
    if (kind && !hasnv) {
      O[++out] = "visit_due:"; note("visit_due added")
    }
    if (kind && !hascss) {
      O[++out] = "cssclasses:"; O[++out] = "  - alm-" newtype; note("look class added")
    }
    O[++out] = "---"
    if (out == 2) { out = 0; note("empty properties block removed") }
  }
  fmEnd = out

  # Body: swap the old embeds for the new ones.
  # A Tree's views: headed sections, embedded with |no-toolbar (almanac-ledger.css):
  # Open leaves, Shoots, Related trees. Older layouts are brought to this.
  rt = "![[Trees.base#Related Trees|no-toolbar]]"
  sh = "![[Shoots.base#On this Tree|no-toolbar]]"
  ls = "![[Leaves.base#On this Shoot|no-toolbar]]"
  lv = "![[Leaves.base#On this Tree|no-toolbar]]"
  hd = "![[Header.base#Header|no-toolbar alm-header]]"
  re = "![[Related.base#Named here|no-toolbar]]"
  for (i = (e > 0 ? e + 1 : 1); i <= n; i++) {
    line = L[i]; t = trim(line)
    if (t == "## Tree Remarks") { O[++out] = "## Visit log"; note("Tree Remarks -> Visit log"); continue }
    if (t == "![[Shoots.base#On this Branch]]" || t == "![[Branches.base#On this Tree]]") {
      if (out > 0 && (O[out] == "## Branches" || O[out] == "## Shoots")) out--
      section("## Related Trees", rt); section("## Shoots", sh); section("## Open Leaves", lv)
      note("views embed updated"); continue
    }
    if (t == "![[Trees.base#Part of]]") { note("Part of view removed"); continue }
    if (t == "![[Trees.base#Related Trees]]") { section("## Related Trees", rt); note("Tree views tidied"); continue }
    if (t == "![[Shoots.base#On this Tree]]") { section("## Shoots", sh); note("Tree views tidied"); continue }
    if (t == "![[Leaves.base#On this Tree]]") { section("## Open Leaves", lv); note("Tree views tidied"); continue }
    # 2.2 notes from before the Ledger (wide Shoot cards) and the quiet Shoot table.
    if (t == "![[Shoots.base#On this Tree|no-toolbar wide]]") { O[++out] = sh; note("Shoots as rows"); continue }
    if (t == "![[Leaves.base#On this Shoot]]") { O[++out] = ls; note("Leaves table quietened"); continue }
    r = ""
    if (t == "![[Tasks.base#For this Shoot]]" || t == "![[Tasks.base#All for this Shoot]]") r = ls
    if (t == "![[Tasks.base#Standup]]") r = "![[Leaves.base#Active]]"
    if (t == "![[Tasks.base#Open]]" || t == "![[Tasks.base#Loose]]") r = "![[Leaves.base#Active]]"
    if (t == "![[Tasks.base#Pruned]]") r = "![[Pruned.base#Pruned]]"
    # Older 2.2 views: Standup, Open and In flight became Active, Inbox became Seeds, Due a look became Due a visit.
    if (r == "") r = swap(t, "Leaves.base#Standup", "Leaves.base#Active")
    if (r == "") r = swap(t, "Leaves.base#Open", "Leaves.base#Active")
    if (r == "") r = swap(t, "Leaves.base#In flight", "Leaves.base#Active")
    if (r == "") r = swap(t, "Inbox.base#Inbox", "Seeds.base#Seeds")
    if (r == "") r = swap(t, "Due.base#Due a look", "Due.base#Due a visit")
    if (t == "![[Trees.base#Trees]]" || t == "![[Branches.base#All Branches]]") r = "![[Trees.base#All Trees]]"
    if (t == "![[Branches.base#Pruned]]") r = "![[Pruned.base#Pruned]]"
    if (t == "![[Trees.base#Pruned]]") r = "![[Pruned.base#Pruned]]"
    if (t == "![[Shoots.base#Dormant and Blocked]]") r = "![[Shoots.base#Dormant Shoots]]"
    if (r != "") {
      if (r == ls && out > 0 && O[out] == "## Tasks") out--
      O[++out] = r; note("views embed updated"); continue
    }
    O[++out] = line
  }

  if (kind) ledger()

  if (kept != "") {
    O[++out] = ""
    O[++out] = "> Migrated from v2.1: " kept "."
  }

  for (i = 1; i <= out; i++) print O[i]
  if (changes != "") print changes "|" newtype > sumfile
}
AWK

folder_for() {
  case "$1" in
    tree) echo "Trees" ;; shoot) echo "Shoots" ;; leaf) echo "Leaves" ;; reference) echo "Reference" ;; *) echo "" ;;
  esac
}

BACKUP=""
if [ "$APPLY" -eq 1 ] && [ -n "$DEST" ]; then
  echo "Copying the v2.1 vault to: $DEST"
  cp -R "$VAULT" "$DEST" || { echo "Copy failed; the v2.1 vault was not touched." >&2; rm -rf "$DEST"; exit 1; }
  SOURCE="$VAULT"
  VAULT="$DEST"
  mkdir -p "$VAULT/.almanac/logs"
  LOG="$VAULT/.almanac/logs/migrate-$TS.log"
  : > "$LOG"
  say "Migrating a copy of $SOURCE (left untouched) into $VAULT"
elif [ "$APPLY" -eq 1 ]; then
  echo "No new vault was given, so this will migrate $VAULT IN PLACE"
  echo "(after copying it to $VAULT-backup-v2.1-$TS)."
  printf "Migrate this vault in place? Type y to go ahead: "
  read -r answer
  if [ "$answer" != "y" ] && [ "$answer" != "Y" ]; then echo "Stopped. Nothing was changed."; exit 1; fi
  BACKUP="$VAULT-backup-v2.1-$TS"
  if [ -e "$BACKUP" ]; then echo "Stopping: $BACKUP already exists." >&2; exit 1; fi
  echo "Backing up the vault to: $BACKUP"
  cp -R "$VAULT" "$BACKUP" || { echo "Backup failed; nothing was changed." >&2; exit 1; }
  mkdir -p "$VAULT/.almanac/logs"
  LOG="$VAULT/.almanac/logs/migrate-$TS.log"
  : > "$LOG"
  say "Backup: $BACKUP"
fi

# 1. Rewrite notes.
count=0
while IFS= read -r -d '' f; do
  rel="${f#$VAULT/}"
  : > "$WORK/sum"
  awk -v q="'" -v bom="$BOM" -v sumfile="$WORK/sum" "$REWRITE" "$f" > "$WORK/out" || { say "ERROR reading $rel"; continue; }
  [ -s "$WORK/sum" ] || continue
  line="$(cat "$WORK/sum")"
  changes="${line%|*}"; ntype="${line##*|}"
  count=$((count + 1))
  dest="$(folder_for "$ntype")"
  where=""
  if [ -n "$dest" ] && [ "$(dirname "$rel")" != "$dest" ]; then
    if [ -e "$VAULT/$dest/$(basename "$rel")" ]; then where=" (stays put: a note of that name is already in $dest/)"
    else where=" (then filed into $dest/)"; fi
  fi
  if [ "$ntype" = "" ] && [ "$(dirname "$rel")" = "Inbox" ]; then where=" (then moved to Seeds/)"; fi
  if [ "$APPLY" -eq 1 ]; then
    cat "$WORK/out" > "$f"
    say "CHANGED $rel: $changes$where"
  else
    say "WOULD CHANGE $rel: $changes$where"
  fi
done < <(find "$VAULT" \
  \( -path "$VAULT/.obsidian" -o -path "$VAULT/.trash" -o -path "$VAULT/.almanac" \
     -o -path "$VAULT/Templates" -o -path "$VAULT/Bases" -o -name ".git" \) -prune \
  -o -type f -name "*.md" -print0)

# 2. Install the v2.2 templates, views and settings.
# v2.1-only files. (v2.1's Bases/Seeds.base is replaced by 2.2's Seeds.base of the same name.)
OLD_FILES="Templates/Seed.md Templates/Task.md Templates/Branch.md Templates/Blocked.md Bases/Branches.base Bases/Tasks.base"
# Files from older 2.2 builds that are gone now: Inbox became Seeds; the Tending, Standup and Pruned
# pages became Home's Due a visit, Leaves and Shed.
RETIRED="Bases/Inbox.base Views/Tending.md Views/Standup.md Views/Pruned.md"
# Layouts from before the lock (2026-12-08): Big Tree and Small Tree became one Tree layout.
OLD_LAYOUTS=("Templates/Layouts/Layout - Big Tree.md" "Templates/Layouts/Layout - Small Tree.md")
if [ "$APPLY" -eq 0 ]; then
  echo
  echo "Would then:"
  for o in $OLD_FILES; do [ -e "$VAULT/$o" ] && echo "  remove the v2.1 file $o (it's in the backup)"; done
  for o in $RETIRED; do [ -e "$VAULT/$o" ] && echo "  remove $o (it's in the backup; replaced by Seeds, Leaves, Shed and Home)"; done
  for o in "${OLD_LAYOUTS[@]}"; do [ -e "$VAULT/$o" ] && echo "  remove $o (it's in the backup; replaced by Layout - Tree)"; done
  echo "  copy in the v2.2 Templates/, Bases/ and Views/ (replacing files of the same name)"
  echo "  bookmarks: Home first, Shed added; Tending, Standup and Pruned removed"
  [ -e "$VAULT/Tending.md" ] && echo "  remove the v2.1 Tending.md (it's in the backup)"
  [ -e "$VAULT/Views/Tending (v2.1).md" ] && echo "  remove Views/Tending (v2.1).md (it's in the backup)"
  [ -e "$VAULT/Views/Parked.md" ] && [ ! -e "$VAULT/Views/Dormant.md" ] && echo "  rename Views/Parked.md to Views/Dormant.md (and its bookmark)"
  echo "  update settings: property types, CSS snippets (almanac-ledger and the Plants icons on; quiet-views removed), new notes go to Seeds/"
  echo "  make folders Seeds, Trees, Shoots, Leaves, Reference"
  echo "  file every typed note into its folder, move untyped notes from Inbox/ to Seeds/, then remove the Inbox, Tasks and Branches folders if empty"
  echo
  if [ -n "$DEST" ]; then
    echo "Dry run: $count notes would change, in a copy at $DEST. Nothing was changed. Run again with --apply to make the copy and migrate it."
  else
    echo "Dry run: $count notes would change. Nothing was changed. Run again with --apply to migrate (a backup is made first)."
  fi
  exit 0
fi

for o in $OLD_FILES $RETIRED; do
  if [ -e "$VAULT/$o" ]; then rm -f "$VAULT/$o" && say "REMOVED $o (kept in the backup)"; fi
done
for o in "${OLD_LAYOUTS[@]}"; do
  if [ -e "$VAULT/$o" ]; then rm -f "$VAULT/$o" && say "REMOVED $o (kept in the backup)"; fi
done
mkdir -p "$VAULT/Templates" "$VAULT/Bases" "$VAULT/Views"
cp -R "$NEW/Templates/." "$VAULT/Templates/"
cp -R "$NEW/Bases/." "$VAULT/Bases/"
for o in "Tending.md" "Views/Tending (v2.1).md"; do
  if [ -e "$VAULT/$o" ]; then rm -f "$VAULT/$o" && say "REMOVED $o (kept in the backup)"; fi
done
if [ -e "$VAULT/Views/Parked.md" ] && [ ! -e "$VAULT/Views/Dormant.md" ]; then
  mv "$VAULT/Views/Parked.md" "$VAULT/Views/Dormant.md" && say "RENAMED Views/Parked.md -> Views/Dormant.md"
  BM="$VAULT/.obsidian/bookmarks.json"
  if [ -f "$BM" ] && grep -q '"Views/Parked.md"' "$BM"; then
    sed 's#"Views/Parked.md"#"Views/Dormant.md"#g' "$BM" > "$BM.tmp" && mv "$BM.tmp" "$BM" && say "UPDATED bookmark Parked -> Dormant"
  fi
fi
cp -R "$NEW/Views/." "$VAULT/Views/"
say "INSTALLED v2.2 Templates, Bases and Views (Views pages replaced: the Ledger pages, each with the Views footer)"
BM="$VAULT/.obsidian/bookmarks.json"
if [ -f "$BM" ] && ! grep -q '"Views/Home.md"' "$BM"; then
  if grep -q '"items":[ ]*\[' "$BM"; then
    sed 's#"items":[ ]*\[#&\
    { "type": "file", "ctime": 1764547200000, "path": "Views/Home.md" },#' "$BM" > "$WORK/bm.json" \
      && sed 's/,\([ ]*\]\)/\1/' "$WORK/bm.json" > "$WORK/bm2.json" && cat "$WORK/bm2.json" > "$BM" && say "BOOKMARKED Views/Home first"
  else
    say "BOOKMARKS couldn't add Home: bookmark Views/Home by hand"
  fi
elif [ ! -f "$BM" ]; then
  cp "$NEW/.obsidian/bookmarks.json" "$BM" && say "BOOKMARKED every page in Views/"
fi
# Pages that are gone: their bookmarks go too, and Pruned's place goes to Shed.
if [ -f "$BM" ]; then
  if BMOUT="$(perl -e '
    local $/; my $s = <STDIN>; my $was = $s;
    my $file = sub { my $p = quotemeta shift; qr/\{[^{}]*"path"\s*:\s*"$p"[^{}]*\}/ };
    my $shed = q({ "type": "file", "ctime": 1764547200000, "path": "Views/Shed.md" });
    if ($s !~ $file->("Views/Shed.md")) { $s =~ s/"Views\/Pruned\.md"/"Views\/Shed.md"/ }
    for my $p ("Views/Tending.md", "Views/Standup.md", "Views/Pruned.md", "Tending.md", "Views/Tending (v2.1).md") {
      my $re = $file->($p); $s =~ s/$re\s*,?\s*//g;
    }
    $s =~ s/,(\s*\])/$1/g;
    if ($s !~ $file->("Views/Shed.md")) {
      $s =~ s/\[\s*\]/[\n    $shed\n  ]/ or $s =~ s/(\})(\s*\]\s*\}\s*)$/$1,\n    $shed$2/;
    }
    print $s; exit($s eq $was ? 3 : 0);
  ' < "$BM")"; then
    printf '%s\n' "$BMOUT" > "$BM" && say "BOOKMARKS Tending, Standup and Pruned removed; Shed bookmarked"
  elif [ $? -ne 3 ]; then
    say "BOOKMARKS couldn't update: bookmark Views/Shed and remove Tending, Standup and Pruned by hand"
  fi
fi

mkdir -p "$VAULT/.obsidian/snippets"
cp "$NEW/.obsidian/snippets/"*.css "$VAULT/.obsidian/snippets/"
# quiet-views grew into almanac-ledger.
if [ -e "$VAULT/.obsidian/snippets/quiet-views.css" ]; then
  rm -f "$VAULT/.obsidian/snippets/quiet-views.css" && say "REMOVED snippet quiet-views (now part of almanac-ledger)"
fi
AP="$VAULT/.obsidian/appearance.json"
if [ ! -f "$AP" ]; then
  cp "$NEW/.obsidian/appearance.json" "$AP"
elif grep -q '"enabledCssSnippets"' "$AP"; then
  sed 's/"quiet-views",[ ]*//; s/,[ ]*"quiet-views"//; s/"quiet-views"//' "$AP" > "$WORK/ap.json" && cat "$WORK/ap.json" > "$AP"
  ICONS="almanac-icons-plants"
  grep -q '"almanac-icons-' "$AP" && ICONS=""
  for sn in hide-templates hide-bases almanac-ledger $ICONS; do
    if ! grep -q "\"$sn\"" "$AP"; then
      sed "s/\"enabledCssSnippets\":[ ]*\[/&\"$sn\", /; s/, \]/]/" "$AP" > "$WORK/ap.json" && cat "$WORK/ap.json" > "$AP"
    fi
  done
else
  say "SETTINGS couldn't turn the CSS snippets on: Settings > Appearance > CSS snippets"
fi
cp "$NEW/.obsidian/types.json" "$VAULT/.obsidian/types.json"
if [ -f "$VAULT/.obsidian/app.json" ] && grep -q '"newFileFolderPath"' "$VAULT/.obsidian/app.json"; then
  sed 's/"newFileFolderPath":[ ]*"[^"]*"/"newFileFolderPath": "Seeds"/' "$VAULT/.obsidian/app.json" > "$WORK/app.json" \
    && cat "$WORK/app.json" > "$VAULT/.obsidian/app.json"
  say "SETTINGS new notes now go to Seeds/"
else
  say "SETTINGS couldn't set the new-notes folder: set it by hand (Settings > Files and links > Default location for new notes: Seeds)"
fi
say "SETTINGS property types and CSS snippets updated"

for d in Seeds Trees Shoots Leaves Reference; do mkdir -p "$VAULT/$d"; done
bash "$SCRIPT_DIR/sort-notes.sh" "$VAULT" --apply | while IFS= read -r l; do say "$l"; done
# Whatever is left in an older 2.2 Inbox/ is untyped (or of an unknown type): it's a Seed.
if [ -d "$VAULT/Inbox" ]; then
  for s in "$VAULT/Inbox/"*.md; do
    [ -e "$s" ] || continue
    b="$(basename "$s")"
    if [ -e "$VAULT/Seeds/$b" ]; then say "LEFT Inbox/$b (a note of that name is already in Seeds/)"
    else mv -n "$s" "$VAULT/Seeds/$b" && say "MOVED Inbox/$b -> Seeds/$b"; fi
  done
fi

for d in Inbox Tasks Branches; do
  # A vault first copied from the repo has a .gitkeep in Inbox/: alone, it shouldn't keep the folder.
  if [ -f "$VAULT/$d/.gitkeep" ] && [ "$(ls -A "$VAULT/$d")" = ".gitkeep" ]; then rm -f "$VAULT/$d/.gitkeep"; fi
  if [ -d "$VAULT/$d" ] && rmdir "$VAULT/$d" 2>/dev/null; then say "REMOVED empty folder $d/"; fi
done

say ""
if [ -n "$BACKUP" ]; then say "Migrated: $count notes changed. Backup: $BACKUP"
else say "Migrated: $count notes changed in $VAULT. The v2.1 vault is untouched: $SOURCE"; fi
say "Next: open the vault, open Views/Shed, and check Odd notes and Seeds. Log: $LOG"
