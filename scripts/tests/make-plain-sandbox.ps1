# Almanac: build the generic sandboxes used to test adopt-2.2, merge-2.2 and check-2.2.
# (Windows PowerShell 5.1 or later.) The same files as make-plain-sandbox.sh, byte for byte.
#
#   powershell -ExecutionPolicy Bypass -File make-plain-sandbox.ps1 -Out "C:\path\to\empty folder"
#
# Makes, inside that folder:
#   Plain\        a vault of plain notes (made-up names) with an adoption rules file
#   Stops\<name>\ one small vault per reason adopt-2.2 stops before changing anything
#   Trial\        a 2.2 vault with notes of every kind and state, to merge into Plain once adopted

param([Parameter(Mandatory = $true)][string]$Out)
$ErrorActionPreference = 'Stop'

if ((Test-Path -LiteralPath $Out) -and @(Get-ChildItem -LiteralPath $Out -Force).Count -gt 0) { Write-Error "Stopping: $Out isn't empty."; exit 1 }
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$Out = (Resolve-Path -LiteralPath $Out).ProviderPath
$Repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$N = "`n"; $CRLF = "`r`n"; $BOM = [string][char]0xFEFF

# Put: write the content exactly, making folders as needed.
function Put([string]$Path, [string]$Content) {
  $dir = [System.IO.Path]::GetDirectoryName($Path)
  [System.IO.Directory]::CreateDirectory($dir) | Out-Null
  [System.IO.File]::WriteAllText($Path, $Content, $Utf8)
}
# Old: give a file an old modified date (2024-01-05 12:00, local time).
function Old([string]$Path) { [System.IO.File]::SetLastWriteTime($Path, (New-Object DateTime 2024, 1, 5, 12, 0, 0)) }
function J([string[]]$Lines) { return ($Lines -join $N) }
function L([string[]]$Lines) { return (($Lines -join $N) + $N) }
function CopyTree([string]$From, [string]$To) {
  [System.IO.Directory]::CreateDirectory($To) | Out-Null
  foreach ($d in [System.IO.Directory]::GetDirectories($From)) { CopyTree $d (Join-Path $To ([System.IO.Path]::GetFileName($d))) }
  foreach ($f in [System.IO.Directory]::GetFiles($From)) {
    $name = [System.IO.Path]::GetFileName($f)
    if ($name -ne '.gitkeep') { [System.IO.File]::Copy($f, (Join-Path $To $name)) }
  }
}

# ---------------------------------------------------------------------------
# Plain: the vault to adopt.
# ---------------------------------------------------------------------------
$P = Join-Path $Out 'Plain'
Put "$P/.obsidian/core-plugins.json" (J '[', '  "file-explorer",', '  "global-search",', '  "daily-notes",', '  "sync"', ']')
Put "$P/.obsidian/app.json" (J '{', '  "promptDelete": false,', '  "newFileLocation": "root"', '}')
Put "$P/.obsidian/appearance.json" (J '{', '  "theme": "obsidian",', '  "cssTheme": "",', '  "enabledCssSnippets": [', '    "my-tweaks"', '  ]', '}')
Put "$P/.obsidian/bookmarks.json" (J '{', '  "items": [', '    {', '      "type": "file",', '      "ctime": 1700000000000,', '      "path": "Welcome.md"', '    }', '  ]', '}')
Put "$P/.obsidian/snippets/my-tweaks.css" (L 'body { --my-gap: 4px; }')
Put "$P/.almanac/adopt-rules.txt" (L '# Rules for this sandbox (generic names)', 'seeds /', 'seeds Inbox', 'reference Reference', 'done-shoots Reference/Archive', 'projects Projects', 'tree-prefix Area.')

Put "$P/Welcome.md" (L 'Start here.', '', 'Areas: [[Area.Health]], [[Area.Health|my health]] and [[area.garden#Beds]].', 'The plumber: [[Inbox/Call the plumber]]. Recipes: [[Recipes]].', '', '![[diagram.png]]')
Put "$P/Area.Health.md" (L 'Sleep, food, moving.')
Put "$P/Area.Garden.md" (L '## Beds', 'Three raised beds.')
Old "$P/Area.Garden.md"
Put "$P/Area.Kitchen.md" (L 'Everything about the kitchen.')
Put "$P/area.travel.md" (L 'Trips and places.')
Put "$P/Area notes.md" (L 'Looks like an area, but has no dot.')
Put "$P/Topic.Books.md" (L 'A dotted name with another prefix.')
Put "$P/Area.Money.md" ($BOM + (L 'Budget and savings.'))
Put "$P/diagram.png" (L 'not really a picture')

