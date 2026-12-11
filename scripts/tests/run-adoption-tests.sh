#!/bin/bash
# Almanac: tests for adopt-2.2, merge-2.2 and check-2.2, on the generic sandboxes.
#
#   ./run-adoption-tests.sh                 every group, in bash and (if pwsh is installed) PowerShell
#   ./run-adoption-tests.sh adopt-dry check  only those groups
#
# Groups: generator, adopt-dry, adopt-apply, check, merge. Each group builds fresh
# sandboxes in a temporary folder, so groups can run alone.
# Prints one line per failed assertion and a summary; exits non-zero on any failure.

set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
SCRIPTS="$(cd "$HERE/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
GROUPS_WANTED="${*:-generator adopt-dry adopt-apply check merge}"
export POWERSHELL_TELEMETRY_OPTOUT=1
SHELLS="sh"
command -v pwsh >/dev/null 2>&1 && SHELLS="sh ps1"
[ -n "${TEST_SHELLS:-}" ] && SHELLS="$TEST_SHELLS"
PASS=0; FAIL=0
TODAY="$(date +%Y-%m-%d)"

ok() { PASS=$((PASS + 1)); }
bad() { FAIL=$((FAIL + 1)); echo "FAIL [$CUR] $1"; }
expect() { if [ "$1" = "$2" ]; then ok; else bad "$3: expected [$2], got [$1]"; fi; }
has() { if grep -qF -- "$2" "$1"; then ok; else bad "$3: [$2] not in $(basename "$1")"; fi; }
hasnt() { if grep -qF -- "$2" "$1"; then bad "$3: [$2] is in $(basename "$1")"; else ok; fi; }
exists() { if [ -e "$1" ]; then ok; else bad "$2: missing ${1#$TMP/}"; fi; }
absent() { if [ -e "$1" ]; then bad "$2: still there ${1#$TMP/}"; else ok; fi; }
# hashes <folder>: one line per file (every file, hidden ones too): sha1 and path.
hashes() { (cd "$1" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha1sum); }
# section <log> <name>: the rows of one section (header row included).
section() { awk -v s="## $2" '$0 == s { on = 1; next } /^## / { on = 0 } on && $0 != ""' "$1"; }
# body <log>: the log without its run section (paths and times differ between runs).
body() { awk '/^## / { on = ($0 != "## run") } on' "$1"; }
sandbox() { rm -rf "$TMP/$1"; bash "$HERE/make-plain-sandbox.sh" "$TMP/$1" >/dev/null; }
newest() { ls -t "$1"/$2 2>/dev/null | head -1; }

# tool <shell> <tool> <vault> [--rehearsal] [--apply] [--before X] [--log X] [--dry-run X] [--source X] [--restored]
# Runs one script in one shell; output to $OUT, exit code to $RC. Feed stdin for the y prompt.
tool() {
  local sh="$1" t="$2" v="$3"; shift 3
  if [ "$sh" = "sh" ]; then
    bash "$SCRIPTS/$t.sh" "$v" "$@" > "$TMP/out" 2>&1; RC=$?
  else
    local a=() x
    while [ $# -gt 0 ]; do
      x="$1"; shift
      case "$x" in
        --rehearsal) a+=(-Rehearsal) ;; --apply) a+=(-Apply) ;; --restored) a+=(-Restored) ;;
        --before) a+=(-Before "$1"); shift ;; --log) a+=(-Log "$1"); shift ;;
        --dry-run) a+=(-DryRun "$1"); shift ;; --source) a+=(-Source "$1"); shift ;;
      esac
    done
    pwsh -NoProfile -File "$SCRIPTS/$t.ps1" -Vault "$v" ${a[@]+"${a[@]}"} > "$TMP/out" 2>&1; RC=$?
  fi
  OUT="$TMP/out"
}

want() { case " $GROUPS_WANTED " in *" $1 "*) return 0 ;; esac; return 1; }

# ---------------------------------------------------------------------------
if want generator && [ "$SHELLS" != "sh" ]; then
  CUR=generator
  rm -rf "$TMP/g1" "$TMP/g2"
  bash "$HERE/make-plain-sandbox.sh" "$TMP/g1" >/dev/null
  pwsh -NoProfile -File "$HERE/make-plain-sandbox.ps1" -Out "$TMP/g2" >/dev/null
  expect "$(hashes "$TMP/g1" | sha1sum)" "$(hashes "$TMP/g2" | sha1sum)" "both generators build the same files"
fi

