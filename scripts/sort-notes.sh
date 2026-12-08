#!/bin/bash
# Almanac v2.2: file each typed note into its kind's folder.
#
#   ./sort-notes.sh "/path/to/vault"            dry run: shows what would move
#   ./sort-notes.sh "/path/to/vault" --apply    moves the notes, and logs what moved
#
# tree -> Trees/, shoot -> Shoots/, leaf -> Leaves/, reference -> Reference/.
# Never deletes and never overwrites: if a note of the same name is already in
# the target folder, the note is left where it is and reported.
# Untyped notes (Seeds) and notes of an unknown type are left alone.
# Skips .obsidian, .trash, .almanac, .git, Templates, Bases and Views.
# Moving is safe for links: Obsidian finds [[links]] by note name.

set -u
# A byte-order mark some Windows editors put at the start of a file; ignored when reading.
BOM="$(printf '\357\273\277')"

VAULT="${1:-}"
MODE="${2:-}"

if [ -z "$VAULT" ] || [ ! -d "$VAULT" ]; then
  echo "Usage: $0 \"/path/to/vault\" [--apply]" >&2
  exit 1
fi
if [ ! -d "$VAULT/.obsidian" ]; then
  echo "Stopping: $VAULT has no .obsidian folder, so it doesn't look like a vault." >&2
  exit 1
fi
if [ -n "$MODE" ] && [ "$MODE" != "--apply" ]; then
  echo "Unknown option: $MODE (only --apply is allowed)" >&2
  exit 1
fi
VAULT="${VAULT%/}"

APPLY=0
[ "$MODE" = "--apply" ] && APPLY=1

# Read `type:` from a note's front matter (the block between the first two --- lines).
note_type() {
  awk -v q="'" -v bom="$BOM" '
    { sub(/\r$/, "") }
    NR == 1 && index($0, bom) == 1 { $0 = substr($0, length(bom) + 1) }
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { exit }
    /^type:/ {
      v = $0
      sub(/^type:[ \t]*/, "", v)
      gsub(/"/, "", v)
      gsub(q, "", v)
      sub(/[ \t]+$/, "", v)
      print v
      exit
    }
  ' "$1"
}

folder_for() {
  case "$1" in
    tree) echo "Trees" ;;
    shoot) echo "Shoots" ;;
    leaf) echo "Leaves" ;;
    reference) echo "Reference" ;;
    *) echo "" ;;
  esac
}

LOG=""
if [ "$APPLY" -eq 1 ]; then
  mkdir -p "$VAULT/.almanac/logs"
  LOG="$VAULT/.almanac/logs/sort-$(date +%Y%m%d-%H%M%S).log"
  : > "$LOG"
fi

say() {
  echo "$1"
  if [ -n "$LOG" ]; then echo "$1" >> "$LOG"; fi
}

moved=0; would=0; clashes=0

while IFS= read -r -d '' f; do
  rel="${f#$VAULT/}"
  t="$(note_type "$f")"
  target="$(folder_for "$t")"
  [ -z "$target" ] && continue
  dir="$(dirname "$rel")"
  [ "$dir" = "$target" ] && continue
  name="$(basename "$f")"
  if [ -e "$VAULT/$target/$name" ]; then
    say "LEFT  $rel  (a note called \"$name\" is already in $target/)"
    clashes=$((clashes + 1))
    continue
  fi
  if [ "$APPLY" -eq 1 ]; then
    mkdir -p "$VAULT/$target"
    mv -n "$f" "$VAULT/$target/$name" && say "MOVED $rel -> $target/$name" && moved=$((moved + 1))
  else
    say "WOULD MOVE $rel -> $target/$name"
    would=$((would + 1))
  fi
done < <(find "$VAULT" \
  \( -path "$VAULT/.obsidian" -o -path "$VAULT/.trash" -o -path "$VAULT/.almanac" \
     -o -path "$VAULT/Templates" -o -path "$VAULT/Bases" -o -path "$VAULT/Views" \
     -o -name ".git" \) -prune -o -type f -name "*.md" -print0)

if [ "$APPLY" -eq 1 ]; then
  say "Done: $moved moved, $clashes left because of a name clash. Log: $LOG"
else
  echo "Dry run: $would would move, $clashes would be left because of a name clash."
  echo "Nothing was changed. Run again with --apply to move them."
fi