Put "$P/Inbox/Call the plumber.md" (L 'Leaking tap.')
Put "$P/Inbox/Ideas.md" (L 'Some ideas.')
Put "$P/Projects/Repaint shed.md" (L 'Green, probably.')
Put "$P/Projects/Kitchen/quotes.md" (L 'Three quotes so far.')
Put "$P/Projects/Kitchen/Ideas.md" (L 'Kitchen ideas.')
Put "$P/Projects/Kitchen/plan.pdf" (L 'not really a pdf')
Put "$P/Projects/Kitchen/Drawings/sketch notes.md" (L 'Rough sketches.')
Put "$P/Projects/Holiday/packing.md" (L '- passport', '- charger')
Put "$P/Reference/Recipes.md" (L '---', 'tags:', '  - food', '---', 'Soup, bread.')
Put "$P/Reference/crlf list.md" ('First line' + $CRLF + 'Second line' + $CRLF)
Put "$P/Reference/Bread/Sourdough.md" (L 'Starter, flour, water.')
Put "$P/Reference/Archive/Old plan.md" (L 'A plan that was finished.')
Put "$P/Scratch/loose.md" (L 'Not covered by any rule. See [[Area.Health]].')

# ---------------------------------------------------------------------------
# Stops: one vault per reason to stop.
# ---------------------------------------------------------------------------
function Base([string]$V) {
  Put "$V/.obsidian/app.json" '{}'
  Put "$V/.almanac/adopt-rules.txt" (L 'seeds /')
  Put "$V/Note.md" (L 'A note.')
}
$S = Join-Path $Out 'Stops'
Base "$S/no-obsidian"; Remove-Item -LiteralPath "$S/no-obsidian/.obsidian" -Recurse -Force
Base "$S/second-config"; Put "$S/second-config/.obsidian-phone/app.json" '{}'
Base "$S/no-rules"; Remove-Item -LiteralPath "$S/no-rules/.almanac/adopt-rules.txt" -Force
Base "$S/bad-line"; Put "$S/bad-line/.almanac/adopt-rules.txt" (L 'seeds /', 'inbox Inbox')
Base "$S/missing-folder"; Put "$S/missing-folder/.almanac/adopt-rules.txt" (L 'seeds /', 'seeds Inbox')
Base "$S/run-record"; Put "$S/run-record/Reference/Adopted - 2025-05-05.md" (L 'An old run record.')
Base "$S/run-log"; Put "$S/run-log-almanac-logs/adopt-apply-20250505-120000.log" (L '# adopt-2.2 apply')
Base "$S/types-clash"; Put "$S/types-clash/.obsidian/types.json" (J '{', '  "types": {', '    "Related": "text"', '  }', '}')
Base "$S/templates-folder"; Put "$S/templates-folder/.obsidian/templates.json" (J '{', '  "folder": "Snippets"', '}')
Base "$S/install-differs"; Put "$S/install-differs/Templates/Tree.md" (L 'My own tree template.')
Base "$S/shoot-taken"; Put "$S/shoot-taken/.almanac/adopt-rules.txt" (L 'seeds /', 'projects Projects')
Put "$S/shoot-taken/Projects/Garden/beds.md" (L 'Beds.'); Put "$S/shoot-taken/Garden.md" (L 'A note called Garden.')
Base "$S/has-type"; Put "$S/has-type/Note.md" (L '---', 'type: meeting', '---', 'A note with a type already.')
Base "$S/dup-shoot"; Put "$S/dup-shoot/.almanac/adopt-rules.txt" (L 'seeds /', 'projects Work', 'projects Home')
Put "$S/dup-shoot/Work/Garden/a.md" (L 'A.'); Put "$S/dup-shoot/Home/Garden/b.md" (L 'B.')
Base "$S/has-state"; Put "$S/has-state/.almanac/adopt-rules.txt" (L 'seeds /', 'reference Reference')
Put "$S/has-state/Reference/List.md" (L '---', 'state: Active', '---', 'A list.')
Base "$S/has-related"; Put "$S/has-related/.almanac/adopt-rules.txt" (L 'seeds /', 'projects Projects')
Put "$S/has-related/Projects/Garden/beds.md" (L '---', 'related: "[[Somewhere]]"', '---', 'Beds.')
Base "$S/leftover-exists"; Put "$S/leftover-exists/Seeds/Files left over from adoption.md" (L 'Mine.')
Base "$S/dup-rule"; Put "$S/dup-rule/.almanac/adopt-rules.txt" (L 'seeds /', 'seeds Inbox', 'reference Inbox'); Put "$S/dup-rule/Inbox/x.md" (L 'X.')
Base "$S/hidden-rule"; Put "$S/hidden-rule/.almanac/adopt-rules.txt" (L 'seeds /', 'seeds .stuff')
Base "$S/not-utf8"; Put "$S/not-utf8/.almanac/adopt-rules.txt" (L 'seeds /', 'reference Reference')
[System.IO.Directory]::CreateDirectory("$S/not-utf8/Reference") | Out-Null
[System.IO.File]::WriteAllBytes("$S/not-utf8/Reference/Latin.md", [byte[]](0x63, 0x61, 0x66, 0xE9, 0x0A))
Base "$S/bad-json"; Put "$S/bad-json/.obsidian/app.json" '{ "promptDelete": '

