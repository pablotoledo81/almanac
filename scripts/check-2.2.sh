#!/bin/bash
# Almanac: check a 2.2 vault after adopt-2.2, merge-2.2 or a migration (SPEC.md §17.5). Read-only.
#
#   ./check-2.2.sh "/path/to/vault" --before "/path/to/backup or source" --log "/path/to/the tool's log"   checks a to i
#   ./check-2.2.sh "/path/to/vault"                                         checks b, d, f, h and i only
#   ./check-2.2.sh "/path/to/vault" --dry-run adopt                         the adopt dry run changes nothing (and a rerun stops)
#   ./check-2.2.sh "/path/to/vault" --dry-run merge --source "/path/to/source vault"
#   ./check-2.2.sh "/path/to/vault" --restored --before "/path/to/backup"   after a restore: every file as the backup
#
# Prints, and logs to "<vault>-almanac-logs/", one line per check and per failure, then PASS or
# FAIL (n). Exits non-zero on a failure. The work is done by lib/AlmanacCheck.pm; check-2.2.ps1 is
# the Windows version and follows the same rules.

DIR="$(cd "$(dirname "$0")" && pwd)"
exec perl -I"$DIR/lib" -MAlmanacCheck -e 'exit AlmanacCheck::main(@ARGV)' -- "$DIR" "$@"
