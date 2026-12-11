#!/bin/bash
# Almanac: build the generic sandboxes used to test adopt-2.2, merge-2.2 and check-2.2.
#
#   ./make-plain-sandbox.sh "/path/to/empty folder"
#
# Makes, inside that folder:
#   Plain/        a vault of plain notes (made-up names) with an adoption rules file
#   Stops/<name>/ one small vault per reason adopt-2.2 stops before changing anything
#   Trial/        a 2.2 vault with notes of every kind and state, to merge into Plain once adopted
# Everything is generic. make-plain-sandbox.ps1 builds the same files, byte for byte.

set -u
OUT="${1:-}"
if [ -z "$OUT" ]; then echo "Usage: $0 \"/path/to/empty folder\"" >&2; exit 1; fi
if [ -e "$OUT" ] && [ -n "$(ls -A "$OUT" 2>/dev/null)" ]; then echo "Stopping: $OUT isn't empty." >&2; exit 1; fi
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
REPO="$(cd "$(dirname "$0")/../.." && pwd)"

# put <file> <content>: write the content exactly (printf %s), making folders as needed.
put() { mkdir -p "$(dirname "$1")"; printf '%s' "$2" > "$1"; }
# old <file>: give a file an old modified date (2024-01-05 12:00, local time).
old() { touch -m -t 202401051200 "$1"; }

# ---------------------------------------------------------------------------
# Plain: the vault to adopt.
# ---------------------------------------------------------------------------
P="$OUT/Plain"
put "$P/.obsidian/core-plugins.json" $'[\n  "file-explorer",\n  "global-search",\n  "daily-notes",\n  "sync"\n]'
put "$P/.obsidian/app.json" $'{\n  "promptDelete": false,\n  "newFileLocation": "root"\n}'
put "$P/.obsidian/appearance.json" $'{\n  "theme": "obsidian",\n  "cssTheme": "",\n  "enabledCssSnippets": [\n    "my-tweaks"\n  ]\n}'
put "$P/.obsidian/bookmarks.json" $'{\n  "items": [\n    {\n      "type": "file",\n      "ctime": 1700000000000,\n      "path": "Welcome.md"\n    }\n  ]\n}'
put "$P/.obsidian/snippets/my-tweaks.css" $'body { --my-gap: 4px; }\n'
put "$P/.almanac/adopt-rules.txt" $'# Rules for this sandbox (generic names)\nseeds /\nseeds Inbox\nreference Reference\ndone-shoots Reference/Archive\nprojects Projects\ntree-prefix Area.\n'

put "$P/Welcome.md" $'Start here.\n\nAreas: [[Area.Health]], [[Area.Health|my health]] and [[area.garden#Beds]].\nThe plumber: [[Inbox/Call the plumber]]. Recipes: [[Recipes]].\n\n![[diagram.png]]\n'
put "$P/Area.Health.md" $'Sleep, food, moving.\n'
put "$P/Area.Garden.md" $'## Beds\nThree raised beds.\n'
old "$P/Area.Garden.md"
put "$P/Area.Kitchen.md" $'Everything about the kitchen.\n'
put "$P/area.travel.md" $'Trips and places.\n'
put "$P/Area notes.md" $'Looks like an area, but has no dot.\n'
put "$P/Topic.Books.md" $'A dotted name with another prefix.\n'
put "$P/Area.Money.md" $'\357\273\277Budget and savings.\n'
put "$P/diagram.png" $'not really a picture\n'