# ---------------------------------------------------------------------------
if want adopt-dry; then
  for sh in $SHELLS; do
    CUR="adopt-dry $sh"
    sandbox "dry-$sh"; V="$TMP/dry-$sh/Plain"
    before="$(hashes "$V")"
    tool "$sh" adopt-2.2 "$V"
    expect "$RC" 0 "dry run exit code"
    expect "$(hashes "$V")" "$before" "the dry run changes no file"
    LOG="$(newest "$V-almanac-logs" 'adopt-dryrun-*.log')"
    exists "$LOG" "dry-run log in <vault>-almanac-logs"
    cp "$LOG" "$TMP/dry-$sh.log"
    expect "$(cat "$OUT")" "$(cat "$LOG")" "the report on screen is the log"
    L="$TMP/dry-$sh.log"
    has "$L" "## stops" "stops section"
    expect "$(section "$L" stops | wc -l | tr -d ' ')" 1 "no reason to stop"
    # Notes: now, after, kind, state, related, created, done, flags.
    N="$(section "$L" notes)"
    row() { if printf '%s\n' "$N" | grep -qF -- "$1"; then ok; else bad "notes row [$1]"; fi; }
    row "Area.Health.md	Trees/Health.md	tree	Healthy	-	$TODAY	-	-"
    row "Area.Garden.md	Trees/Garden.md	tree	Healthy	-	2024-01-05	-	created after modified: used modified date"
    row "Area.Kitchen.md	Trees/Area.Kitchen.md	tree	Healthy	-	$TODAY	-	prefix name taken: kept full name"
    row "area.travel.md	Trees/travel.md	tree	Healthy"
    row "Area.Money.md	Trees/Money.md	tree	Healthy"
    row "Area notes.md	Seeds/Area notes.md	seed	-	-	-	-	-"
    row "Topic.Books.md	Seeds/Topic.Books.md	seed	-"
    row "Welcome.md	Seeds/Welcome.md	seed	-"
    row "Inbox/Ideas.md	Seeds/Ideas.md	seed	-"
    row "Inbox/Call the plumber.md	Seeds/Call the plumber.md	seed	-"
    row "Projects/Kitchen/Ideas.md	Projects/Kitchen/Ideas.md	seed	-	[[Kitchen]]	-	-	left: name taken in Seeds/"
    row "Projects/Kitchen/quotes.md	Seeds/quotes.md	seed	-	[[Kitchen]]	-	-	-"
    row "Projects/Kitchen/Drawings/sketch notes.md	Seeds/sketch notes.md	seed	-	[[Kitchen]]"
    row "Projects/Holiday/packing.md	Seeds/packing.md	seed	-	[[Holiday]]"
    row "Projects/Repaint shed.md	Shoots/Repaint shed.md	shoot	Active	-	$TODAY	-	-"
    row "Reference/Recipes.md	Reference/Recipes.md	reference	-	-	-	-	-"
    row "Reference/crlf list.md	Reference/crlf list.md	reference	-"
    row "Reference/Bread/Sourdough.md	Reference/Sourdough.md	reference	-"
    row "Reference/Archive/Old plan.md	Shoots/Old plan.md	shoot	Done	-	$TODAY	$TODAY	-"
    row "Scratch/loose.md	Scratch/loose.md	none	-	-	-	-	left: no rule"
    expect "$(printf '%s\n' "$N" | tail -n +2 | wc -l | tr -d ' ')" 20 "one row per note"
    W="$(section "$L" warnings)"
    wrow() { if printf '%s\n' "$W" | grep -qF -- "$1"; then ok; else bad "warnings row [$1]"; fi; }
    wrow "no rule	Scratch/"
    wrow "date	Area.Garden.md"
    wrow "clash	Projects/Kitchen/Ideas.md"
    wrow "clash	Area.Kitchen.md"
    wrow "folder path	Welcome.md: [[Inbox/Call the plumber]]"
    K="$(section "$L" links)"
    krow() { if printf '%s\n' "$K" | grep -qF -- "$1"; then ok; else bad "links row [$1]"; fi; }
    krow "Welcome.md	[[Area.Health]]	[[Health]]"
    krow "Welcome.md	[[Area.Health|my health]]	[[Health|my health]]"
    krow "Welcome.md	[[area.garden#Beds]]	[[Garden#Beds]]"
    krow "Scratch/loose.md	[[Area.Health]]	[[Health]]"
    expect "$(printf '%s\n' "$K" | tail -n +2 | wc -l | tr -d ' ')" 4 "four links rewritten"
    G="$(section "$L" settings)"
    grow() { if printf '%s\n' "$G" | grep -qF -- "$1"; then ok; else bad "settings row [$1]"; fi; }
    grow "app.json	newFileLocation	\"root\"	\"folder\""
    grow "app.json	newFileFolderPath	(none)	\"Seeds\""
    grow "app.json	attachmentFolderPath	(none)	\"./\""
    grow "core-plugins.json	templates	(none)	true"
    grow "core-plugins.json	bases	(none)	true"
    grow "core-plugins.json	daily-notes	true	(none)"
    grow "templates.json	folder	(none)	\"Templates\""
    grow "hotkeys.json	templates:insert-template	(none)	[{\"modifiers\":[\"Mod\"],\"key\":\"T\"}]"
    grow "types.json	types/related	(none)	\"multitext\""
    grow "appearance.json	enabledCssSnippets	[\"my-tweaks\"]	[\"my-tweaks\",\"hide-templates\",\"hide-bases\",\"almanac-ledger\",\"almanac-icons-plants\"]"
    grow "bookmarks.json	items	"
    grow "\"path\":\"Seeds/Welcome.md\""
    if printf '%s\n' "$G" | grep -q 'core-plugins.json	sync'; then bad "sync is kept in place (only a rehearsal turns it off)"; else ok; fi
    F="$(section "$L" leftover)"
    if printf '%s\n' "$F" | grep -qx 'diagram.png'; then ok; else bad "leftover diagram.png"; fi
    if printf '%s\n' "$F" | grep -qx 'Projects/Kitchen/plan.pdf'; then ok; else bad "leftover plan.pdf"; fi
    D="$(section "$L" folders)"
    for f in Inbox Projects/Holiday Reference/Bread Reference/Archive Projects/Kitchen/Drawings; do
      if printf '%s\n' "$D" | grep -qx "$f/"; then ok; else bad "folder removed: $f/"; fi
    done
    if printf '%s\n' "$D" | grep -qx 'Projects/Kitchen/'; then bad "Projects/Kitchen/ still holds files"; else ok; fi
    R="$(section "$L" wrote)"
    for w in "Shoots/Kitchen.md	shoot" "Shoots/Holiday.md	shoot" "Seeds/Files left over from adoption.md	seed" "Seeds/Adopted - $TODAY.md	seed"; do
      if printf '%s\n' "$R" | grep -qxF "$w"; then ok; else bad "wrote [$w]"; fi
    done
    C="$(section "$L" counts)"
    for c in "notes in	20" "folder shoots	2" "leftover seed	1" "run record	1" "notes out	24" "counts match	yes"; do
      if printf '%s\n' "$C" | grep -qxF "$c"; then ok; else bad "counts [$c]"; fi
    done

    # Rehearsal dry run: same plan, plus Sync off in the copy.
    tool "$sh" adopt-2.2 "$V" --rehearsal
    expect "$RC" 0 "rehearsal dry run exit code"
    has "$OUT" "core-plugins.json	sync	true	(none)" "a rehearsal turns Sync off in the copy"
    absent "$V-rehearsal-$TODAY" "a dry run makes no rehearsal copy"

    # Every stop fires, each on its own vault, and changes nothing.
    S="$TMP/dry-$sh/Stops"
    stop() {
      local v="$S/$1"; local h; h="$(hashes "$v")"
      tool "$sh" adopt-2.2 "$v"
      expect "$RC" 2 "stop $1: exit code"
      has "$OUT" "$2" "stop $1"
      expect "$(hashes "$v")" "$h" "stop $1 changes nothing"
    }
    stop no-obsidian "no .obsidian folder"
    stop second-config "a second config folder, .obsidian-phone"
    stop no-rules "no rules file"
    stop bad-line "rules line 2 isn't a rule: inbox Inbox"
    stop missing-folder "rules line 2: the folder Inbox doesn't exist"
    stop run-record "already adopted: Reference/Adopted - 2025-05-05.md is a run record"
    stop run-log "already adopted: the log adopt-apply-20250505-120000.log"
    stop types-clash "types.json gives Related the type text; the Almanac needs related as multitext"
    stop templates-folder "templates.json puts templates in Snippets"
    stop install-differs "Templates/Tree.md already exists with different content"
    stop shoot-taken "the Shoot Garden (from Projects/Garden/) would clash with Garden.md"
    stop has-type "Note.md already has type: meeting"
    stop bad-json "can't read .obsidian/app.json"
    stop dup-shoot "two project folders would both make the Shoot Garden"
    stop has-state "Reference/List.md already has state: Active"
    stop has-related "Projects/Garden/beds.md already has related"
    stop leftover-exists "Seeds/Files left over from adoption.md is already a note"
    stop dup-rule "rules line 3: Inbox/ already has a rule on line 2"
    stop hidden-rule "rules line 2: the folder .stuff can't be used"
    stop not-utf8 "Reference/Latin.md isn't UTF-8 text"
  done
  if [ "$SHELLS" != "sh" ]; then
    CUR="adopt-dry both"
    expect "$(body "$TMP/dry-sh.log")" "$(body "$TMP/dry-ps1.log")" "both shells write the same log"
  fi
