#!/bin/bash
# Almanac: write a vault's adoption rules file, .almanac/adopt-rules.txt, by asking.
# write-adopt-rules.ps1 is the Windows version and asks the same questions.
#
#   ./write-adopt-rules.sh "/path/to/vault"     (or, with no argument, from inside the vault's root)
#
# It lists the vault's top-level folders and asks which is the inbox, the projects folder and the
# reference folder, and which folder inside reference holds finished plans. It lists the dotted
# name prefixes of notes in the root and asks which, if any, marks areas (they become Trees).
# Then it writes the rules file and shows it. Nothing else is touched.
# SPEC.md section 17.2 says what each rule does; adopt-2.2's dry run is where you check the result.

VAULT="${1:-.}"
[ -d "$VAULT" ] || { echo "Stopping: $VAULT isn't a folder."; exit 1; }
VAULT="$(cd "$VAULT" && pwd)"
[ -d "$VAULT/.obsidian" ] || { echo "Stopping: $VAULT has no .obsidian folder, so it isn't a vault's root."; exit 1; }
RULES="$VAULT/.almanac/adopt-rules.txt"
echo "Vault: $VAULT"
if [ -e "$RULES" ]; then
  echo "A rules file already exists:"; sed 's/^/  /' "$RULES"
  read -r -p "Replace it? (y/n) " a; [ "$a" = y ] || { echo "Left as it is."; exit 0; }
fi

# folders <dir>: visible subfolders, one per line, sorted; not the Almanac's own at the top.
folders() {
  local d="$1" n
  for n in "$d"/*/; do
    [ -d "$n" ] || continue
    n="${n%/}"; n="${n##*/}"
    if [ "$d" = "$VAULT" ]; then case "$n" in Templates|Bases|Views) continue ;; esac; fi
    printf '%s\n' "$n"
  done | LC_ALL=C sort
}
# pick <question> <list>: prints the chosen line of the list, or nothing for none.
pick() {
  local q="$1" list="$2" n a
  n=$(printf '%s\n' "$list" | grep -c .)
  while true; do
    read -r -p "$q (number, or Enter for none) " a
    [ -z "$a" ] && return 0
    if [[ "$a" =~ ^[0-9]+$ ]] && [ "$a" -ge 1 ] && [ "$a" -le "$n" ]; then printf '%s\n' "$list" | sed -n "${a}p"; return 0; fi
    echo "  Type a number from 1 to $n, or just press Enter." >&2
  done
}
show() { printf '%s\n' "$1" | awk '{ printf "  %2d. %s\n", NR, $0 }'; }

TOP="$(folders "$VAULT")"
INBOX=; PROJECTS=; REFERENCE=; ARCHIVE=; PREFIX=
if [ -n "$TOP" ]; then
  echo; echo "Top-level folders:"; show "$TOP"; echo
  INBOX="$(pick 'Inbox folder (its notes become Seeds)' "$TOP")"
  PROJECTS="$(pick 'Projects folder (each subfolder becomes a Shoot)' "$TOP")"
  REFERENCE="$(pick 'Reference folder (its notes become References)' "$TOP")"
fi
if [ -n "$REFERENCE" ]; then
  SUBS="$(folders "$VAULT/$REFERENCE")"
  if [ -n "$SUBS" ]; then
    echo; echo "Folders inside $REFERENCE:"; show "$SUBS"
    ARCHIVE="$(pick 'Folder of finished plans (its notes become Done Shoots)' "$SUBS")"
  fi
fi

# Dotted prefixes of root notes: "Area.Health" gives "Area."; "A.B.Health" gives "A.B.".
PREFIXES="$(for f in "$VAULT"/*.md; do [ -f "$f" ] || continue; b="${f##*/}"; b="${b%.md}"
  case "$b" in ?*.?*) printf '%s.\n' "${b%.*}" ;; esac; done | LC_ALL=C sort | uniq -c | awk '{ c=$1; $1=""; sub(/^ /,""); print $0 "\t" c }')"
if [ -n "$PREFIXES" ]; then
  echo; echo "Notes in the top folder whose names start with a dotted prefix:"
  printf '%s\n' "$PREFIXES" | awk -F'\t' '{ printf "  %2d. %s  (%s notes)\n", NR, $1, $2 }'
  PREFIX="$(pick 'Prefix that marks areas of your life (they become Trees)' "$(printf '%s\n' "$PREFIXES" | cut -f1)")"
fi

if [ -n "$INBOX$PROJECTS$REFERENCE" ]; then
  dup="$(printf '%s\n' "$INBOX" "$PROJECTS" "$REFERENCE" | grep . | sort | uniq -d)"
  [ -z "$dup" ] || { echo "Stopping: the same folder was picked twice. Run it again."; exit 1; }
fi

mkdir -p "$VAULT/.almanac"
{
  echo "# Written by write-adopt-rules (SPEC.md section 17.2 says what each rule does)"
  echo "seeds /"
  [ -n "$INBOX" ] && echo "seeds $INBOX"
  [ -n "$PROJECTS" ] && echo "projects $PROJECTS"
  [ -n "$REFERENCE" ] && echo "reference $REFERENCE"
  [ -n "$ARCHIVE" ] && echo "done-shoots $REFERENCE/$ARCHIVE"
  [ -n "$PREFIX" ] && echo "tree-prefix $PREFIX"
} > "$RULES"

echo; echo "Wrote $RULES:"; sed 's/^/  /' "$RULES"
LEFT="$(printf '%s\n' "$TOP" | grep -vxF -e "$INBOX" -e "$PROJECTS" -e "$REFERENCE" | grep . | paste -sd, - | sed 's/,/, /g')"
[ -z "$TOP" ] || [ -z "$LEFT" ] || { echo; echo "No rule covers these folders, so adoption leaves them exactly as they are: $LEFT"; }
echo; echo "Next: the dry run (check-2.2.sh --dry-run adopt) checks these rules against the vault."