# ---------------------------------------------------------------------------
# Trial: a 2.2 vault to merge into Plain once adopted.
# ---------------------------------------------------------------------------
$T = Join-Path $Out 'Trial'
CopyTree (Join-Path $Repo 'vault') $T
Put "$T/.obsidian/appearance.json" (J '{', '  "cssTheme": "Some Community Theme",', '  "enabledCssSnippets": [', '    "hide-templates",', '    "hide-bases",', '    "almanac-ledger",', '    "almanac-icons-plants"', '  ]', '}')
function Tree($Name, $State, $Text) {
  Put "$T/Trees/$Name.md" (L '---', 'type: tree', 'related:', "state: $State", 'visit_due:', 'created: 2025-02-01', 'cssclasses:', '  - alm-tree', '---', '![[Header.base#Header|no-toolbar alm-header]]', '', $Text, '', '## Open leaves', '![[Leaves.base#On this Tree|no-toolbar]]', '', '## Shoots', '![[Shoots.base#On this Tree|no-toolbar]]', '', '## Related trees', '![[Trees.base#Related Trees|no-toolbar]]')
}
function Shoot($Name, $For, $State, $Done) {
  Put "$T/Shoots/$Name.md" (L '---', 'type: shoot', 'related:', "  - `"[[$For]]`"", "state: $State", 'visit_due:', 'created: 2025-03-01', "done: $Done", 'cssclasses:', '  - alm-shoot', '---', '![[Header.base#Header|no-toolbar alm-header]]', '', 'A trial shoot.', '', '## Leaves', '![[Leaves.base#On this Shoot|no-toolbar]]', '', '## Related', '![[Related.base#Named here|no-toolbar]]')
}
function Leaf($Name, $For, $State, $Done) {
  Put "$T/Leaves/$Name.md" (L '---', 'type: leaf', 'related:', "  - `"[[$For]]`"", "state: $State", 'visit_due:', 'created: 2025-04-01', "done: $Done", 'cssclasses:', '  - alm-leaf', '---', '![[Header.base#Header|no-toolbar alm-header]]', '', 'A trial leaf.', '', '## Related', '![[Related.base#Named here|no-toolbar]]')
}
Tree 'Health' 'Thirsty' 'A Tree with the same name as one adoption makes.'
Tree 'Hobbies' 'Healthy' 'Painting and music.'
Tree 'Old club' 'Pruned' 'Let go.'
Shoot 'Kitchen' 'Health' 'Active' ''
Shoot 'Paint the fence' 'Hobbies' 'Done' '2025-06-01'
Shoot 'Learn a language' 'Hobbies' 'Dormant' ''
Leaf 'Buy brushes' 'Paint the fence' 'Done' '2025-05-20'
Leaf 'Book a lesson' 'Learn a language' 'Waiting' ''
Leaf 'Join a choir' 'Hobbies' 'Pruned' '2025-07-01'
Leaf 'Call the plumber' 'Kitchen' 'Active' ''
Put "$T/Reference/Recipes.md" (L '---', 'type: reference', '---', 'Trial recipes, with a picture: ![[photo.jpg]]')
Put "$T/Reference/Tide times.md" ('---' + $CRLF + 'type: reference' + $CRLF + '---' + $CRLF + 'A CRLF note.' + $CRLF)
Put "$T/Seeds/Ideas.md" (L 'Trial ideas. See [[Health]] and [[Kitchen]].')
Put "$T/Seeds/Quiet thought.md" (L 'Something to sort.')
Put "$T/photo.jpg" (L 'not really a photo')
Put "$T/.trash/Deleted note.md" (L 'In the trash.')