fi

# ---------------------------------------------------------------------------
# filecheck <file> <expected content, as printf %b>: the file's bytes are exactly that.
filecheck() {
  if [ ! -f "$1" ]; then bad "missing ${1#$TMP/}"; return; fi
  if [ "$(od -An -c "$1")" = "$(printf '%b' "$2" | od -An -c)" ]; then ok; else bad "content of ${1#$TMP/}: $(head -c 300 "$1" | od -c | head -5)"; fi
}
# without_record <folder>: hashes of every file except the run record (it names its own log).
without_record() { hashes "$1" | grep -v 'Adopted - '; }

if want adopt-apply; then
  for sh in $SHELLS; do
    CUR="adopt-apply $sh"
    sandbox "ap-$sh"; V="$TMP/ap-$sh/Plain"
    tool "$sh" adopt-2.2 "$V"; DRY="$(newest "$V-almanac-logs" 'adopt-dryrun-*.log')"

    # Rehearsal: a copy, Sync off in the copy, the vault untouched.
    before="$(hashes "$V")"
    tool "$sh" adopt-2.2 "$V" --rehearsal --apply
    expect "$RC" 0 "rehearsal apply exit code"
    C="$V-rehearsal-$TODAY"
    exists "$C/Trees/Health.md" "the rehearsal adopts the copy"
    expect "$(hashes "$V")" "$before" "a rehearsal leaves the vault untouched"
    hasnt "$C/.obsidian/core-plugins.json" '"sync"' "Sync is off in the rehearsal copy"
    has "$V/.obsidian/core-plugins.json" '"sync"' "Sync is left on in the vault"
    RLOG="$(newest "$C-almanac-logs" 'adopt-apply-*.log')"
    exists "$RLOG" "the rehearsal's log is next to the copy"

    # In place: y, a backup that matches the vault before, then the same plan as the dry run.
    tool "$sh" adopt-2.2 "$V" --apply <<< y
    expect "$RC" 0 "in-place apply exit code"
    BK="$(ls -d "$V"-backup-adopt-* 2>/dev/null | head -1)"
    exists "$BK" "in place makes a backup"
    expect "$(hashes "$BK")" "$before" "the backup matches the vault before the run, byte for byte"
    LOG="$(newest "$V-almanac-logs" 'adopt-apply-*.log')"
    cp "$LOG" "$TMP/apply-$sh.log"
    for s in notes links settings leftover folders install wrote counts warnings; do
      expect "$(section "$LOG" "$s")" "$(section "$DRY" "$s")" "the apply did what the dry run listed: $s"
    done
    expect "$(without_record "$V" | grep -v '\.obsidian/core-plugins.json')" "$(without_record "$C" | grep -v '\.obsidian/core-plugins.json')" "rehearsal and in place give the same notes and settings"

    # Notes, exactly.
    TREE_TAIL='\n## Open leaves\n![[Leaves.base#On this Tree|no-toolbar]]\n\n## Shoots\n![[Shoots.base#On this Tree|no-toolbar]]\n\n## Related trees\n![[Trees.base#Related Trees|no-toolbar]]\n'
    SHOOT_TAIL='\n## Leaves\n![[Leaves.base#On this Shoot|no-toolbar]]\n\n## Related\n![[Related.base#Named here|no-toolbar]]\n'
    HD='![[Header.base#Header|no-toolbar alm-header]]'
    filecheck "$V/Trees/Health.md" "---\ntype: tree\nrelated:\nstate: Healthy\nvisit_due:\ncreated: $TODAY\ncssclasses:\n  - alm-tree\n---\n$HD\n\nSleep, food, moving.\n$TREE_TAIL"
    filecheck "$V/Trees/Garden.md" "---\ntype: tree\nrelated:\nstate: Healthy\nvisit_due:\ncreated: 2024-01-05\ncssclasses:\n  - alm-tree\n---\n$HD\n\n## Beds\nThree raised beds.\n$TREE_TAIL"
    filecheck "$V/Trees/Money.md" "\357\273\277---\ntype: tree\nrelated:\nstate: Healthy\nvisit_due:\ncreated: $TODAY\ncssclasses:\n  - alm-tree\n---\n$HD\n\nBudget and savings.\n$TREE_TAIL"
    exists "$V/Trees/Area.Kitchen.md" "the clashing Tree keeps its full name"
    filecheck "$V/Shoots/Old plan.md" "---\ntype: shoot\nrelated:\nstate: Done\nvisit_due:\ncreated: $TODAY\ndone: $TODAY\ncssclasses:\n  - alm-shoot\n---\n$HD\n\nA plan that was finished.\n$SHOOT_TAIL"
    filecheck "$V/Shoots/Kitchen.md" "---\ntype: shoot\nrelated:\nstate: Active\nvisit_due:\ncreated: $TODAY\ndone:\ncssclasses:\n  - alm-shoot\n---\n$HD\n$SHOOT_TAIL"
    filecheck "$V/Seeds/quotes.md" '---\nrelated:\n  - "[[Kitchen]]"\n---\nThree quotes so far.\n'
    filecheck "$V/Projects/Kitchen/Ideas.md" '---\nrelated:\n  - "[[Kitchen]]"\n---\nKitchen ideas.\n'
    filecheck "$V/Seeds/Ideas.md" 'Some ideas.\n'
    filecheck "$V/Reference/Recipes.md" '---\ntype: reference\ntags:\n  - food\n---\nSoup, bread.\n'
    filecheck "$V/Reference/crlf list.md" '---\r\ntype: reference\r\n---\r\nFirst line\r\nSecond line\r\n'
    filecheck "$V/Seeds/Welcome.md" 'Start here.\n\nAreas: [[Health]], [[Health|my health]] and [[Garden#Beds]].\nThe plumber: [[Inbox/Call the plumber]]. Recipes: [[Recipes]].\n\n![[diagram.png]]\n'
    filecheck "$V/Scratch/loose.md" 'Not covered by any rule. See [[Health]].\n'
    filecheck "$V/Seeds/Files left over from adoption.md" 'Files that adoption left where they were. For each one: move it elsewhere, delete it, or keep it next to the note that uses it. When the list is done, delete this note.\n\n- [[Projects/Kitchen/plan.pdf]]\n- [[diagram.png]]\n'
    has "$V/Seeds/Adopted - $TODAY.md" "- Notes in: 20" "run record: counts in"
    has "$V/Seeds/Adopted - $TODAY.md" "- Notes out: 24" "run record: counts out"
    has "$V/Seeds/Adopted - $TODAY.md" "$(basename "$LOG")" "run record: where the log is"
    for d in Inbox Projects/Holiday Reference/Bread Reference/Archive Projects/Kitchen/Drawings; do absent "$V/$d" "emptied folder removed: $d"; done
    exists "$V/Projects/Kitchen/plan.pdf" "non-note files stay where they are"
    exists "$V/diagram.png" "non-note files stay where they are (root)"
    if cmp -s "$V/Templates/Tree.md" "$SCRIPTS/../vault/Templates/Tree.md"; then ok; else bad "the templates are installed"; fi
    # Settings, merged key by key.
    filecheck "$V/.obsidian/core-plugins.json" '[\n  "file-explorer",\n  "global-search",\n  "sync",\n  "templates",\n  "bases"\n]'
    filecheck "$V/.obsidian/app.json" '{\n  "promptDelete": false,\n  "newFileLocation": "folder",\n  "newFileFolderPath": "Seeds",\n  "attachmentFolderPath": "./",\n  "propertiesInDocument": "hidden",\n  "defaultViewMode": "preview",\n  "alwaysUpdateLinks": true\n}'
    filecheck "$V/.obsidian/appearance.json" '{\n  "theme": "obsidian",\n  "cssTheme": "",\n  "enabledCssSnippets": [\n    "my-tweaks",\n    "hide-templates",\n    "hide-bases",\n    "almanac-ledger",\n    "almanac-icons-plants"\n  ]\n}'
    filecheck "$V/.obsidian/hotkeys.json" '{\n  "templates:insert-template": [\n    {\n      "modifiers": [\n        "Mod"\n      ],\n      "key": "T"\n    }\n  ]\n}'
    has "$V/.obsidian/bookmarks.json" '"path": "Seeds/Welcome.md"' "a bookmark follows its note"

    # Rerun stops: on the record, then (record deleted) on the log; a rolled-back log lets a dry run through.
    tool "$sh" adopt-2.2 "$V"
    expect "$RC" 2 "a rerun stops"; has "$OUT" "already adopted: Seeds/Adopted - $TODAY.md is a run record" "rerun stops on the run record"
    mv "$V/Seeds/Adopted - $TODAY.md" "$TMP/record-$sh.md"
    tool "$sh" adopt-2.2 "$V"
    expect "$RC" 2 "a rerun with the record deleted stops"; has "$OUT" "already adopted: the log $(basename "$LOG")" "rerun stops on the log"
    mkdir -p "$V-almanac-logs/rolled-back"; mv "$LOG" "$V-almanac-logs/rolled-back/"
    rm -rf "$V"; cp -Rp "$BK" "$V"
    tool "$sh" adopt-2.2 "$V"
    expect "$RC" 0 "after a restore (log in rolled-back/), a fresh dry run goes through"
  done
  if [ "$SHELLS" != "sh" ]; then
    CUR="adopt-apply both"
    expect "$(without_record "$TMP/ap-sh/Plain-rehearsal-$TODAY")" "$(without_record "$TMP/ap-ps1/Plain-rehearsal-$TODAY")" "both shells adopt to the same files"
    expect "$(body "$TMP/apply-sh.log")" "$(body "$TMP/apply-ps1.log")" "both shells write the same apply log"
  fi
