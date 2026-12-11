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
SHELLS="sh"
command -v pwsh >/dev/null 2>&1 && SHELLS="sh ps1"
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
  done
  if [ "$SHELLS" != "sh" ]; then
    CUR="adopt-dry both"
    expect "$(body "$TMP/dry-sh.log")" "$(body "$TMP/dry-ps1.log")" "both shells write the same log"
  fi
fi

echo
echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
