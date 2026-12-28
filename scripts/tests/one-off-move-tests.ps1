# Tests for one-off-move.ps1: each builds a made-up 2.2 vault, runs the whole script on it
# as a command, then compares the files and the log. (Windows PowerShell 5.1 or later.)
#
#   powershell -ExecutionPolicy Bypass -File one-off-move-tests.ps1
#
# Prints a line for each failure and a summary, and exits with 1 if anything failed.
# Creation dates can only be set on Windows, so those checks are skipped anywhere else.
# This file is plain ASCII, because PowerShell 5.1 misreads anything else without a byte-order mark.

$ErrorActionPreference = 'Stop'
$Script = Join-Path (Split-Path -Parent $PSScriptRoot) 'one-off-move.ps1'
$Shell = (Get-Process -Id $PID).Path
$OnWindows = $env:OS -eq 'Windows_NT'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('almanac-tests-' + [guid]::NewGuid().ToString('N'))
$script:Pass = 0; $script:Fail = 0; $script:Test = ''

# ---------------------------------------------------------------------------
# Checks
# ---------------------------------------------------------------------------
function Test([string]$Name) { $script:Test = $Name }
function Check([bool]$Ok, [string]$What) {
  if ($Ok) { $script:Pass++ } else { $script:Fail++; Write-Output "FAIL [$script:Test] $What" }
}
function Same([string]$Got, [string]$Want, [string]$What) {
  Check ($Got -ceq $Want) "$What`n--- expected`n$Want`n--- got`n$Got`n---"
}

# ---------------------------------------------------------------------------
# Made-up vaults
# ---------------------------------------------------------------------------
function Text([string[]]$Lines) { return ($Lines -join "`n") + "`n" }
function PathIn([string]$Vault, [string]$Rel) { return [System.IO.Path]::Combine($Vault, $Rel.Replace('/', [System.IO.Path]::DirectorySeparatorChar)) }
function Put([string]$Vault, [string]$Rel, [string]$Content) {
  $p = PathIn $Vault $Rel
  [System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($p)) | Out-Null
  [System.IO.File]::WriteAllText($p, $Content, $Utf8)
  # Modified on 5 March 2024, and created the day after, as a copied file can be.
  [System.IO.File]::SetLastWriteTime($p, [datetime]'2024-03-05T12:00:00')
  if ($OnWindows) { [System.IO.File]::SetCreationTime($p, [datetime]'2024-03-06T12:00:00') }
}
function Get([string]$Vault, [string]$Rel) { return [System.IO.File]::ReadAllText((PathIn $Vault $Rel), $Utf8) }

# With any byte-order mark, which Get drops.
function Get-Raw([string]$Vault, [string]$Rel) { return $Utf8.GetString([System.IO.File]::ReadAllBytes((PathIn $Vault $Rel))) }

# The notes as the 2.2.3 templates make them.
$OldTree = Text '---', 'type: tree', 'related:', 'state: Healthy', 'visit_due:', 'created: 2025-01-02', 'cssclasses:', '  - alm-tree', '---', '',
  '![[Header.base#Header|no-toolbar alm-header]]', '', '## Open leaves', '![[Leaves.base#On this Tree|no-toolbar]]', '',
  '## Shoots', '![[Shoots.base#On this Tree|no-toolbar]]', '', '## Related trees', '![[Trees.base#Related Trees|no-toolbar]]'
$OldShoot = Text '---', 'type: shoot', 'related:', 'state: Active', 'visit_due:', 'created: 2025-01-02', 'done:', 'cssclasses:', '  - alm-shoot', '---', '',
  '![[Header.base#Header|no-toolbar alm-header]]', '', '## Leaves', '![[Leaves.base#On this Shoot|no-toolbar]]', '',
  '## Related', '![[Related.base#Named here|no-toolbar]]'
$OldLeaf = Text '---', 'type: leaf', 'related:', 'state: Active', 'visit_due:', 'created: 2025-01-02', 'done:', 'cssclasses:', '  - alm-leaf', '---', '',
  '![[Header.base#Header|no-toolbar alm-header]]', '', '## Related', '![[Related.base#Named here|no-toolbar]]'
$OldReference = Text '---', 'type: reference', '---'