put "$P/Inbox/Call the plumber.md" $'Leaking tap.\n'
put "$P/Inbox/Ideas.md" $'Some ideas.\n'
put "$P/Projects/Repaint shed.md" $'Green, probably.\n'
put "$P/Projects/Kitchen/quotes.md" $'Three quotes so far.\n'
put "$P/Projects/Kitchen/Ideas.md" $'Kitchen ideas.\n'
put "$P/Projects/Kitchen/plan.pdf" $'not really a pdf\n'
put "$P/Projects/Kitchen/Drawings/sketch notes.md" $'Rough sketches.\n'
put "$P/Projects/Holiday/packing.md" $'- passport\n- charger\n'
put "$P/Reference/Recipes.md" $'---\ntags:\n  - food\n---\nSoup, bread.\n'
put "$P/Reference/crlf list.md" $'First line\r\nSecond line\r\n'
put "$P/Reference/Bread/Sourdough.md" $'Starter, flour, water.\n'
put "$P/Reference/Archive/Old plan.md" $'A plan that was finished.\n'
put "$P/Scratch/loose.md" $'Not covered by any rule. See [[Area.Health]].\n'

# ---------------------------------------------------------------------------
# Stops: one vault per reason to stop.
# ---------------------------------------------------------------------------
base() {
  put "$1/.obsidian/app.json" $'{}'
  put "$1/.almanac/adopt-rules.txt" $'seeds /\n'
  put "$1/Note.md" $'A note.\n'
}
S="$OUT/Stops"
base "$S/no-obsidian"; rm -rf "$S/no-obsidian/.obsidian"
base "$S/second-config"; put "$S/second-config/.obsidian-phone/app.json" $'{}'
base "$S/no-rules"; rm -f "$S/no-rules/.almanac/adopt-rules.txt"
base "$S/bad-line"; put "$S/bad-line/.almanac/adopt-rules.txt" $'seeds /\ninbox Inbox\n'
base "$S/missing-folder"; put "$S/missing-folder/.almanac/adopt-rules.txt" $'seeds /\nseeds Inbox\n'
base "$S/run-record"; put "$S/run-record/Reference/Adopted - 2025-05-05.md" $'An old run record.\n'
base "$S/run-log"; put "$S/run-log-almanac-logs/adopt-apply-20250505-120000.log" $'# adopt-2.2 apply\n'
base "$S/types-clash"; put "$S/types-clash/.obsidian/types.json" $'{\n  "types": {\n    "Related": "text"\n  }\n}'
base "$S/templates-folder"; put "$S/templates-folder/.obsidian/templates.json" $'{\n  "folder": "Snippets"\n}'
base "$S/install-differs"; put "$S/install-differs/Templates/Tree.md" $'My own tree template.\n'
base "$S/shoot-taken"; put "$S/shoot-taken/.almanac/adopt-rules.txt" $'seeds /\nprojects Projects\n'
put "$S/shoot-taken/Projects/Garden/beds.md" $'Beds.\n'; put "$S/shoot-taken/Garden.md" $'A note called Garden.\n'
base "$S/has-type"; put "$S/has-type/Note.md" $'---\ntype: meeting\n---\nA note with a type already.\n'
base "$S/dup-shoot"; put "$S/dup-shoot/.almanac/adopt-rules.txt" $'seeds /\nprojects Work\nprojects Home\n'
put "$S/dup-shoot/Work/Garden/a.md" $'A.\n'; put "$S/dup-shoot/Home/Garden/b.md" $'B.\n'
base "$S/has-state"; put "$S/has-state/.almanac/adopt-rules.txt" $'seeds /\nreference Reference\n'
put "$S/has-state/Reference/List.md" $'---\nstate: Active\n---\nA list.\n'
base "$S/has-related"; put "$S/has-related/.almanac/adopt-rules.txt" $'seeds /\nprojects Projects\n'
put "$S/has-related/Projects/Garden/beds.md" $'---\nrelated: "[[Somewhere]]"\n---\nBeds.\n'
base "$S/leftover-exists"; put "$S/leftover-exists/Seeds/Files left over from adoption.md" $'Mine.\n'
base "$S/dup-rule"; put "$S/dup-rule/.almanac/adopt-rules.txt" $'seeds /\nseeds Inbox\nreference Inbox\n'; put "$S/dup-rule/Inbox/x.md" $'X.\n'
base "$S/hidden-rule"; put "$S/hidden-rule/.almanac/adopt-rules.txt" $'seeds /\nseeds .stuff\n'
base "$S/not-utf8"; put "$S/not-utf8/.almanac/adopt-rules.txt" $'seeds /\nreference Reference\n'; put "$S/not-utf8/Reference/Latin.md" $'caf\351\n'
base "$S/bad-json"; put "$S/bad-json/.obsidian/app.json" $'{ "promptDelete": '

