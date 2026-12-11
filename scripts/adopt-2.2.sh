#!/bin/bash
# Almanac: adopt a vault of plain notes onto 2.2, following the rules file in the vault
# (.almanac/adopt-rules.txt). SPEC.md §17.3 says exactly what it does; SETUP.md says how to use it.
#
#   ./adopt-2.2.sh "/path/to/vault"                        dry run: the full report, nothing changed
#   ./adopt-2.2.sh "/path/to/vault" --rehearsal --apply    copy to "<vault>-rehearsal-<date>", adopt the copy
#   ./adopt-2.2.sh "/path/to/vault" --apply                y, a full backup, then adopt the vault in place
#
# Run it from the repo checkout: it installs the Almanac's files from ../vault.
# Logs go to "<vault>-almanac-logs/" next to the vault. Close Obsidian before --apply.
# The work is done by lib/AlmanacAdopt.pm (Perl, which ships with macOS); adopt-2.2.ps1 is the
# Windows version and follows the same rules.

DIR="$(cd "$(dirname "$0")" && pwd)"
exec perl -I"$DIR/lib" -MAlmanacAdopt -e 'exit AlmanacAdopt::main(@ARGV)' -- "$DIR" "$@"
