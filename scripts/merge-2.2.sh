#!/bin/bash
# Almanac: copy every note of a 2.2 vault (for example one used to try the Almanac out) into an
# adopted vault (SPEC.md §17.4). Never moves, never overwrites: a name already taken arrives as
# "<name> (merged)", with a "Merge clash - <name>" Seed to sort by hand.
#
#   ./merge-2.2.sh "/path/to/adopted vault" --source "/path/to/source vault"                 dry run
#   ./merge-2.2.sh "/path/to/adopted vault" --source "/path/to/source vault" --apply         y, a backup, then merge
#   ./merge-2.2.sh "/path/to/adopted vault" --source "/path/to/source vault" --rehearsal --apply
#
# Run it from the repo checkout. The source is never changed. Logs go to "<vault>-almanac-logs/".
# Close Obsidian before --apply. The work is done by lib/AlmanacMerge.pm; merge-2.2.ps1 is the
# Windows version and follows the same rules.

DIR="$(cd "$(dirname "$0")" && pwd)"
exec perl -I"$DIR/lib" -MAlmanacMerge -e 'exit AlmanacMerge::main(@ARGV)' -- "$DIR" "$@"