# The same notes after the move. The body is the one in the new Seed template.
$NewBody = '', '![[Header.base#Header|no-toolbar alm-header]]', '## Description', '', '', '## Related', '![[Related.base#Related|no-toolbar alm-subgroups alm-related]]'
$NewTree = Text ('---', 'type: tree', 'related:', 'state: Healthy', 'visit_due:', 'created: 2025-01-02', 'cssclasses:', '  - alm-note', '---' + $NewBody)
$NewShoot = Text ('---', 'type: shoot', 'related:', 'state: Active', 'visit_due:', 'created: 2025-01-02', 'done:', 'cssclasses:', '  - alm-note', '---' + $NewBody)
$NewLeaf = Text ('---', 'type: leaf', 'related:', 'state: Active', 'visit_due:', 'created: 2025-01-02', 'done:', 'cssclasses:', '  - alm-note', '---' + $NewBody)
$NewReference = Text ('---', 'type: reference', 'related:', 'visit_due:', 'created: 2024-03-05', 'cssclasses:', '  - alm-note', '---' + $NewBody)
$NewSeedTop = '---', 'related:', 'visit_due:', 'created: 2024-03-05', 'cssclasses:', '  - alm-note', '---'
$NewEmptySeed = Text ($NewSeedTop + $NewBody)
$OldSeed = Text 'Could catch rain from the shed roof.', '', '- how big?', '- where does it drain?'
$NewSeed = Text ($NewSeedTop + '', '![[Header.base#Header|no-toolbar alm-header]]', '## Description',
  'Could catch rain from the shed roof.', '', '- how big?', '- where does it drain?', '',
  '## Related', '![[Related.base#Related|no-toolbar alm-subgroups alm-related]]')

# The pieces, for notes that people have written in.
$H = '![[Header.base#Header|no-toolbar alm-header]]'
$R = '![[Related.base#Related|no-toolbar alm-subgroups alm-related]]'
$OldRelated = '![[Related.base#Named here|no-toolbar]]'
$ShootLeaves = '![[Leaves.base#On this Shoot|no-toolbar]]'
$TreeLeaves = '![[Leaves.base#On this Tree|no-toolbar]]'
$TreeShoots = '![[Shoots.base#On this Tree|no-toolbar]]'
$TreeTrees = '![[Trees.base#Related Trees|no-toolbar]]'
function Top([string]$Note) { $l = $Note.Split("`n"); return $l[0..([array]::IndexOf($l, '---', 1))] }
$TreeTop = Top $OldTree; $ShootTop = Top $OldShoot; $LeafTop = Top $OldLeaf
$NewTreeTop = Top $NewTree; $NewShootTop = Top $NewShoot; $NewLeafTop = Top $NewLeaf; $NewReferenceTop = Top $NewReference

# A vault in a folder of its own, so that a backup next to it is easy to find.
$script:VaultCount = 0
function New-Vault {
  $script:VaultCount++
  $v = Join-Path (Join-Path $Tmp "$script:VaultCount") 'Sandbox'
  Put $v '.obsidian/app.json' "{}`n"
  Put $v 'Trees/Garden.md' $OldTree
  Put $v 'Shoots/Build raised beds.md' $OldShoot
  Put $v 'Leaves/Buy cheese.md' $OldLeaf
  Put $v 'Reference/Planting calendar.md' $OldReference
  Put $v 'Seeds/Water butt.md' $OldSeed
  Put $v 'Seeds/New idea.md' ''
  return $v
}

# Whatever is next to the vault: its backups.
function Get-Beside([string]$Vault) { Get-ChildItem -LiteralPath (Split-Path -Parent $Vault) | Where-Object { $_.FullName -ne $Vault } }