fi

# ---------------------------------------------------------------------------
if want check; then
  for sh in $SHELLS; do
    CUR="check $sh"
    sandbox "ck-$sh"; V="$TMP/ck-$sh/Plain"
    tool "$sh" check-2.2 "$V" --dry-run adopt
    expect "$RC" 0 "check --dry-run adopt passes before -Apply"; has "$OUT" "PASS" "dry-run check says PASS"
    tool "$sh" adopt-2.2 "$V" --apply <<< y
    BK="$(ls -d "$V"-backup-adopt-* | head -1)"; LOG="$(newest "$V-almanac-logs" 'adopt-apply-*.log')"
    h="$(hashes "$V")"
    tool "$sh" check-2.2 "$V" --before "$BK" --log "$LOG"
    expect "$RC" 0 "every check passes after a good adoption"
    expect "$(tail -1 "$OUT")" "PASS" "the output ends with PASS"
    for c in a b c d e f g h i; do has "$OUT" "ok   $c." "check $c ran and passed"; done
    has "$OUT" "WARN left in place, no rule covered it: Scratch/loose.md" "warns about notes no rule covered"
    has "$OUT" "WARN left in place by a name clash: Projects/Kitchen/Ideas.md" "warns about notes left by a clash"
    CLOG="$(newest "$V-almanac-logs" 'check-*.log')"; exists "$CLOG" "check writes its log next to the vault"
    expect "$(cat "$OUT")" "$(cat "$CLOG")" "the check's screen output is its log"
    cp "$CLOG" "$TMP/check-$sh.log"
    tool "$sh" check-2.2 "$V"
    expect "$RC" 0 "without --before and --log, b d f h i pass"
    for c in a c e g; do has "$OUT" "-    $c." "check $c is skipped without --before and --log"; done
    tool "$sh" check-2.2 "$V" --dry-run adopt
    expect "$RC" 0 "check --dry-run adopt passes on an applied vault (the rerun stops on the record)"
    has "$OUT" "the rerun stops on the run record" "dry-run check confirms the rerun stop"
    expect "$(hashes "$V")" "$h" "check-2.2 writes nothing inside the vault"

    # Each check fails on a vault broken on purpose for it.
    broken() {  # broken <letter> <what> <command run inside the broken copy>
      local B="$TMP/ck-$sh/broken-$1"; rm -rf "$B"; cp -Rp "$V" "$B"
      (cd "$B" && eval "$3")
      tool "$sh" check-2.2 "$B" --before "$BK" --log "$LOG"
      expect "$RC" 1 "check $1 fails on $2: exit code"
      has "$OUT" "FAIL $1:" "check $1 fails on $2"
      if tail -1 "$OUT" | grep -q '^FAIL ('; then ok; else bad "check $1: the output ends with FAIL (n)"; fi
    }
    broken a "a lost note" "rm 'Seeds/quotes.md'"
    broken b "a broken front matter" "printf -- '---\ntype: tree\nno closing\n' > 'Seeds/Area notes.md'"
    broken c "a wrong state" "sed -i.x 's/^state: Healthy/state: Thirsty/' Trees/Health.md && rm Trees/Health.md.x"
    broken d "an odd note" "sed -i.x 's/^state: Active/state: Healthy/' 'Shoots/Repaint shed.md' && rm 'Shoots/Repaint shed.md.x'"
    broken e "a misfiled note" "mv Trees/Health.md Seeds/Health.md"
    broken f "a dangling related" "sed -i.x 's/\[\[Kitchen\]\]/[[Nowhere]]/' Seeds/quotes.md && rm Seeds/quotes.md.x"
    broken g "a tool Seed linking to a missing file" "rm diagram.png"
    broken h "an edited template" "echo extra >> Templates/Leaf.md"
    broken i "a reverted setting" "sed -i.x 's/\"newFileFolderPath\": \"Seeds\"/\"newFileFolderPath\": \"Inbox\"/' .obsidian/app.json && rm .obsidian/app.json.x"

    # The restore drill (§17.6): rename aside, copy the backup back, move the log, compare, dry run again.
    mv "$V" "$V-failed-test"
    cp -Rp "$BK" "$V"
    mkdir -p "$V-almanac-logs/rolled-back"; mv "$LOG" "$V-almanac-logs/rolled-back/"
    tool "$sh" check-2.2 "$V" --restored --before "$BK"
    expect "$RC" 0 "--restored passes on a restored copy"
    tool "$sh" check-2.2 "$V" --dry-run adopt
    expect "$RC" 0 "after the restore, the dry-run check passes (no run record in the way)"
    echo edited >> "$V/Welcome.md"
    tool "$sh" check-2.2 "$V" --restored --before "$BK"
    expect "$RC" 1 "--restored fails on one edited file"; has "$OUT" "FAIL restored: Welcome.md differs" "names the edited file"
    sleep 1   # backups are named to the second: this run must not share the first one's
    tool "$sh" adopt-2.2 "$V" --apply <<< y
    expect "$RC" 0 "after the drill, the vault adopts again"; [ "$RC" = 0 ] || tail -5 "$OUT"
  done
  if [ "$SHELLS" != "sh" ]; then
    CUR="check both"
    expect "$(sed '/^vault\|^before\|^log\|^written/d' "$TMP/check-sh.log")" "$(sed '/^vault\|^before\|^log\|^written/d' "$TMP/check-ps1.log")" "both shells print the same check"
  fi
