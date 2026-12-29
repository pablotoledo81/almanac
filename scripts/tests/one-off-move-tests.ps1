# Tests for one-off-move.ps1, then for one-off-update.ps1: each builds a made-up 2.2 vault, runs the whole script on it
# as a command, then compares the files and the log. (Windows PowerShell 5.1 or later.)
#
#   powershell -ExecutionPolicy Bypass -File one-off-move-tests.ps1
#
# Prints a line for each failure and a summary, and exits with 1 if anything failed.
# Creation dates can only be set on Windows, so those checks are skipped anywhere else.
# This file is plain ASCII, because PowerShell 5.1 misreads anything else without a byte-order mark.

$ErrorActionPreference = 'Stop'
$Script = Join-Path (Split-Path -Parent $PSScriptRoot) 'one-off-move.ps1'
$UpdateScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'one-off-update.ps1'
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
# Exactly the same. PowerShell's own -ceq ignores byte-order marks, and calls two ways of writing an accent equal.
function Same([string]$Got, [string]$Want, [string]$What) {
  Check ([string]::Equals($Got, $Want, [StringComparison]::Ordinal)) "$What`n--- expected`n$Want`n--- got`n$Got`n---"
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

# One note in $v, before and after, and what the log says about it. Test-Cases then runs the script on them all.
function Case([string]$Rel, [string]$Before, [string]$After, [string]$Log = '') { Put $v $Rel $Before; $want[$Rel] = $After; $says[$Rel] = $Log }
function Get-Sorted([string[]]$Rows) { [array]::Sort($Rows, [System.StringComparer]::Ordinal); return $Rows -join "`n" }
function Test-Cases {
  Run $v
  $log = Get-Log $v
  foreach ($rel in $want.Keys) {
    Check ((Get-Changes $log 'WOULD CHANGE').Split("`n") -ccontains $rel) "the dry run lists $rel"
    Same (Get-Notes $log "WOULD CHANGE $rel") $says[$rel] "the dry run on $rel"
  }
  Same (Get-Sorted (Get-Changes $log 'CHECK').Split("`n")) (Get-Sorted $checks) 'the values to check, in the dry run'
  Run $v @('-Apply')
  Same $script:Code 0 "exit code ($script:Out)"
  $log = Get-Log $v
  Same (Get-Sorted (Get-Changes $log 'CHECK').Split("`n")) (Get-Sorted $checks) 'the values to check'
  foreach ($rel in $want.Keys) {
    Same (Get-Raw $v $rel) $want[$rel] $rel
    Same (Get-Notes $log "CHANGED $rel") $says[$rel] "the log on $rel"
  }
  Run $v @('-Apply')
  Same (Get-Changes (Get-Log $v) 'CHANGED') '' 'a second run changes nothing'
  foreach ($rel in $want.Keys) { Same (Get-Raw $v $rel) $want[$rel] "$rel after a second run" }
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
  $want = [ordered]@{}; $says = @{}; $checks = @()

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
      '## Goals', '', '## Pain points', 'Slugs.', '', '## Questions', '', '## Notes', '', '## Links', '')) `
    (Text ($NewTreeTop + '', $H, '## Description', '## North Stars', '%% The direction this area of life is growing in. Not goals with an end: those are Shoots. %%', '',
      '## Goals', '', '## Pain points', 'Slugs.', '', '## Questions', '', '## Notes', '', '## Links', '', '## Related', $R))
  Case 'Shoots/Old layout.md' ($OldShoot + (Text '', '## Goals', '', '## Questions', 'How deep?', '', '## Links')) `
    (Text ($NewShootTop + '', $H, '## Description', '## Goals', '', '## Questions', 'How deep?', '', '## Links', '', '## Related', $R))
  Case 'Leaves/Old layout.md' ($OldLeaf + (Text '', '## Links')) (Text ($NewLeafTop + '', $H, '## Description', '## Links', '', '## Related', $R))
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

  Case 'Leaves/New twice.md' (Text ($NewLeafTop + '', $H, '## Description', 'Half inch.', '', '## Related', $R, '', $H, '', '## Related', $R)) `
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

  Test-Cases

  # -------------------------------------------------------------------------
  Test 'awkward properties'
  $v = New-Vault
  $want = [ordered]@{}; $says = @{}; $checks = @()

  # Missing ones go at the end.
  Case 'Trees/Only a type.md' (Text '---', 'type: tree', '---') (Text ('---', 'type: tree', 'related:', 'visit_due:', 'created: 2024-03-05', 'cssclasses:', '  - alm-note', '---' + $NewBody))
  Case 'Trees/No last line ending.md' "---`ntype: tree`n---" (Text ('---', 'type: tree', 'related:', 'visit_due:', 'created: 2024-03-05', 'cssclasses:', '  - alm-note', '---' + $NewBody))
  Case 'Leaves/No related.md' $OldLeaf.Replace("related:`n", '') $NewLeaf.Replace("related:`n", '').Replace("  - alm-note`n", "  - alm-note`nrelated:`n")
  Case 'Leaves/No visit_due.md' $OldLeaf.Replace("visit_due:`n", '') $NewLeaf.Replace("visit_due:`n", '').Replace("  - alm-note`n", "  - alm-note`nvisit_due:`n")
  Case 'Leaves/No created.md' $OldLeaf.Replace("created: 2025-01-02`n", '') $NewLeaf.Replace("created: 2025-01-02`n", '').Replace("  - alm-note`n", "  - alm-note`ncreated: 2024-03-05`n")
  Case 'Seeds/Half sorted.md' (Text '---', 'visit_due: 2025-02-03', 'mood: fine', '---', 'Has properties already.') `
    (Text '---', 'visit_due: 2025-02-03', 'mood: fine', 'related:', 'created: 2024-03-05', 'cssclasses:', '  - alm-note', '---', '', $H, '## Description', 'Has properties already.', '', '## Related', $R)
  Case 'Seeds/Empty properties.md' (Text '---', '---', 'Nothing set.') (Text ($NewSeedTop + '', $H, '## Description', 'Nothing set.', '', '## Related', $R))
  Case 'Seeds/Unknown type.md' (Text '---', 'type: meeting', '---') (Text ('---', 'type: meeting', 'related:', 'visit_due:', 'created: 2024-03-05', 'cssclasses:', '  - alm-note', '---' + $NewBody))

  # A blank created is filled in where it is.
  $filledIn = $NewLeaf.Replace('2025-01-02', '2024-03-05')
  Case 'Leaves/Blank created.md' $OldLeaf.Replace('created: 2025-01-02', 'created:') $filledIn
  Case 'Leaves/Spaces for created.md' $OldLeaf.Replace('created: 2025-01-02', 'created:   ') $filledIn
  Case 'Leaves/Quotes for created.md' $OldLeaf.Replace('created: 2025-01-02', 'created: ""') $filledIn
  Case 'Leaves/Null created.md' $OldLeaf.Replace('created: 2025-01-02', 'created: null') $filledIn
  Case 'Leaves/Capital null created.md' $OldLeaf.Replace('created: 2025-01-02', 'created: NULL') $filledIn
  Case 'Leaves/Comment for created.md' $OldLeaf.Replace('created: 2025-01-02', 'created: # not sure') $filledIn.Replace('created: 2024-03-05', 'created: 2024-03-05 # not sure')
  Case 'Leaves/Odd created.md' $OldLeaf.Replace('2025-01-02', 'last spring') $NewLeaf.Replace('2025-01-02', 'last spring')

  # Classes.
  $list = "cssclasses:`n  - alm-leaf"; $newList = "cssclasses:`n  - alm-note"
  Case 'Leaves/No class.md' $OldLeaf.Replace("$list`n", '') $NewLeaf
  Case 'Leaves/Blank class.md' $OldLeaf.Replace($list, 'cssclasses:') $NewLeaf
  Case 'Leaves/Other class.md' $OldLeaf.Replace($list, "cssclasses:`n- wide`n- `"tall`"`ncost: 12") $NewLeaf.Replace($newList, "cssclasses:`n- wide`n- `"tall`"`n- alm-note`ncost: 12")
  Case 'Leaves/Quoted class.md' $OldLeaf.Replace($list, "cssclasses:`n  - `"alm-leaf`"`n  - wide") $NewLeaf.Replace($newList, "cssclasses:`n  - alm-note`n  - wide")
  foreach ($c in @(
      @('Line', 'alm-leaf', 'alm-note'), @('Line in quotes', '"alm-leaf"', 'alm-note'), @('Line of two', 'wide alm-leaf', '[wide, alm-note]'),
      @('Line without ours', 'wide', '[wide, alm-note]'), @('Brackets', '[alm-leaf, wide]', '[alm-note, wide]'), @('Brackets and quotes', '["wide", "alm-leaf"]', '["wide", alm-note]'),
      @('Brackets without ours', '[wide, tall]', '[wide, tall, alm-note]'), @('Empty brackets', '[]', '[alm-note]'), @('Brackets of two', '[alm-leaf, wide, alm-shoot]', '[alm-note, wide]'),
      @('Almost ours', 'alm-leafy', '[alm-leafy, alm-note]'), @('Ours already', '[wide, "alm-note"]', '[wide, "alm-note"]'))) {
    Case "Leaves/$($c[0]).md" $OldLeaf.Replace($list, "cssclasses: $($c[1])") $NewLeaf.Replace($newList, "cssclasses: $($c[2])")
  }

  # Everything else in the properties stays, however it's written.
  $extra = 'done:', '', '# My own', 'link: https://example.com/a?b=c#d', 'time: 10:30', 'title: "Beds: a plan"', "quote: 'it''s fine'", 'aliases: [beds, "raised: beds"]', 'summary: |', '  Two beds: one long.',
    '', '  One short.', 'long: goes on', '  and on', 'Mood: "[[Fine]]"', 'two words: yes', 'parts:', '  - name: plank', '    size: 2m', '    path: "C:\\beds"', '  -', '  - plain' -join "`n"
  Case 'Leaves/Extra properties.md' $OldLeaf.Replace('done:', $extra) $NewLeaf.Replace('done:', $extra)
  foreach ($link in @(@('One line', ' "[[Garden]]"'), @('Bracketed', ' ["[[Garden]]", "[[Home|the house]]"]'), @('Bare', ' [[Garden]]'), @('No indent', "`n- `"[[Garden]]`""))) {
    Case "Trees/Related $($link[0]).md" $OldTree.Replace('related:', "related:$($link[1])") $NewTree.Replace('related:', "related:$($link[1])")
  }
  # Names that PowerShell's own dictionaries use.
  foreach ($name in 'Values', 'Keys', 'Count', 'Item') {
    Case "Trees/Property called $name.md" $OldTree.Replace('state:', "${name}: honesty`nstate:") $NewTree.Replace('state:', "${name}: honesty`nstate:")
  }
  # Values that move as they are, with a line in the log.
  $checks = @(
    'Trees/Only a type.md: no state', 'Trees/No last line ending.md: no state', 'Seeds/Unknown type.md: unknown type: meeting',
    "Leaves/Odd created.md: created isn't a date: last spring", "Trees/Related Bare.md: related has something that isn't a link in quotes: [[Garden]]")
  foreach ($c in @(
      @('Leaves/Sleepy.md', 'state: Active', 'state: Sleepy', "Sleepy isn't a state for this kind"), @('Leaves/Small state.md', 'state: Active', 'state: active', "active isn't a state for this kind"),
      @('Leaves/Tree state.md', 'state: Active', 'state: Healthy', "Healthy isn't a state for this kind"), @('Leaves/Blank state.md', 'state: Active', 'state:', 'no state'),
      @('Leaves/Odd visit.md', 'visit_due:', 'visit_due: 03/02/2025', "visit_due isn't a date: 03/02/2025"), @('Leaves/No such day.md', 'done:', 'done: 2025-02-30', "done isn't a date: 2025-02-30"),
      @('Leaves/Plain related.md', 'related:', "related:`n  - `"[[Garden]]`"`n  - Home", "related has something that isn't a link in quotes: Home"))) {
    Case $c[0] $OldLeaf.Replace($c[1], $c[2]) $NewLeaf.Replace($c[1], $c[2])
    $checks += "$($c[0]): $($c[3])"
  }
  foreach ($c in @(@('Quoted state', 'state: Active', 'state: "Dormant"'), @('State with a comment', 'state: Active', 'state: Waiting # on the shop'), @('Date and time', 'visit_due:', 'visit_due: 2025-02-03T10:00'), @('Quoted date', 'done:', 'done: "2025-02-03"'))) {
    Case "Leaves/$($c[0]).md" $OldLeaf.Replace($c[1], $c[2]) $NewLeaf.Replace($c[1], $c[2])
  }
  Case 'Trees/Quoted type.md' $OldTree.Replace('type: tree', 'type: "tree"') $NewTree.Replace('type: tree', 'type: "tree"')

  Test-Cases

  Test 'dates in the logs'
  foreach ($word in 'WOULD CHANGE', 'CHANGED') {
    $log = @(Get-LogFiles $v | ForEach-Object { [System.IO.File]::ReadAllText($_.FullName, $Utf8) } | Where-Object { $_ -cmatch "(?m)^$word " })[0]
    foreach ($rel in 'Leaves/No created.md', 'Leaves/Blank created.md', 'Seeds/Empty properties.md') {
      Check ((Get-Section $log "$word $rel").Split("`n") -ccontains '+ created: 2024-03-05') "$word lists the date for $rel"
    }
    Check (-not (Get-Section $log "$word Leaves/Odd created.md").Contains('+ created')) "$word lists no date where there was one"
  }

  # -------------------------------------------------------------------------
  Test 'awkward files'
  # Accents both ways: as one character, and as a letter and a mark. The emoji is a seedling.
  $cafe = 'Caf' + [char]0xE9; $cafe2 = 'Cafe' + [char]0x301; $seedling = [char]::ConvertFromUtf32(0x1F331)
  $mark = [string][char]0xFEFF
  $v = New-Vault
  $want = [ordered]@{}; $says = @{}; $checks = @()
  $words = "$cafe, $cafe2 and $seedling"
  $before = Text ($LeafTop + $words, $H, '', '## Related', $OldRelated)
  $after = Text ($NewLeafTop + '', $H, '## Description', $words, '', '## Related', $R)
  foreach ($name in "$cafe.md", "$seedling Sow.md", 'Two  spaces.md', 'Beds [old] (1).md', "It's 50% & more #1.md", '[a-z].md') { Case "Leaves/$name" $before $after }
  # A line of only an emoji, or only a character with no width, is still a line.
  $odd = $seedling, '', 'Text.', '', [string][char]0x200B
  Case 'Seeds/Odd lines.md' (Text $odd) (Text ($NewSeedTop + '', $H, '## Description' + $odd + '', '## Related', $R))
  Case "Projects/$cafe [$seedling]/Note.md" $before $after
  Case 'Leaves/Accents in properties.md' $before.Replace('related:', "related: `"[[$cafe2 $seedling]]`"") $after.Replace('related:', "related: `"[[$cafe2 $seedling]]`"")
  Case 'Leaves/Windows.md' $before.Replace("`n", "`r`n") $after.Replace("`n", "`r`n")
  Case 'Seeds/Windows.md' $OldSeed.Replace("`n", "`r`n") $NewSeed.Replace("`n", "`r`n")
  Case 'Leaves/Windows, no created.md' $OldLeaf.Replace('created: 2025-01-02', 'created:').Replace("`n", "`r`n") $filledIn.Replace("`n", "`r`n")
  Case 'Leaves/Marked.md' ($mark + $before) ($mark + $after)
  Case 'Seeds/Marked.md' ($mark + $OldSeed) ($mark + $NewSeed)
  Case 'Reference/Marked and Windows.md' ($mark + $OldReference.Replace("`n", "`r`n")) ($mark + $NewReference.Replace("`n", "`r`n"))
  Test-Cases
  Check (-not (Get-Log $v).Contains("`r")) 'the log has one kind of line ending'
  Check (-not (Get-Log $v).Contains($mark)) 'and no byte-order mark'

  Test 'an awkward vault name'
  $v = Join-Path (Join-Path $Tmp 'awkward') "My [old] $cafe $seedling"
  Put $v '.obsidian/app.json' '{}'
  Put $v 'Trees/Garden.md' $OldTree
  $before = Get-Files $v
  Run $v @('-Apply')
  Same $script:Code 0 "exit code ($script:Out)"
  Same (Get $v 'Trees/Garden.md') $NewTree 'the note moves'
  Same (Get-Files @(Get-Beside $v)[0].FullName) $before 'the backup matches the original'

  # -------------------------------------------------------------------------
  Test 'a run after an interrupted one'
  # Some notes moved and some not, with the new text of the next one half written.
  $v = New-Vault
  Put $v 'Leaves/Buy cheese.md' $NewLeaf
  Put $v 'Reference/Planting calendar.md' $NewReference
  Put $v '.almanac/one-off-move.tmp' $NewShoot.Substring(0, 40)
  Run $v @('-Apply')
  Same $script:Code 0 "exit code ($script:Out)"
  Same (Get-Changes (Get-Log $v) 'CHANGED') (@('Seeds/New idea.md', 'Seeds/Water butt.md', 'Shoots/Build raised beds.md', 'Trees/Garden.md') -join "`n") 'only the rest change'
  Same (Get $v 'Trees/Garden.md') $NewTree 'Tree'
  Same (Get $v 'Shoots/Build raised beds.md') $NewShoot 'Shoot'
  Same (Get $v 'Leaves/Buy cheese.md') $NewLeaf 'Leaf'
  Same (Get $v 'Reference/Planting calendar.md') $NewReference 'Reference'
  Same (Get $v 'Seeds/Water butt.md') $NewSeed 'Seed with writing'
  Same (Get $v 'Seeds/New idea.md') $NewEmptySeed 'empty Seed'
  Check (-not (Test-Path -LiteralPath (PathIn $v '.almanac/one-off-move.tmp'))) 'the half-written file is gone'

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
    'Meetings/Capital Type.md'      = Text '---', 'Type: meeting', '---', 'Someone else''s type.'
    'Leaves/Open code.md'           = $OldLeaf + (Text '```', 'Half inch.')
    'Leaves/Open tildes.md'         = $OldLeaf + (Text '~~~~', 'Half inch.', '~~~', '```')
    'Seeds/Open code.md'            = Text 'Try this:', '```js', 'go()', '``` not the end'
    'Seeds/Open code in a list.md'  = Text '- Try this:', '    ```', '    go()'
    'Seeds/Open comment.md'         = Text 'Try this.', '%%', 'or not'
    'Leaves/Mixed line endings.md'  = $OldLeaf + "Half inch.`r`n"
    'Seeds/Old Mac.md'              = "One line.`rAnother.`r"
  }
  # Properties that can't be read safely.
  $unsafe = [ordered]@{
    'Leaves/Property twice.md'      = $OldLeaf.Replace('done:', "done:`ndone: 2025-01-20")
    'Leaves/Odd property.md'        = $OldLeaf.Replace('done:', "done:`nnot a property")
    'Leaves/Never closed.md'        = Text '---', 'type: leaf', 'related:', 'Needs a washer.'
    'Leaves/Closed with a space.md' = $OldLeaf.Replace("---`n`n", "--- `n`n") + (Text 'Text.', '', '---', 'More.')
    'Leaves/Opened with a space.md' = '--- ' + $OldLeaf.Substring(3)
    'Seeds/Opened with a space.md'  = Text '---  ', 'mood: fine', '---', 'Text.'
    'Seeds/Two marks.md'            = [string][char]0xFEFF + [char]0xFEFF + (Text '---', 'mood: fine', '---')
    'Seeds/Only a line.md'          = Text '---', 'Not properties.', '---'
    'Seeds/A heading.md'            = Text '---', '# Not a comment', '', '---', 'Text.'
    'Leaves/Two colons.md'          = $OldLeaf.Replace('done:', "done:`ntitle: Beds: a plan")
    'Leaves/Open quote.md'          = $OldLeaf.Replace('done:', "done:`ntitle: `"Beds")
    'Leaves/Open bracket.md'        = $OldLeaf.Replace('done:', "done:`naliases: [beds, plot")
    'Leaves/Open quote in a list.md' = $OldLeaf.Replace('related:', "related:`n  - `"[[Garden]]")
    'Leaves/Two bare links.md'      = $OldLeaf.Replace('related:', 'related: [[Garden]], [[Home]]')
    'Leaves/Two colons further in.md' = $OldLeaf.Replace('done:', "done:`nsource:`n  title: Beds: a plan")
    'Leaves/Bad escape.md'          = $OldLeaf.Replace('done:', "done:`npath: `"C:\Gardens`"")
    'Leaves/Keys and a broken value.md' = $OldLeaf.Replace('done:', "done:`nKeys: shed`ntitle: Beds: a plan")
    'Leaves/At sign.md'             = $OldLeaf.Replace('done:', "done:`nwho: @someone")
    'Leaves/Tab.md'                 = $OldLeaf.Replace('  - alm-leaf', "`t- alm-leaf")
    'Leaves/Class with a comment.md' = $OldLeaf.Replace('- alm-leaf', '- alm-leaf # ours')
    'Leaves/Classes over lines.md'  = $OldLeaf.Replace("cssclasses:`n  - alm-leaf", "cssclasses: [`n  alm-leaf ]")
    'Leaves/Classes in braces.md'   = $OldLeaf.Replace("cssclasses:`n  - alm-leaf", 'cssclasses: {alm-leaf: wide}')
  }
  foreach ($rel in $unsafe.Keys) { $alone[$rel] = $unsafe[$rel] }
  # Capital letters in the wrong place: the note, and what the log says.
  $capitals = [ordered]@{
    'Trees/Capital kind.md'     = @($OldTree.Replace('type: tree', 'type: Tree'), 'type: Tree should be type: tree')
    'Trees/Capital type.md'     = @($OldTree.Replace('type: tree', 'Type: tree'), 'Type: tree should be type: tree')
    'Trees/Capital both.md'     = @($OldTree.Replace('type: tree', 'TYPE: "Tree"'), 'TYPE: "Tree" should be type: tree')
    'Trees/Capital Windows.md'  = @($OldTree.Replace('type: tree', 'Type: tree').Replace("`n", "`r`n"), 'Type: tree should be type: tree')
    'Seeds/Capital kind.md'     = @((Text '---', 'type: Leaf', '---', 'Text.'), 'type: Leaf should be type: leaf')
    'Seeds/Capital Created.md'  = @((Text '---', 'Created: 2025-01-02', '---', 'Text.'), 'Created should be created')
  }
  foreach ($name in 'Related', 'State', 'Visit_due', 'Created', 'Done', 'CSSclasses') {
    $capitals["Leaves/Capital $name.md"] = @(($OldLeaf -creplace "(?m)^$($name.ToLower()):", "${name}:"), "$name should be $($name.ToLower())")
  }
  foreach ($rel in $capitals.Keys) { $alone[$rel] = $capitals[$rel][0] }
  foreach ($rel in $alone.Keys) { Put $v $rel $alone[$rel] }
  [System.IO.File]::WriteAllBytes((PathIn $v 'Seeds/Not text.md'), [byte[]](0x63, 0x61, 0x66, 0xE9))
  [System.IO.File]::WriteAllBytes((PathIn $v 'Seeds/Wide text.md'), [System.Text.Encoding]::Unicode.GetBytes('cafe'))
  $skipped = 'Templates/Tree.md', 'Templates/Layouts/Layout.md', 'Views/Home.md', 'Bases/Note.md', '.obsidian/Note.md', '.trash/Garden.md', '.almanac/Note.md', '.git/Note.md',
    'Old/.obsidian/Note.md', 'Old/.trash/Note.md', 'Old/.git/Note.md'
  foreach ($rel in $skipped) { Put $v $rel $OldTree }
  Run $v @('-Apply')
  Same $script:Code 0 "exit code ($script:Out)"
  foreach ($rel in $alone.Keys) { Same (Get-Raw $v $rel) $alone[$rel] $rel }
  foreach ($rel in $skipped) { Same (Get $v $rel) $OldTree $rel }
  Check ([System.IO.File]::ReadAllBytes((PathIn $v 'Seeds/Not text.md')).Count -eq 4) 'a note that is not UTF-8'
  Check ([System.IO.File]::ReadAllBytes((PathIn $v 'Seeds/Wide text.md')).Count -eq 8) 'a note in UTF-16'
  $log = Get-Log $v
  $notOurs = 'Welcome.md', 'Journal/2025-01-02.md', 'Meetings/Allotment.md', 'Meetings/Capital Type.md'
  foreach ($rel in @($alone.Keys) + 'Seeds/Not text.md' + 'Seeds/Wide text.md') {
    $word = if ($notOurs -ccontains $rel) { 'LEFT' } else { 'SKIPPED' }
    Check ($log -cmatch "(?m)^$word $([regex]::Escape($rel)): \S") "the log lists $rel as $word"
  }
  foreach ($rel in 'Leaves/Open code.md', 'Leaves/Open tildes.md', 'Seeds/Open code.md', 'Seeds/Open code in a list.md') {
    Check ($log.Contains("SKIPPED ${rel}: ends in an unclosed code block")) "the log says why it left $rel"
  }
  foreach ($rel in $unsafe.Keys) { Check ($log -cmatch "(?m)^SKIPPED $([regex]::Escape($rel)): .*can't be read safely") "the log says $rel can't be read safely" }
  foreach ($rel in $capitals.Keys) { Check ($log.Contains("SKIPPED ${rel}: check the capital letters: $($capitals[$rel][1])`n")) "the log warns about the capital letters in $rel" }
  Check ($log.Contains('LEFT Meetings/Capital Type.md: no type')) 'no warning about a Type that is not ours'
  foreach ($rel in 'Leaves/Mixed line endings.md', 'Seeds/Old Mac.md') { Check ($log -cmatch "(?m)^SKIPPED $([regex]::Escape($rel)): .*line endings") "the log says why it left $rel" }
  Check ($log.Contains('SKIPPED Seeds/Open comment.md: ends in an unclosed comment')) 'the log says why it left an open comment'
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
  Test 'the log says how it went'
  function Get-Ending([string]$Vault) { $l = Get-Log $Vault; return $l.Substring([Math]::Max(0, $l.IndexOf("`nSUMMARY`n") + 1)) }
  $v = New-Vault
  Put $v 'Welcome.md' 'Hello'
  Put $v 'Journal/Monday.md' 'Rain.'
  Put $v 'Meetings/Allotment.md' (Text '---', 'type: meeting', '---')
  Put $v 'Templates/Tree.md' $OldTree
  Put $v 'Photos/pond.png' 'not really a photo'
  $middle = '  6 {0} (Trees 1, Shoots 1, Leaves 1, References 1, Seeds 2)', '  0 failed', '  0 skipped, so still to move', '  3 left alone, with nothing to do',
    '      2: no type, and not in Seeds', '      1: unknown type: meeting', '  1 not looked at, in folders the script passes over', '0 values to check', '0 links not followed'
  Run $v
  Same (Get-Ending $v) (Text (@('SUMMARY', '10 notes in the vault:') + ($middle -join "`n").Replace('{0}', 'would change') +
      'RESULT: READY. Nothing was changed. Run again with -Apply to change the notes.')) 'a clean dry run'
  Run $v @('-Apply')
  Same (Get-Ending $v) (Text (@('SUMMARY', '10 notes in the vault:') + ($middle -join "`n").Replace('{0}', 'changed') +
      'RESULT: WORKED. Every changed note was read back and is right.')) 'a clean run'
  Run $v @('-Apply')
  Check ((Get-Ending $v).EndsWith("`nRESULT: NOTHING TO DO. No notes are waiting to move.`n")) 'a second clean run'

  $v = New-Vault
  Put $v 'Leaves/Sleepy.md' $OldLeaf.Replace('Active', 'Sleepy')
  Put $v 'Leaves/Two colons.md' $OldLeaf.Replace('done:', "done:`ntitle: Beds: a plan")
  Run $v
  Check ((Get-Ending $v) -cmatch '(?m)^RESULT: READY, WITH 2 THINGS TO LOOK AT\. .*SKIPPED.*CHECK') 'a dry run with things to look at'
  Run $v @('-Apply')
  $log = Get-Log $v
  Check ($log -cmatch '(?m)^RESULT: WORKED, WITH 2 THINGS TO LOOK AT\. .*SKIPPED.*CHECK') 'a run with things to look at'
  Check ($log -cmatch "\nSKIPPED Leaves/Two colons\.md: .*\nCHECK Leaves/Sleepy\.md: .*\n\nSUMMARY\n") 'they are together, just above the summary'
  Run $v @('-Apply')
  Check ((Get-Log $v) -cmatch '(?m)^RESULT: NOTHING CHANGED, WITH 1 THING TO LOOK AT\. ') 'a second run still says what was skipped'

  # -------------------------------------------------------------------------
  Test 'a second run changes nothing'
  $v = New-Vault
  Run $v @('-Apply')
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
  Check ((Get-Log $v) -cmatch '(?m)^SKIPPED Trees/Garden\.md: \S') 'the log lists it'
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
    Check ((Get-Log $v) -cmatch "(?m)^RESULT: DIDN'T FULLY WORK\. 1 note failed") 'the result says so'
    Same (Get $v 'Shoots/Build raised beds.md') $NewShoot 'the other notes still move'
    foreach ($b in Get-ChildItem -LiteralPath (Split-Path -Parent $v) -Recurse -File) { $b.IsReadOnly = $false }
  }

  # =========================================================================
  # one-off-update.ps1: the vault's own files
  # =========================================================================
  # Made-up finished files, and a 2.2 vault whose notes have moved.
  $New = Join-Path $Tmp 'New [files]'
  $finished = 'Bases/Related.base', 'Bases/Due.base', 'Views/Home.md', 'Templates/Almanac/Seed.md', 'Templates/Almanac/Tree.md', '.obsidian/snippets/almanac-ledger.css'
  foreach ($rel in $finished) { Put $New $rel "new $rel" }
  foreach ($rel in '.obsidian/app.json', '.obsidian/bookmarks.json', 'Trees/.gitkeep') { Put $New $rel 'never copied' }
  $oldFiles = @('Tree', 'Shoot', 'Leaf', 'Reference', 'Healthy', 'Thirsty', 'Drowning', 'Active', 'Waiting', 'Dormant', 'Done', 'Pruned' | ForEach-Object { "Templates/$_.md" }) +
    @('Tree', 'Shoot', 'Leaf' | ForEach-Object { "Templates/Layouts/Layout - $_.md" }) + 'Views/Dormant.md'
  $bookmarks = Text '{', '  "items": [', '    { "type": "file", "ctime": 1, "path": "Views/Home.md" },', '    { "type": "file", "ctime": 2, "path": "Views/Dormant.md" },',
    '    { "type": "file", "ctime": 3, "path": "Views/Shed.md" }', '  ]', '}'
  $newBookmarks = Text '{', '  "items": [', '    { "type": "file", "ctime": 1, "path": "Views/Home.md" },', '    { "type": "file", "ctime": 3, "path": "Views/Shed.md" }', '  ]', '}'
  function New-MovedVault([switch]$NotMoved) {
    $v = New-Vault
    foreach ($rel in $oldFiles) { Put $v $rel "old $rel" }
    foreach ($rel in 'Bases/Related.base', 'Views/Home.md', '.obsidian/snippets/almanac-ledger.css') { Put $v $rel "old $rel" }
    Put $v 'Bases/Due.base' 'new Bases/Due.base'
    Put $v '.obsidian/bookmarks.json' $bookmarks
    # Someone's own.
    foreach ($rel in 'Bases/Mine.base', 'Views/Mine.md', 'Templates/Mine.md', '.obsidian/snippets/mine.css') { Put $v $rel "own $rel" }
    if (-not $NotMoved) { Run $v @('-Apply') }
    return $v
  }
  function Update([string]$Vault, [string[]]$More = @(), [string]$From = $New) {
    $ErrorActionPreference = 'Continue'
    $out = & $Shell -NoProfile -ExecutionPolicy Bypass -File $UpdateScript -Vault $Vault -New $From @More 2>&1
    $script:Code = $LASTEXITCODE
    $script:Out = ($out | ForEach-Object { "$_" }) -join "`n"
  }
  # Every file but the logs.
  function Get-VaultFiles([string]$Vault) { return (((Get-Files $Vault) -split "`n") | Where-Object { $_ -notlike '.almanac/*' }) -join "`n" }

  # -------------------------------------------------------------------------
  Test 'update: a dry run'
  $v = New-MovedVault
  $before = Get-VaultFiles $v
  Update $v
  Same $script:Code 0 "exit code ($script:Out)"
  Same (Get-VaultFiles $v) $before 'nothing changes'
  $dry = Get-Log $v
  Check ($dry.StartsWith('DRY RUN')) 'the log is marked as a dry run'
  Same (Get-Changes $dry 'WOULD ADD') (@('Templates/Almanac/Seed.md', 'Templates/Almanac/Tree.md') -join "`n") 'files it would add'
  Same (Get-Changes $dry 'WOULD REPLACE') (@('.obsidian/snippets/almanac-ledger.css', 'Bases/Related.base', 'Views/Home.md') -join "`n") 'files it would replace'
  Same (Get-Sorted (Get-Changes $dry 'WOULD DELETE').Split("`n")) (Get-Sorted ($oldFiles + 'the Dormant bookmark')) 'what it would delete'
  Check ($dry -cmatch '(?m)^RESULT: READY\. ') 'the result'

  Test 'update: the real thing'
  $rest = ((Get-VaultFiles $v) -split "`n") | Where-Object { $_ -match '^(Trees|Shoots|Leaves|Reference|Seeds)/|[Mm]ine\.|app\.json' }
  Update $v @('-Apply')
  Same $script:Code 0 "exit code ($script:Out)"
  $log = Get-Log $v
  foreach ($word in 'ADD', 'REPLACE', 'DELETE') { Same (Get-Changes $log @{ ADD = 'ADDED'; REPLACE = 'REPLACED'; DELETE = 'DELETED' }[$word]) (Get-Changes $dry "WOULD $word") "the log has the same files as the dry run: $word" }
  Check ($log -cmatch '(?m)^RESULT: WORKED\. ') 'the result'
  foreach ($rel in $finished) { Same (Get $v $rel) "new $rel" $rel }
  foreach ($rel in $oldFiles) { Check (-not (Test-Path -LiteralPath (PathIn $v $rel))) "$rel is gone" }
  Check (-not (Test-Path -LiteralPath (PathIn $v 'Templates/Layouts'))) 'so is the empty Layouts folder'
  Same (Get $v '.obsidian/bookmarks.json') $newBookmarks 'only the Dormant bookmark is gone'
  $after = (Get-VaultFiles $v) -split "`n"
  Same (@($rest | Where-Object { $after -cnotcontains $_ }) -join "`n") '' 'notes, settings and someone''s own files stay as they were'
  $before = Get-VaultFiles $v
  Update $v @('-Apply')
  Same $script:Code 0 'exit code of a second run'
  Same (Get-VaultFiles $v) $before 'a second run changes nothing'
  Check ((Get-Log $v) -cmatch '(?m)^RESULT: NOTHING TO DO\. ') 'and says so'

  # -------------------------------------------------------------------------
  Test 'update: bookmarks'
  # As Obsidian writes them, with a group, a title with brackets in it, and Dormant alone, first and last.
  $home1 = '{"type":"file","ctime":1,"path":"Views/Home.md","title":"A {curly} \"title\""}'; $dormant = '{"type":"file","ctime":2,"path":"Views/Dormant.md","title":"Resting {}"}'
  $cases = @(
    @("[$dormant,$home1]", "[$home1]"), @("[$home1,$dormant]", "[$home1]"), @("[$dormant]", '[]'), @("[$dormant,$dormant]", '[]'),
    @("[{`"type`":`"group`",`"ctime`":3,`"items`":[$dormant],`"title`":`"Pages`"},$home1]", "[{`"type`":`"group`",`"ctime`":3,`"items`":[],`"title`":`"Pages`"},$home1]"),
    @('[{"type":"file","path":"Notes/Views/Dormant.md"},{"type":"search","query":"Views/Dormant.md"}]', '[{"type":"file","path":"Notes/Views/Dormant.md"},{"type":"search","query":"Views/Dormant.md"}]'))
  $v = New-MovedVault
  foreach ($c in $cases) {
    Put $v '.obsidian/bookmarks.json' "{`"items`":$($c[0])}"
    Update $v @('-Apply')
    Same (Get $v '.obsidian/bookmarks.json') "{`"items`":$($c[1])}" "bookmarks: $($c[0])"
  }
  Put $v '.obsidian/bookmarks.json' '{"items": [ {"path":"Views/Dormant.md"} '
  Update $v @('-Apply')
  Same (Get $v '.obsidian/bookmarks.json') '{"items": [ {"path":"Views/Dormant.md"} ' 'a broken file is left alone'
  Check ((Get-Log $v) -cmatch '(?m)^CHECK .*bookmark') 'and the log says to remove it by hand'
  [System.IO.File]::Delete((PathIn $v '.obsidian/bookmarks.json'))
  Update $v @('-Apply')
  Same $script:Code 0 'no bookmarks file is fine'

  Test 'update: someone''s own layouts'
  $v = New-MovedVault
  Put $v 'Templates/Layouts/Layout - Recipe.md' 'own'
  Update $v @('-Apply')
  Same (Get $v 'Templates/Layouts/Layout - Recipe.md') 'own' 'they stay, and so does the folder'

  # -------------------------------------------------------------------------
  Test 'update: without -New, it uses the vault folder it came with'
  $v = New-MovedVault
  $ErrorActionPreference = 'Continue'
  $null = & $Shell -NoProfile -ExecutionPolicy Bypass -File $UpdateScript -Vault $v -Apply 2>&1
  Same $LASTEXITCODE 0 'exit code'
  $ErrorActionPreference = 'Stop'
  $came = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'vault'
  foreach ($rel in 'Templates/Almanac/Seed.md', 'Views/Home.md', 'Bases/Related.base', '.obsidian/snippets/almanac-ledger.css') { Same (Get-Raw $v $rel) (Get-Raw $came $rel) $rel }
  Check (-not (Get-Raw $came 'Templates/Almanac/Seed.md').Contains("`r")) 'a checkout on Windows keeps the line endings'

  # -------------------------------------------------------------------------
  Test 'update: when it stops'
  function Test-Stops([string]$Vault, [string]$Why, [string]$What, [string]$From = $New) {
    $before = Get-VaultFiles $Vault
    Update $Vault @('-Apply') $From
    Same $script:Code 1 "exit code: $What"
    Check ($script:Out.Contains($Why)) "it says why: $What ($script:Out)"
    Same (Get-VaultFiles $Vault) $before "nothing changes: $What"
  }
  $v = New-MovedVault -NotMoved
  Test-Stops $v 'no backup' 'the notes have not moved'
  Run $v
  Test-Stops $v 'no backup' 'only a dry run'
  $v = New-MovedVault
  Test-Stops $v 'Templates\Almanac\Seed.md' 'the wrong folder of new files' (Join-Path $Tmp 'My backups')
  Test-Stops $v 'inside' 'the vault as its own new files' $v
  foreach ($b in Get-Beside $v) { Rename-Item -LiteralPath $b.FullName 'Elsewhere' }
  Test-Stops $v 'no backup' 'the backup has gone'
  # A copy of a vault has the logs of the vault it was copied from, but not its backup.
  $v = New-MovedVault
  $copy = Join-Path (Split-Path -Parent $v) 'Copy'
  Copy-Item -LiteralPath $v -Destination $copy -Recurse -Force
  Test-Stops $copy 'no backup' 'the backup is another vault''s'

  $v = New-MovedVault
  $outside = Join-Path $Tmp 'Shared bases'
  [System.IO.Directory]::Move((PathIn $v 'Bases'), $outside)
  New-Item -ItemType $(if ($OnWindows) { 'Junction' } else { 'SymbolicLink' }) -Path (PathIn $v 'Bases') -Value $outside | Out-Null
  Update $v @('-Apply')
  Same $script:Code 1 'exit code when Bases is a link'
  Check ($script:Out.Contains('Bases is a link')) "it says why: $script:Out"
  Same ([System.IO.File]::ReadAllText((Join-Path $outside 'Related.base'))) 'old Bases/Related.base' 'nothing changes where the link leads'
  Check (Test-Path -LiteralPath (PathIn $v 'Views/Dormant.md')) 'or in the vault'
  [System.IO.Directory]::Delete((PathIn $v 'Bases'))

  if ($OnWindows) {
    Test 'update: a file that cannot be written'
    $v = New-MovedVault
    $lock = [System.IO.File]::Open((PathIn $v 'Views/Home.md'), 'Open', 'Read', 'Read')
    try { Update $v @('-Apply') } finally { $lock.Dispose() }
    Same $script:Code 1 'exit code'
    Check ((Get-Log $v) -cmatch '(?m)^FAILED Views/Home\.md: \S') 'the log lists it'
    Check ((Get-Log $v) -cmatch "(?m)^RESULT: DIDN'T FULLY WORK\. ") 'the result says so'
    Check (Test-Path -LiteralPath (PathIn $v 'Views/Dormant.md')) 'nothing is deleted until every new file is in'
    Update $v @('-Apply')
    Same $script:Code 0 'running it again finishes the job'
    Same (Get $v 'Views/Home.md') 'new Views/Home.md' 'the file is replaced'
    Check (-not (Test-Path -LiteralPath (PathIn $v 'Views/Dormant.md'))) 'and the old ones go'

    Test 'update: Obsidian is open'
    $v = New-MovedVault
    $app = Join-Path $Tmp 'Obsidian.exe'
    Copy-Item -LiteralPath (Join-Path $env:SystemRoot 'System32\PING.EXE') -Destination $app
    $p = Start-Process -FilePath $app -ArgumentList '-n', '60', '127.0.0.1' -PassThru -WindowStyle Hidden
    try { Test-Stops $v 'Obsidian is open' 'Obsidian is open' } finally { $p.Kill(); $p.WaitForExit() }
  }
} finally {
  if (Test-Path -LiteralPath $Tmp) { Remove-Item -LiteralPath $Tmp -Recurse -Force }
}

Write-Output "$script:Pass passed, $script:Fail failed (PowerShell $($PSVersionTable.PSVersion))"
if ($script:Fail) { exit 1 }