# ---------------------------------------------------------------------------
# Trial: a 2.2 vault to merge into Plain once adopted.
# ---------------------------------------------------------------------------
T="$OUT/Trial"
mkdir -p "$T"
cp -R "$REPO/vault/." "$T/"
find "$T" -name .gitkeep -delete
put "$T/.obsidian/appearance.json" $'{\n  "cssTheme": "Some Community Theme",\n  "enabledCssSnippets": [\n    "hide-templates",\n    "hide-bases",\n    "almanac-ledger",\n    "almanac-icons-plants"\n  ]\n}'
tree() { put "$T/Trees/$1.md" $'---\ntype: tree\nrelated:\nstate: '"$2"$'\nvisit_due:\ncreated: 2025-02-01\ncssclasses:\n  - alm-tree\n---\n![[Header.base#Header|no-toolbar alm-header]]\n\n'"$3"$'\n\n## Open leaves\n![[Leaves.base#On this Tree|no-toolbar]]\n\n## Shoots\n![[Shoots.base#On this Tree|no-toolbar]]\n\n## Related trees\n![[Trees.base#Related Trees|no-toolbar]]\n'; }
shoot() { put "$T/Shoots/$1.md" $'---\ntype: shoot\nrelated:\n  - "[['"$2"$']]"\nstate: '"$3"$'\nvisit_due:\ncreated: 2025-03-01\ndone: '"$4"$'\ncssclasses:\n  - alm-shoot\n---\n![[Header.base#Header|no-toolbar alm-header]]\n\nA trial shoot.\n\n## Leaves\n![[Leaves.base#On this Shoot|no-toolbar]]\n\n## Related\n![[Related.base#Named here|no-toolbar]]\n'; }
leaf() { put "$T/Leaves/$1.md" $'---\ntype: leaf\nrelated:\n  - "[['"$2"$']]"\nstate: '"$3"$'\nvisit_due:\ncreated: 2025-04-01\ndone: '"$4"$'\ncssclasses:\n  - alm-leaf\n---\n![[Header.base#Header|no-toolbar alm-header]]\n\nA trial leaf.\n\n## Related\n![[Related.base#Named here|no-toolbar]]\n'; }
tree "Health" "Thirsty" "A Tree with the same name as one adoption makes."
tree "Hobbies" "Healthy" "Painting and music."
tree "Old club" "Pruned" "Let go."
shoot "Kitchen" "Health" "Active" ""
shoot "Paint the fence" "Hobbies" "Done" "2025-06-01"
shoot "Learn a language" "Hobbies" "Dormant" ""
leaf "Buy brushes" "Paint the fence" "Done" "2025-05-20"
leaf "Book a lesson" "Learn a language" "Waiting" ""
leaf "Join a choir" "Hobbies" "Pruned" "2025-07-01"
leaf "Call the plumber" "Kitchen" "Active" ""
put "$T/Reference/Recipes.md" $'---\ntype: reference\n---\nTrial recipes, with a picture: ![[photo.jpg]]\n'
put "$T/Reference/Tide times.md" $'---\r\ntype: reference\r\n---\r\nA CRLF note.\r\n'
put "$T/Seeds/Ideas.md" $'Trial ideas. See [[Health]] and [[Kitchen]].\n'
put "$T/Seeds/Quiet thought.md" $'Something to sort.\n'
put "$T/photo.jpg" $'not really a photo\n'
put "$T/.trash/Deleted note.md" $'In the trash.\n'