# Every file under a folder, one per line: its path, a tab, and its hash.
function Get-Files([string]$Root) {
  $rows = @(Get-ChildItem -LiteralPath $Root -Recurse -Force -File | ForEach-Object {
      $_.FullName.Substring($Root.Length + 1).Replace('\', '/') + "`t" + (Get-FileHash -LiteralPath $_.FullName).Hash })
  [array]::Sort($rows, [System.StringComparer]::Ordinal)
  return $rows -join "`n"
}

# Every file's dates, except the logs': created and modified, or one of them.
function Get-Dates([string]$Root, [string]$Only = '') {
  $rows = @(Get-ChildItem -LiteralPath $Root -Recurse -Force -File | ForEach-Object {
      $rel = $_.FullName.Substring($Root.Length + 1).Replace('\', '/')
      if ($rel -like '.almanac/*') { return }
      $row = $rel
      if ($OnWindows) { $row += "`t" + $_.CreationTimeUtc.ToString('s') }
      if ($Only -ne 'Created') { $row += "`t" + $_.LastWriteTimeUtc.ToString('s') }
      $row })
  [array]::Sort($rows, [System.StringComparer]::Ordinal)
  return $rows -join "`n"
}

# ---------------------------------------------------------------------------
# Reading the log
# ---------------------------------------------------------------------------
function Get-LogFiles([string]$Vault) {
  $dir = PathIn $Vault '.almanac/logs'
  if (Test-Path -LiteralPath $dir) { Get-ChildItem -LiteralPath $dir -File | Sort-Object LastWriteTimeUtc, Name }
}
# The newest log.
function Get-Log([string]$Vault) {
  $f = @(Get-LogFiles $Vault)
  if ($f.Count -eq 0) { return '' }
  return [System.IO.File]::ReadAllText($f[-1].FullName, $Utf8)
}
# The indented lines under one heading in a log.
function Get-Section([string]$Log, [string]$Heading) {
  $on = $false
  $rows = foreach ($l in $Log -split "`n") {
    if ($l -ceq $Heading) { $on = $true } elseif ($on -and $l.StartsWith('    ')) { $l.Substring(4) } else { $on = $false }
  }
  return @($rows) -join "`n"
}
# What a log says about one note, apart from the lines added and removed.
function Get-Notes([string]$Log, [string]$Heading) {
  return @((Get-Section $Log $Heading) -split "`n" | Where-Object { $_ -and $_ -cnotmatch '^[-+] ' }) -join "`n"
}
# The notes a log lists under a word such as CHANGED.
function Get-Changes([string]$Log, [string]$Word) {
  return @($Log -split "`n" | Where-Object { $_.StartsWith("$Word ", [StringComparison]::Ordinal) } | ForEach-Object { $_.Substring($Word.Length + 1) }) -join "`n"
}

# ---------------------------------------------------------------------------
# Running the script
# ---------------------------------------------------------------------------
function Run([string]$Vault, [string[]]$More = @()) {
  $ErrorActionPreference = 'Continue'   # 5.1 turns a command's error output into errors
  $out = & $Shell -NoProfile -ExecutionPolicy Bypass -File $Script -Vault $Vault @More 2>&1
  $script:Code = $LASTEXITCODE
  $script:Out = ($out | ForEach-Object { "$_" }) -join "`n"
}

try {
  # -------------------------------------------------------------------------
  Test 'every kind, straight from the templates'
  $v = New-Vault
  Run $v @('-Apply')
  Same $script:Code 0 "exit code ($script:Out)"
  Same (Get $v 'Trees/Garden.md') $NewTree 'Tree'
  Same (Get $v 'Shoots/Build raised beds.md') $NewShoot 'Shoot'
  Same (Get $v 'Leaves/Buy cheese.md') $NewLeaf 'Leaf'
  Same (Get $v 'Reference/Planting calendar.md') $NewReference 'Reference'
  Same (Get $v 'Seeds/Water butt.md') $NewSeed 'Seed with writing'
  Same (Get $v 'Seeds/New idea.md') $NewEmptySeed 'empty Seed'

  # -------------------------------------------------------------------------
  Test 'where writing sits'
  $v = New-Vault
  $want = [ordered]@{}; $says = @{}
  function Case([string]$Rel, [string]$Before, [string]$After, [string]$Log = '') { Put $v $Rel $Before; $want[$Rel] = $After; $says[$Rel] = $Log }

  Case 'Leaves/Above the header.md' (Text ($LeafTop + 'Needs a washer.', '', 'Half inch.', '', $H, '', '## Related', $OldRelated)) `
    (Text ($NewLeafTop + '', $H, '## Description', 'Needs a washer.', '', 'Half inch.', '', '## Related', $R))
  Case 'Leaves/Below the header.md' (Text ($LeafTop + '', $H, 'Needs a washer.', '', '## Related', $OldRelated)) `
    (Text ($NewLeafTop + '', $H, '## Description', 'Needs a washer.', '', '## Related', $R))
  Case 'Leaves/Under Related.md' ($OldLeaf + "Needs a washer.`n") `
    (Text ($NewLeafTop + '', $H, '## Description', 'Needs a washer.', '', '## Related', $R)) 'moved the text under ## Related to the end of your writing'
  Case 'Trees/Everywhere.md' (Text ($TreeTop + 'one', $H, 'two', '## Open leaves', 'three', $TreeLeaves, 'four', '', '## Shoots', $TreeShoots, '',
      '## Related trees', 'five', $TreeTrees, '', '- six', '  - seven', '', '### Eight', 'nine', '## Goals', 'ten')) `
    (Text ($NewTreeTop + '', $H, '## Description', 'one', '', 'two', '## Open leaves', 'three', '', 'four', '', '## Goals', 'ten', '',
      'five', '', '- six', '  - seven', '', '### Eight', 'nine', '', '## Related', $R)) (@(
      'kept ## Open leaves, as you wrote under it', 'moved the text under ## Related trees to the end of your writing') -join "`n")
  Case 'Shoots/Under a list.md' (Text ($ShootTop + '', $H, '', '## Leaves', $ShootLeaves, '', 'Ask next door.', '', '## Related', $OldRelated)) `
    (Text ($NewShootTop + '', $H, '## Description', '## Leaves', '', 'Ask next door.', '', '## Related', $R)) 'kept ## Leaves, as you wrote under it'
  Case 'Reference/Sowing.md' (Text '---', 'type: reference', '---', 'Beans in May.') `
    (Text ($NewReferenceTop + '', $H, '## Description', 'Beans in May.', '', '## Related', $R))

  # Headings.
  Case 'Shoots/Description first.md' (Text ($ShootTop + '', $H, '', '## Description', 'Two beds.', '', '## Leaves', $ShootLeaves, '', '## Related', $OldRelated)) `
    (Text ($NewShootTop + '', $H, '## Description', 'Two beds.', '', '## Related', $R))
  Case 'Shoots/Description further down.md' (Text ($ShootTop + 'Two beds.', $H, '', '## Leaves', $ShootLeaves, '', '## Related', $OldRelated, '', '## Description', 'By the shed.')) `
    (Text ($NewShootTop + '', $H, '', 'Two beds.', '', '## Description', 'By the shed.', '', '## Related', $R))
  Case 'Trees/Old layout.md' ($OldTree + (Text '', '## North Stars', '%% The direction this area of life is growing in. Not goals with an end: those are Shoots. %%', '',
      '## Goals', '', '## Pain points', 'Slugs.', '', '## Notes', '', '## Links', '')) `
    (Text ($NewTreeTop + '', $H, '## Description', '## North Stars', '%% The direction this area of life is growing in. Not goals with an end: those are Shoots. %%', '',
      '## Goals', '', '## Pain points', 'Slugs.', '', '## Notes', '', '## Links', '', '## Related', $R))
  $two = 'kept your own ## Related, so the note now has two'
  Case 'Leaves/Own Related.md' (Text ($LeafTop + '', $H, '', '## Related', 'My own links.', '', '## Related', $OldRelated)) `
    (Text ($NewLeafTop + '', $H, '## Description', '## Related', 'My own links.', '', '## Related', $R)) $two
  Case 'Trees/Own Related.md' ($OldTree + (Text '', '## Related')) `
    (Text ($NewTreeTop + '', $H, '## Description', '## Related', '', '## Related', $R)) $two
  Case 'Trees/Own names.md' (Text ($TreeTop + '', $H, '', '## To do', $TreeLeaves, '', '## Shoots', '', '## Related trees', $TreeTrees)) `
    (Text ($NewTreeTop + '', $H, '## Description', '## To do', '', '## Shoots', '', '## Related', $R))
  Case 'Seeds/Own headings.md' (Text 'Some text.', '## Description', '', '## Related', 'More text.') `
    (Text ($NewSeedTop + '', $H, '', 'Some text.', '## Description', '', '## Related', 'More text.', '', '## Related', $R)) $two

  # Repeats.
  $body = (Text '', $H, '', '## Related', $OldRelated)
  Case 'Leaves/Applied twice.md' ($OldLeaf + $body) $NewLeaf
  Case 'Leaves/Applied twice with writing.md' ($OldLeaf + "First.`n" + $body + "Second.`n") `
    (Text ($NewLeafTop + '', $H, '## Description', 'First.', '', 'Second.', '', '## Related', $R)) (@(
      'moved the text under ## Related to the end of your writing', 'moved the text under ## Related to the end of your writing') -join "`n")
  Case 'Shoots/Was a Leaf.md' (Text '---', 'type: shoot', 'related:', '  - "[[Garden]]"', 'state: Active', 'visit_due:', 'created: 2025-01-02', 'done:', 'cssclasses:',
      '  - alm-leaf', '  - wide', '  - alm-shoot', '---', '', $H, '', 'Bigger than it looked.', '', '## Related', $OldRelated, '',
      $H, '', '## Leaves', $ShootLeaves, '', '## Related', $OldRelated) `
    (Text '---', 'type: shoot', 'related:', '  - "[[Garden]]"', 'state: Active', 'visit_due:', 'created: 2025-01-02', 'done:', 'cssclasses:',
      '  - alm-note', '  - wide', '---', '', $H, '## Description', 'Bigger than it looked.', '', '## Related', $R)
  Case 'Leaves/New and old.md' (Text ($NewLeafTop + '', $H, '## Description', 'Half inch.', '', '## Related', $R, '', $H, '', '## Related', $OldRelated)) `
    (Text ($NewLeafTop + '', $H, '## Description', 'Half inch.', '', '## Related', $R))

  # Filled-in properties.
  $filled = '---', 'type: leaf', 'related:', '  - "[[Garden]]"', '  - "[[Build raised beds]]"', 'state: Done', 'visit_due: 2025-02-03', 'created: 2024-11-30',
    'done: 2025-01-20', 'cssclasses:', '  - alm-leaf', 'tags:', '  - shopping', 'cost: 12', '---'
  Case 'Leaves/Filled in.md' (Text ($filled + '', $H, '', '## Related', $OldRelated)) `
    (Text (($filled -creplace 'alm-leaf', 'alm-note') + '', $H, '## Description', '', '', '## Related', $R))
  Case 'Trees/Cooking.md' $OldTree.Replace('Healthy', 'Thirsty').Replace('related:', 'related: "[[Home]]"') $NewTree.Replace('Healthy', 'Thirsty').Replace('related:', 'related: "[[Home]]"')
  Case 'Leaves/Tagged.md' $OldLeaf.Replace('done:', "done:`ntags:`n  - alm-leaf") $NewLeaf.Replace('done:', "done:`ntags:`n  - alm-leaf")
  Case 'Projects/Templates/Tree.md' $OldTree $NewTree
  Case 'Projects/Views/Bases/Leaf.md' $OldLeaf $NewLeaf

  # Text that only looks like a known line.
  $inside = 'left an old list as it was, inside a code block or a comment'
  $code = '```', $H, '## Related', $OldRelated, '```', '~~~~md', '```', '## Description', '~~~', $R, '~~~~', '- ```', '  code', '  ```'
  Case 'Leaves/Code.md' (Text ($LeafTop + '', $H, '', '## Related', $OldRelated, '', 'How it looked:', '' + $code)) `
    (Text ($NewLeafTop + '', $H, '## Description', 'How it looked:', '' + $code + '', '## Related', $R)) "moved the text under ## Related to the end of your writing`n$inside"
  Case 'Shoots/Code under a list.md' (Text ($ShootTop + '', $H, '', '## Leaves', $ShootLeaves, '```', '## Not a heading', $ShootLeaves, '```', '## Related', $OldRelated)) `
    (Text ($NewShootTop + '', $H, '## Description', '## Leaves', '', '```', '## Not a heading', $ShootLeaves, '```', '', '## Related', $R)) "kept ## Leaves, as you wrote under it`n$inside"
  Case 'Seeds/Code.md' (Text (@('Try this:') + $code)) (Text ($NewSeedTop + '', $H, '## Description', 'Try this:' + $code + '', '## Related', $R)) $inside
  $almost = "Like $OldRelated in a line", "> $OldRelated", "- $OldRelated", "    $OldRelated", '![[Related.base#Named here]]', '### Related', '## Related notes'
  Case 'Seeds/Almost.md' (Text $almost) (Text ($NewSeedTop + '', $H, '## Description' + $almost + '', '## Related', $R))
  $comment = '%%', '## Related', $OldRelated, '%%', '<!--', $H, '-->', 'Use `%%` to hide text, or `<!--`.'
  Case 'Leaves/Comments.md' (Text ($LeafTop + $comment + $H, '', '## Related', $OldRelated)) `
    (Text ($NewLeafTop + '', $H, '## Description' + $comment + '', '## Related', $R)) $inside

  Run $v
  $log = Get-Log $v
  foreach ($rel in $want.Keys) { Same (Get-Notes $log "WOULD CHANGE $rel") $says[$rel] "the dry run on $rel" }
  Run $v @('-Apply')
  Same $script:Code 0 "exit code ($script:Out)"
  $log = Get-Log $v
  foreach ($rel in $want.Keys) {
    Same (Get $v $rel) $want[$rel] $rel
    Same (Get-Notes $log "CHANGED $rel") $says[$rel] "the log on $rel"
  }
  Run $v @('-Apply')
  Same (Get-Changes (Get-Log $v) 'CHANGED') '' 'a second run changes nothing'
  foreach ($rel in $want.Keys) { Same (Get $v $rel) $want[$rel] "$rel after a second run" }

  # -------------------------------------------------------------------------
  Test 'no writing is lost, and it stays in order'
  # A numbered line in every gap of every template, once and applied twice. Those numbered from 500
  # sit under the old Related or Related trees, so they come out after all the others.
  $v = New-Vault
  $numbered = [ordered]@{}
  foreach ($kind in 'Tree', 'Shoot', 'Leaf') {
    $top = Get-Variable "${kind}Top" -ValueOnly
    $old = (Get-Variable "Old$kind" -ValueOnly).TrimEnd("`n").Split("`n") | Select-Object -Skip $top.Count
    foreach ($times in 1, 2) {
      $n = 100; $under = 500; $lines = @("line $n")
      foreach ($l in @($old) * $times) {
        $lines += $l
        if ($l -clike '## Related*') { $late = $true } elseif ($l -ceq $H -or $l -clike '## *') { $late = $false }
        if ($late) { $under++; $lines += "line $under" } else { $n++; $lines += "line $n" }
      }
      $late = $false
      $numbered["Mixed/$kind $times.md"] = @(100..$n) + @(501..$under) | ForEach-Object { "line $_" }
      Put $v "Mixed/$kind $times.md" (Text ($top + $lines))
    }
  }
  Run $v @('-Apply')
  foreach ($rel in $numbered.Keys) {
    $got = (Get $v $rel).Split("`n")
    Same (($got | Where-Object { $_ -cmatch '^line ' }) -join "`n") ($numbered[$rel] -join "`n") $rel
    Same @($got | Where-Object { $_ -ceq $H }).Count 1 "one header in $rel"
    Same @($got | Where-Object { $_ -ceq $R }).Count 1 "one Related list in $rel"
    Same @($got | Where-Object { $_ -ceq '## Related' }).Count 1 "one Related heading in $rel"
  }

  # -------------------------------------------------------------------------
  Test 'notes to leave alone'
  $v = New-Vault
  $alone = [ordered]@{
    'Welcome.md'                    = Text 'No type, and not in Seeds.'
    'Journal/2025-01-02.md'         = Text '---', 'mood: fine', '---', 'No type here either.'
    'Meetings/Allotment.md'         = Text '---', 'type: meeting', '---', 'Someone else''s type.'
    'Seeds/Half sorted.md'          = Text '---', 'visit_due: 2025-02-03', '---', 'Has properties already.'
    'Leaves/No created.md'          = $OldLeaf.Replace("created: 2025-01-02`n", '')
    'Leaves/Blank created.md'       = $OldLeaf.Replace('created: 2025-01-02', 'created:')
    'Leaves/No class.md'            = $OldLeaf.Replace("cssclasses:`n  - alm-leaf`n", '')
    'Leaves/Class on one line.md'   = $OldLeaf.Replace("cssclasses:`n  - alm-leaf", 'cssclasses: [alm-leaf, wide]')
    'Leaves/Property twice.md'      = $OldLeaf.Replace('done:', "done:`ndone: 2025-01-20")
    'Leaves/Odd property.md'        = $OldLeaf.Replace('done:', "done:`nnot a property")
    'Leaves/Never closed.md'        = Text '---', 'type: leaf', 'related:', 'Needs a washer.'
    'Leaves/Open code.md'           = $OldLeaf + (Text '```', 'Half inch.')
    'Leaves/Open tildes.md'         = $OldLeaf + (Text '~~~~', 'Half inch.', '~~~', '```')
    'Seeds/Open code.md'            = Text 'Try this:', '```js', 'go()', '``` not the end'
    'Seeds/Open code in a list.md'  = Text '- Try this:', '    ```', '    go()'
    'Seeds/Open comment.md'         = Text 'Try this.', '%%', 'or not'
    'Seeds/Windows.md'              = "One line.`r`nAnother.`r`n"
  }
  foreach ($rel in $alone.Keys) { Put $v $rel $alone[$rel] }
  [System.IO.File]::WriteAllBytes((PathIn $v 'Seeds/Not text.md'), [byte[]](0x63, 0x61, 0x66, 0xE9))
  $skipped = 'Templates/Tree.md', 'Templates/Layouts/Layout.md', 'Views/Home.md', 'Bases/Note.md', '.obsidian/Note.md', '.trash/Garden.md', '.almanac/Note.md', '.git/Note.md',
    'Old/.obsidian/Note.md', 'Old/.trash/Note.md', 'Old/.git/Note.md'
  foreach ($rel in $skipped) { Put $v $rel $OldTree }
  Run $v @('-Apply')
  Same $script:Code 0 "exit code ($script:Out)"
  foreach ($rel in $alone.Keys) { Same (Get $v $rel) $alone[$rel] $rel }
  foreach ($rel in $skipped) { Same (Get $v $rel) $OldTree $rel }
  Check ([System.IO.File]::ReadAllBytes((PathIn $v 'Seeds/Not text.md')).Count -eq 4) 'a note that is not UTF-8'
  $log = Get-Log $v
  foreach ($rel in @($alone.Keys) + 'Seeds/Not text.md') { Check ($log -cmatch "(?m)^LEFT $([regex]::Escape($rel)): \S") "the log lists $rel" }
  foreach ($rel in 'Leaves/Open code.md', 'Leaves/Open tildes.md', 'Seeds/Open code.md', 'Seeds/Open code in a list.md') {
    Check ($log.Contains("LEFT ${rel}: ends in an unclosed code block")) "the log says why it left $rel"
  }
  Check ($log.Contains('LEFT Seeds/Open comment.md: ends in an unclosed comment')) 'the log says why it left an open comment'
  foreach ($rel in $skipped) { Check (-not $log.Contains($rel)) "the log doesn't list $rel" }
  Same (Get $v 'Trees/Garden.md') $NewTree 'the other notes still move'

  # -------------------------------------------------------------------------
  Test 'dry run'
  $v = New-Vault
  Put $v 'Welcome.md' 'Hello'
  $before = Get-Files $v
  Run $v
  Same $script:Code 0 "exit code ($script:Out)"
  $logs = @(Get-LogFiles $v)
  Same $logs.Count 1 'one log'
  Check ($logs[0].Name -like '*dry-run*') 'the log file is named as a dry run'
  $log = Get-Log $v
  Check ($log -cmatch '(?m)^DRY RUN') 'the log is marked as a dry run'
  [System.IO.Directory]::Delete((PathIn $v '.almanac'), $true)
  Same (Get-Files $v) $before 'nothing but the log is written'
  Same @(Get-Beside $v).Count 0 'nothing is written next to the vault'
  Same (Get-Section $log 'WOULD CHANGE Trees/Garden.md') (@(
      '-   - alm-tree', '- ## Open leaves', '- ![[Leaves.base#On this Tree|no-toolbar]]', '- ## Shoots', '- ![[Shoots.base#On this Tree|no-toolbar]]',
      '- ## Related trees', '- ![[Trees.base#Related Trees|no-toolbar]]', '+   - alm-note', '+ ## Description', '+ ## Related',
      '+ ![[Related.base#Related|no-toolbar alm-subgroups alm-related]]') -join "`n") 'every change to a Tree'
  Same (Get-Section $log 'WOULD CHANGE Reference/Planting calendar.md') (@(
      '+ related:', '+ visit_due:', '+ created: 2024-03-05', '+ cssclasses:', '+   - alm-note', '+ ![[Header.base#Header|no-toolbar alm-header]]',
      '+ ## Description', '+ ## Related', '+ ![[Related.base#Related|no-toolbar alm-subgroups alm-related]]') -join "`n") 'every change to a Reference, with its date'
  $dry = Get-Changes $log 'WOULD CHANGE'
  Same $dry (@('Leaves/Buy cheese.md', 'Reference/Planting calendar.md', 'Seeds/New idea.md', 'Seeds/Water butt.md', 'Shoots/Build raised beds.md', 'Trees/Garden.md') -join "`n") 'every note that would change'

  # -------------------------------------------------------------------------
  Test 'the log matches what changed'
  Run $v @('-Apply')
  $log = Get-Log $v
  Check ($log -cnotmatch 'DRY RUN|WOULD') 'not marked as a dry run'
  $after = Get-Files $v
  $changed = @(($after -split "`n") | Where-Object { $_ -notlike '.almanac/*' -and ($before -split "`n") -cnotcontains $_ } | ForEach-Object { ($_ -split "`t")[0] })
  Same (Get-Changes $log 'CHANGED') ($changed -join "`n") 'the notes in the log are the ones that changed'
  Same (Get-Changes $log 'CHANGED') $dry 'the same notes as the dry run'

  # -------------------------------------------------------------------------
  Test 'a second run changes nothing'
  $files = Get-Files $v
  $beside = @(Get-Beside $v).Count
  Run $v @('-Apply')
  Same $script:Code 0 "exit code ($script:Out)"
  $log = Get-Log $v
  Same (Get-Changes $log 'CHANGED') '' 'the log lists no changes'
  Check ($log.Contains('LEFT Trees/Garden.md: already on the new layout')) 'the log says why'
  Same ((((Get-Files $v) -split "`n") | Where-Object { $_ -notlike '.almanac/*' }) -join "`n") (($files -split "`n" | Where-Object { $_ -notlike '.almanac/*' }) -join "`n") 'every file is the same'
  Same @(Get-Beside $v).Count $beside 'no second backup, as there was nothing to change'

  # -------------------------------------------------------------------------
  Test 'a byte-order mark'
  $v = New-Vault
  $marked = [string][char]0xFEFF
  Put $v 'Seeds/Marked.md' ($marked + 'Text.')
  Put $v 'Trees/Marked.md' ($marked + $OldTree)
  Run $v @('-Apply')
  Same (Get-Raw $v 'Seeds/Marked.md') ($marked + 'Text.') 'a Seed is left alone'
  Same (Get-Raw $v 'Trees/Marked.md') ($marked + $OldTree) 'a Tree is left alone'
  Check ((Get-Log $v) -cmatch '(?m)^LEFT Trees/Marked\.md: .*byte-order mark') 'the log says why'

  # -------------------------------------------------------------------------
  Test 'backup next to the vault'
  $v = New-Vault
  Put $v 'Photos/pond.png' 'not really a photo'
  [System.IO.Directory]::CreateDirectory((PathIn $v 'Trees/Empty folder')) | Out-Null
  $before = Get-Files $v; $dates = Get-Dates $v
  Run $v @('-Apply')
  $backups = @(Get-Beside $v)
  Same $backups.Count 1 'one backup'
  Check ($backups[0].Name -cmatch '^Sandbox-backup-\d{8}-\d{6}$') "named with the date and time: $($backups[0].Name)"
  Same (Get-Files $backups[0].FullName) $before 'the backup matches the original'
  Same (Get-Dates $backups[0].FullName) $dates 'so do its dates'
  Check (Test-Path -LiteralPath (PathIn $backups[0].FullName 'Trees/Empty folder')) 'empty folders are backed up too'
  Check ((Get-Log $v).Contains("Backup: $($backups[0].FullName)")) 'the log says where it is'
  Same (Get $v 'Trees/Garden.md') $NewTree 'the notes move'

  # -------------------------------------------------------------------------
  Test 'backup in a chosen folder'
  $v = New-Vault
  $before = Get-Files $v
  $chosen = Join-Path $Tmp 'My backups'
  [System.IO.Directory]::CreateDirectory($chosen) | Out-Null
  Run $v @('-Apply', '-BackupFolder', $chosen)
  Same $script:Code 0 "exit code ($script:Out)"
  $backups = @(Get-ChildItem -LiteralPath $chosen)
  Same $backups.Count 1 'one backup'
  Same (Get-Files $backups[0].FullName) $before 'it matches the original'
  Same @(Get-Beside $v).Count 0 'nothing is written next to the vault'

  # -------------------------------------------------------------------------
  Test 'no backup, no changes'
  $v = New-Vault
  Put $v 'Photos/pond.png' 'not really a photo'
  $before = Get-Files $v
  foreach ($bad in $v, (PathIn $v 'Reference'), (Join-Path $Tmp 'No such folder'), (PathIn $v 'Trees/Garden.md')) {
    Run $v @('-Apply', '-BackupFolder', $bad)
    Same $script:Code 1 "exit code for $bad"
    Same (Get-Files $v) $before "nothing changes for $bad"
  }
  # A file another app has locked can't be copied.
  $lock = [System.IO.File]::Open((PathIn $v 'Photos/pond.png'), 'Open', 'ReadWrite', 'None')
  try { Run $v @('-Apply') } finally { $lock.Dispose() }
  Same $script:Code 1 'exit code when a file is locked'
  Check ($script:Out.Contains('Nothing was changed')) "it says so: $script:Out"
  Same (Get-Files $v) $before 'nothing changes when a file is locked'

  # -------------------------------------------------------------------------
  Test 'a chosen folder that is a link into the vault'
  $v = New-Vault
  $before = Get-Files $v
  $alias = Join-Path $Tmp 'Alias'
  New-Item -ItemType $(if ($OnWindows) { 'Junction' } else { 'SymbolicLink' }) -Path $alias -Value (PathIn $v 'Reference') | Out-Null
  Run $v @('-Apply', '-BackupFolder', $alias)
  Same $script:Code 1 'exit code'
  Check ($script:Out.Contains('inside the vault')) "it says why: $script:Out"
  Same (Get-Files $v) $before 'nothing changes'
  Same @(Get-ChildItem -LiteralPath (PathIn $v 'Reference')).Count 1 'no empty backup is left behind'
  [System.IO.Directory]::Delete($alias)

  # -------------------------------------------------------------------------
  Test 'a note that cannot be read'
  $v = New-Vault
  $lock = [System.IO.File]::Open((PathIn $v 'Trees/Garden.md'), 'Open', 'ReadWrite', 'None')
  try { Run $v } finally { $lock.Dispose() }
  Same $script:Code 0 "exit code ($script:Out)"
  Check ((Get-Log $v) -cmatch '(?m)^LEFT Trees/Garden\.md: \S') 'the log lists it'
  Check ((Get-Log $v).Contains('WOULD CHANGE Leaves/Buy cheese.md')) 'the other notes are still worked out'

  # -------------------------------------------------------------------------
  if ($OnWindows) {
    Test 'creation dates'
    $v = New-Vault
    $p = PathIn $v 'Seeds/Water butt.md'
    [System.IO.File]::SetCreationTime($p, [datetime]'2023-07-08T12:00:00')
    $dates = Get-Dates $v 'Created'
    Run $v @('-Apply')
    Same (Get-Dates $v 'Created') $dates 'each file keeps its creation date'
    Same (Get $v 'Seeds/Water butt.md') $NewSeed.Replace('2024-03-05', '2023-07-08') 'created earlier than modified'

    Test 'a note that cannot be written'
    $v = New-Vault
    $p = PathIn $v 'Trees/Garden.md'
    [System.IO.File]::SetAttributes($p, 'ReadOnly')
    Run $v @('-Apply')
    [System.IO.File]::SetAttributes($p, 'Normal')
    Same $script:Code 1 'exit code'
    Same (Get $v 'Trees/Garden.md') $OldTree 'it stays as it was'
    Check ((Get-Log $v) -cmatch '(?m)^FAILED Trees/Garden\.md: \S') 'the log lists it'
    Same (Get $v 'Shoots/Build raised beds.md') $NewShoot 'the other notes still move'
    foreach ($b in Get-ChildItem -LiteralPath (Split-Path -Parent $v) -Recurse -File) { $b.IsReadOnly = $false }
  }
} finally {
  if (Test-Path -LiteralPath $Tmp) { Remove-Item -LiteralPath $Tmp -Recurse -Force }
}

Write-Output "$script:Pass passed, $script:Fail failed (PowerShell $($PSVersionTable.PSVersion))"
if ($script:Fail) { exit 1 }