fi

# ---------------------------------------------------------------------------
if want merge; then
  for sh in $SHELLS; do
    CUR="merge $sh"
    sandbox "mg-$sh"; V="$TMP/mg-$sh/Plain"; SRC="$TMP/mg-$sh/Trial"
    # A plain vault isn't on 2.2 yet: the merge stops.
    tool "$sh" merge-2.2 "$V" --source "$SRC"
    expect "$RC" 2 "merge into a vault not on 2.2 stops"; has "$OUT" "isn't on 2.2" "says the vault isn't on 2.2"
    tool "$sh" adopt-2.2 "$V" --apply <<< y
    srch="$(hashes "$SRC")"
    tool "$sh" check-2.2 "$V" --dry-run merge --source "$SRC"
    expect "$RC" 0 "check --dry-run merge passes before -Apply"
    DRY="$(newest "$V-almanac-logs" 'merge-dryrun-*.log')"; exists "$DRY" "merge dry-run log"
    N="$(section "$DRY" notes)"
    row() { if printf '%s\n' "$N" | grep -qxF -- "$1"; then ok; else bad "merge notes row [$1]"; fi; }
    row "Trees/Health.md	Trees/Health (merged).md	tree	Thirsty	yes"
    row "Trees/Old club.md	Trees/Old club.md	tree	Pruned	no"
    row "Shoots/Kitchen.md	Shoots/Kitchen (merged).md	shoot	Active	yes"
    row "Shoots/Paint the fence.md	Shoots/Paint the fence.md	shoot	Done	no"
    row "Leaves/Call the plumber.md	Leaves/Call the plumber (merged).md	leaf	Active	yes"
    row "Leaves/Join a choir.md	Leaves/Join a choir.md	leaf	Pruned	no"
    row "Reference/Recipes.md	Reference/Recipes (merged).md	reference	-	yes"
    row "Reference/Tide times.md	Reference/Tide times.md	reference	-	no"
    row "Seeds/Ideas.md	Seeds/Ideas (merged).md	seed	-	yes"
    row "Seeds/Quiet thought.md	Seeds/Quiet thought.md	seed	-	no"
    expect "$(printf '%s\n' "$N" | tail -n +2 | wc -l | tr -d ' ')" 14 "one row per source note (.trash and the Almanac's own files left behind)"
    K="$(section "$DRY" links)"
    for k in 'Shoots/Kitchen (merged).md	[[Health]]	[[Health (merged)]]' 'Leaves/Call the plumber (merged).md	[[Kitchen]]	[[Kitchen (merged)]]' \
             'Seeds/Ideas (merged).md	[[Health]]	[[Health (merged)]]' 'Seeds/Ideas (merged).md	[[Kitchen]]	[[Kitchen (merged)]]'; do
      if printf '%s\n' "$K" | grep -qxF -- "$k"; then ok; else bad "merge links row [$k]"; fi
    done
    expect "$(section "$DRY" pairs | tail -n +2 | wc -l | tr -d ' ')" 5 "five pairs"
    if section "$DRY" pairs | grep -qF 'Health	Trees/Health.md	Trees/Health (merged).md	Seeds/Merge clash - Health.md'; then ok; else bad "the Health pair"; fi
    if section "$DRY" embeds | grep -qxF 'Reference/Recipes (merged).md	![[photo.jpg]]'; then ok; else bad "embed left pointing at a missing file"; fi
    C="$(section "$DRY" counts)"
    for c in "vault notes before	24" "source notes	14" "pairs	5" "run record	1" "notes in	38" "notes out	44" "counts match	yes"; do
      if printf '%s\n' "$C" | grep -qxF "$c"; then ok; else bad "merge counts [$c]"; fi
    done

    tool "$sh" merge-2.2 "$V" --source "$SRC" --apply <<< y
    expect "$RC" 0 "merge apply exit code"
    expect "$(hashes "$SRC")" "$srch" "the source is unchanged, byte for byte"
    BK="$(ls -d "$V"-backup-merge-* | head -1)"; exists "$BK" "in place makes a merge backup"
    LOG="$(newest "$V-almanac-logs" 'merge-apply-*.log')"
    cp "$LOG" "$TMP/merge-$sh.log"
    for s in notes links pairs embeds wrote counts; do expect "$(section "$LOG" "$s")" "$(section "$DRY" "$s")" "the merge did what its dry run listed: $s"; done
    tool "$sh" check-2.2 "$V" --before "$BK" --log "$LOG"
    expect "$RC" 0 "check-2.2 with the merge log passes"
    has "$OUT" "WARN (merged) pair: Trees/Health (merged).md" "check warns about (merged) pairs"
    filecheck "$V/Shoots/Kitchen (merged).md" '---\ntype: shoot\nrelated:\n  - "[[Health (merged)]]"\nstate: Active\nvisit_due:\ncreated: 2025-03-01\ndone: \ncssclasses:\n  - alm-shoot\n---\n![[Header.base#Header|no-toolbar alm-header]]\n\nA trial shoot.\n\n## Leaves\n![[Leaves.base#On this Shoot|no-toolbar]]\n\n## Related\n![[Related.base#Named here|no-toolbar]]\n'
    filecheck "$V/Reference/Tide times.md" '---\r\ntype: reference\r\n---\r\nA CRLF note.\r\n'
    filecheck "$V/Seeds/Merge clash - Health.md" "Two notes now share the name Health.\n\n- [[Health]] was already in this vault: a tree.\n- [[Health (merged)]] came from Trial: a tree.\n\nTo do: join the two on a Visit. Move across what's worth keeping, point links at the one you keep, then Prune or delete the spare. Then delete this note.\n"
    has "$V/Seeds/Merged - $TODAY.md" "- Source vault: Trial" "merge run record names the source folder"
    hasnt "$V/Seeds/Merged - $TODAY.md" "$TMP" "merge run record doesn't hold the source's path"
    absent "$V/Deleted note.md" ".trash is left behind"; absent "$V/photo.jpg" "non-note files are left behind"
    hasnt "$V/.obsidian/appearance.json" "Some Community Theme" "the source's theme is left behind"

    # Reruns stop; the adoption's own rerun stop still works and ignores the merge's record.
    tool "$sh" merge-2.2 "$V" --source "$SRC"
    expect "$RC" 2 "a merge rerun stops"; has "$OUT" "already merged: Seeds/Merged - $TODAY.md is a run record" "merge rerun stops on its record"
    tool "$sh" check-2.2 "$V" --dry-run adopt
    expect "$RC" 0 "check --dry-run adopt still stops on the adoption's record"
    mv "$V/Seeds/Merged - $TODAY.md" "$TMP/merged-$sh.md"
    tool "$sh" merge-2.2 "$V" --source "$SRC"
    expect "$RC" 2 "a merge rerun with its record deleted stops"; has "$OUT" "already merged: the log $(basename "$LOG")" "merge rerun stops on its log"
    tool "$sh" check-2.2 "$V" --dry-run merge --source "$SRC"
    expect "$RC" 0 "check --dry-run merge passes on a merged vault (the rerun stops)"

    # Stops: no .obsidian in the source; a (merged) or clash-Seed name already taken.
    S2="$TMP/mg-$sh/NoConfig"; mkdir -p "$S2"; echo x > "$S2/Note.md"
    rm -rf "$V"; cp -Rp "$BK" "$V"; mkdir -p "$V-almanac-logs/rolled-back"; mv "$LOG" "$V-almanac-logs/rolled-back/"
    tool "$sh" merge-2.2 "$V" --source "$S2"
    expect "$RC" 2 "a source with no .obsidian stops"; has "$OUT" "the source has no .obsidian folder" "says the source has no .obsidian"
    echo x > "$V/Seeds/Health (merged).md"
    tool "$sh" merge-2.2 "$V" --source "$SRC"
    expect "$RC" 2 "a taken (merged) name stops"; has "$OUT" "Health (merged) is already a note" "names the taken (merged) name"
    rm "$V/Seeds/Health (merged).md"; echo x > "$V/Seeds/Merge clash - Kitchen.md"
    tool "$sh" merge-2.2 "$V" --source "$SRC"
    expect "$RC" 2 "a taken clash-Seed name stops"; has "$OUT" "Merge clash - Kitchen is already a note" "names the taken clash Seed"
  done
  if [ "$SHELLS" != "sh" ]; then
    CUR="merge both"
    expect "$(body "$TMP/merge-sh.log")" "$(body "$TMP/merge-ps1.log")" "both shells write the same merge log"
  fi
fi

echo
echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
