# Almanac: move a v2.1 vault (or an earlier 2.2 build) onto v2.2. (Windows PowerShell 5.1 or later.)
# The same rules as migrate-2.1-to-2.2.sh (the Mac version); see that file for the full list.
#
# Into a new vault (the v2.1 vault is never touched):
#   powershell -ExecutionPolicy Bypass -File migrate-2.1-to-2.2.ps1 -Vault "C:\old vault" -Destination "C:\new vault"          dry run
#   powershell -ExecutionPolicy Bypass -File migrate-2.1-to-2.2.ps1 -Vault "C:\old vault" -Destination "C:\new vault" -Apply   copy, then migrate the copy
# In place:
#   powershell -ExecutionPolicy Bypass -File migrate-2.1-to-2.2.ps1 -Vault "C:\path\to\vault"          dry run
#   powershell -ExecutionPolicy Bypass -File migrate-2.1-to-2.2.ps1 -Vault "C:\path\to\vault" -Apply   back up, then migrate
#
# Run it from inside the repo checkout (it copies the new templates and views
# from ..\vault). Into a new vault: the new folder must not exist yet; the
# script copies the v2.1 vault there and migrates only the copy. In place: it
# first copies the whole vault to "<vault>-backup-v2.1-<date-time>" next to it.
# Either way it writes a log to <vault>\.almanac\logs\ in the migrated vault.

param(
  [Parameter(Mandatory = $true)][string]$Vault,
  [string]$Destination = '',
  [switch]$Apply
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Vault -PathType Container)) { Write-Error "No such folder: [$Vault] (check for a trailing backslash before the closing quote, or doubled quotes)"; exit 1 }
$Vault = (Resolve-Path -LiteralPath $Vault).ProviderPath.TrimEnd('\', '/')
if (-not (Test-Path -LiteralPath (Join-Path $Vault '.obsidian') -PathType Container)) {
  Write-Error "Stopping: $Vault has no .obsidian folder, so it doesn't look like a vault."; exit 1
}
if ($Destination -ne '') {
  $Destination = $Destination.TrimEnd('\', '/')
  if (Test-Path -LiteralPath $Destination) { Write-Error "Stopping: $Destination already exists. Give a new folder name; nothing is ever overwritten."; exit 1 }
  $destParent = Split-Path -Parent $Destination
  if ($destParent -eq '') { $destParent = (Get-Location).ProviderPath }
  if (-not (Test-Path -LiteralPath $destParent -PathType Container)) { Write-Error "Stopping: the folder $destParent doesn't exist."; exit 1 }
  $Destination = Join-Path (Resolve-Path -LiteralPath $destParent).ProviderPath (Split-Path -Leaf $Destination)
  if ($Destination.StartsWith($Vault + '\', [System.StringComparison]::OrdinalIgnoreCase) -or $Destination.StartsWith($Vault + '/', [System.StringComparison]::OrdinalIgnoreCase)) {
    Write-Error "Stopping: the new vault can't be inside the old one."; exit 1
  }
}
$New = Join-Path (Split-Path -Parent $PSScriptRoot) 'vault'
if (-not (Test-Path -LiteralPath (Join-Path $New 'Templates\Leaf.md')) -or -not (Test-Path -LiteralPath (Join-Path $New 'Bases\Leaves.base'))) {
  Write-Error "Stopping: can't find the v2.2 templates in $New. Run this from the repo's scripts folder."; exit 1
}

$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$Log = $null

function Say([string]$Text) {
  Write-Output $Text
  if ($Log) { [System.IO.File]::AppendAllText($Log, $Text + "`n", $Utf8) }
}

function Unq([string]$s) { return $s.Trim().Replace('"', '').Replace("'", '').Trim() }

# The note rewriter: mirrors the awk program in migrate-2.1-to-2.2.sh, rule for rule.
function Convert-Note([string]$Path) {
  $text = [System.IO.File]::ReadAllText($Path, $Utf8)
  $L = New-Object System.Collections.Generic.List[string]
  if ($text.Length -gt 0) {
    $raw = $text -split "`n"
    $last = $raw.Count
    if ($text.EndsWith("`n")) { $last = $raw.Count - 1 }
    for ($i = 0; $i -lt $last; $i++) { $L.Add($raw[$i].TrimEnd("`r")) }
  }
  $n = $L.Count
  $script:changes = New-Object System.Collections.Generic.List[string]
  $kept = New-Object System.Collections.Generic.List[string]
  function Note([string]$s) { if (-not $script:changes.Contains($s)) { $script:changes.Add($s) } }

  $e = -1
  if ($n -ge 1 -and $L[0] -ceq '---') {
    for ($i = 1; $i -lt $n; $i++) { if ($L[$i] -ceq '---') { $e = $i; break } }
  }

  $entries = New-Object System.Collections.Generic.List[object]
  $type = ''
  if ($e -gt 0) {
    for ($i = 1; $i -lt $e; $i++) {
      if ($L[$i] -cmatch '^[A-Za-z_][A-Za-z0-9_-]*:') {
        $idx = $L[$i].IndexOf(':')
        $k = $L[$i].Substring(0, $idx)
        $v = $L[$i].Substring($idx + 1).Trim()
        $entries.Add([pscustomobject]@{ Key = $k; Val = $v; Start = $i; End = $i })
        if ($k -ceq 'type') { $type = Unq $v }
      } elseif ($entries.Count -gt 0) {
        $entries[$entries.Count - 1].End = $i
      }
    }
  }

  $newtype = $type; $pkey = ''
  if ($type -ceq 'seed')   { $newtype = '';     Note 'Seed -> no type' }
  if ($type -ceq 'task')   { $newtype = 'leaf'; $pkey = 'shoot';  Note 'Task -> Leaf' }
  if ($type -ceq 'shoot')  { $pkey = 'branch' }
  if ($type -ceq 'branch') { $newtype = 'tree'; $pkey = 'tree';   Note 'Branch -> Tree' }

  $kind = ($newtype -ceq 'tree' -or $newtype -ceq 'shoot' -or $newtype -ceq 'leaf')
  $O = New-Object System.Collections.Generic.List[string]
  # Short names: the mobile app cuts long ones off. Never overwrites a value.
  $rename = New-Object System.Collections.Hashtable ([StringComparer]::Ordinal)
  $rename['next_visit_on'] = 'visit_due'
  $rename['created_on'] = 'created'
  $rename['finished_on'] = 'done'
  $rename['finished'] = 'done'
  $rename['parents'] = 'related'
  $keys = @($entries | ForEach-Object { $_.Key })
  $hasCss = $false
  if ($e -gt 0) {
    $O.Add('---')
    foreach ($en in $entries) {
      $k = $en.Key
      if ($k -ceq 'type') {
        if ($type -ceq 'seed') { continue }
        if ($newtype -cne $type) { $O.Add("type: $newtype"); continue }
      } elseif ($pkey -cne '' -and $k -ceq $pkey) {
        Note "$k -> related"
        if ($en.Val -ceq '[]') { $O.Add('related: []') }
        elseif ($en.Val -cne '') { $O.Add('related:'); $O.Add('  - ' + $en.Val) }
        else { $O.Add('related:'); for ($i = $en.Start + 1; $i -le $en.End; $i++) { $O.Add($L[$i]) } }
        continue
      } elseif ($k -ceq 'state') {
        $s = Unq $en.Val
        if ($s -ceq 'Blocked') { $O.Add('state: Waiting'); Note 'Blocked -> Waiting'; continue }
        if ($s -ceq 'Overwatered') { $O.Add('state: Drowning'); Note 'Overwatered -> Drowning'; continue }
      } elseif ($rename.ContainsKey($k)) {
        $nk = $rename[$k]
        if ($keys -ccontains $nk) { Note "$k left: $nk is already set" }
        else {
          $O.Add($nk + ':' + $L[$en.Start].Substring($k.Length + 1)); Note "$k -> $nk"
          for ($i = $en.Start + 1; $i -le $en.End; $i++) { $O.Add($L[$i]) }
          continue
        }
      } elseif ($k -ceq 'cssclasses') {
        # The look class (Obsidian's own per-note styling hook): a Tree, Shoot or Leaf carries
        # alm-<kind> and no other alm class; any other note carries none. Other classes are kept.
        $hasCss = $true; $want = if ($kind) { 'alm-' + $newtype } else { '' }
        $almRe = '^alm(-[a-z]+)?$'
        $items = @()
        if ($en.Val -cmatch '^\[.*\]$') { $items = @($en.Val.Substring(1, $en.Val.Length - 2).Split(',') | ForEach-Object { $_.Trim() }) }
        elseif ($en.Val -cne '') { $items = @($en.Val) }
        else { for ($i = $en.Start + 1; $i -le $en.End; $i++) { $items += ($L[$i].Trim() -replace '^-\s*', '') } }
        $keepC = @(); $found = $false; $dropped = $false
        foreach ($y in $items) {
          $x = Unq $y; if ($x -ceq '') { continue }
          if (($x -cmatch $almRe) -and -not ($want -ceq '' -and ($x -ceq 'alm-view' -or $x -ceq 'alm-home'))) { if ($x -ceq $want -and -not $found) { $found = $true } else { $dropped = $true }; continue }
          $keepC += $y
        }
        if ((($want -ceq '') -or $found) -and -not $dropped) { for ($i = $en.Start; $i -le $en.End; $i++) { $O.Add($L[$i]) }; continue }
        if ($want -cne '' -or $keepC.Count -gt 0) {
          $O.Add('cssclasses:')
          if ($want -cne '') { $O.Add('  - ' + $want) }
          foreach ($y in $keepC) { $O.Add('  - ' + $y) }
        }
        if ($want -cne '') { Note 'look class set' } else { Note 'Almanac cssclasses removed' }
        continue
      } elseif ($k -ceq 'due_on' -or $k -ceq 'visited_on' -or $k -ceq 'interval_days') {
        $s = Unq $en.Val
        Note "$k retired"
        if ($s -cne '') {
          if ($k -ceq 'due_on') { $kept.Add("due $s") }
          if ($k -ceq 'visited_on') { $kept.Add("last visited $s") }
          if ($k -ceq 'interval_days') { $kept.Add("visit every $s days") }
        }
        continue
      }
      for ($i = $en.Start; $i -le $en.End; $i++) { $O.Add($L[$i]) }
    }
    $hasNv = $false
    foreach ($en in $entries) { if ($en.Key -ceq 'next_visit_on' -or $en.Key -ceq 'visit_due') { $hasNv = $true } }
    if ($kind -and -not $hasNv) {
      $O.Add('visit_due:'); Note 'visit_due added'
    }
    if ($kind -and -not $hasCss) {
      $O.Add('cssclasses:'); $O.Add('  - alm-' + $newtype); Note 'look class added'
    }
    $O.Add('---')
    if ($O.Count -ceq 2) { $O.Clear(); Note 'empty properties block removed' }
  }
  $fmEnd = $O.Count

  # Older 2.2 views: Standup, Open and In flight became Active, Inbox became Seeds, Due a look became Due a visit.
  # An embed with or without a |suffix is swapped; the suffix is kept.
  $swaps = @(
    @('Leaves.base#Standup', 'Leaves.base#Active'),
    @('Leaves.base#Open', 'Leaves.base#Active'),
    @('Leaves.base#In flight', 'Leaves.base#Active'),
    @('Inbox.base#Inbox', 'Seeds.base#Seeds'),
    @('Due.base#Due a look', 'Due.base#Due a visit')
  )
  $map = New-Object System.Collections.Hashtable ([StringComparer]::Ordinal)
  $map['![[Tasks.base#For this Shoot]]'] = '![[Leaves.base#On this Shoot|no-toolbar]]'
  $map['![[Tasks.base#All for this Shoot]]'] = '![[Leaves.base#On this Shoot|no-toolbar]]'
  $map['![[Tasks.base#Standup]]'] = '![[Leaves.base#Active]]'
  $map['![[Tasks.base#Open]]'] = '![[Leaves.base#Active]]'
  $map['![[Tasks.base#Loose]]'] = '![[Leaves.base#Active]]'
  $map['![[Tasks.base#Pruned]]'] = '![[Pruned.base#Pruned]]'
  $map['![[Trees.base#Trees]]'] = '![[Trees.base#All Trees]]'
  $map['![[Branches.base#All Branches]]'] = '![[Trees.base#All Trees]]'
  $map['![[Branches.base#Pruned]]'] = '![[Pruned.base#Pruned]]'
  $map['![[Trees.base#Pruned]]'] = '![[Pruned.base#Pruned]]'
  $map['![[Shoots.base#Dormant and Blocked]]'] = '![[Shoots.base#Dormant Shoots]]'
  # A Tree's views: headed sections, embedded with |no-toolbar (almanac-ledger.css):
  # Open leaves, Shoots, Related trees. Older layouts are brought to this.
  $rt = '![[Trees.base#Related Trees|no-toolbar]]'
  $sh = '![[Shoots.base#On this Tree|no-toolbar]]'
  $hd = '![[Header.base#Header|no-toolbar alm-header]]'
  $re = '![[Related.base#Named here|no-toolbar]]'
  $ls = '![[Leaves.base#On this Shoot|no-toolbar]]'
  $lv = '![[Leaves.base#On this Tree|no-toolbar]]'
  function Section([string]$head, [string]$embed) {
    if ($O.Count -gt 0 -and $O[$O.Count - 1] -cne '') { $O.Add('') }
    $O.Add($head); $O.Add($embed)
  }
  $start = if ($e -gt 0) { $e + 1 } else { 0 }
  for ($i = $start; $i -lt $n; $i++) {
    $line = $L[$i]; $t = $line.Trim()
    if ($t -ceq '## Tree Remarks') { $O.Add('## Visit log'); Note 'Tree Remarks -> Visit log'; continue }
    if ($t -ceq '![[Shoots.base#On this Branch]]' -or $t -ceq '![[Branches.base#On this Tree]]') {
      if ($O.Count -gt 0 -and ($O[$O.Count - 1] -ceq '## Branches' -or $O[$O.Count - 1] -ceq '## Shoots')) { $O.RemoveAt($O.Count - 1) }
      Section '## Related Trees' $rt; Section '## Shoots' $sh; Section '## Open Leaves' $lv
      Note 'views embed updated'; continue
    }
    if ($t -ceq '![[Trees.base#Part of]]') { Note 'Part of view removed'; continue }
    if ($t -ceq '![[Trees.base#Related Trees]]') { Section '## Related Trees' $rt; Note 'Tree views tidied'; continue }
    if ($t -ceq '![[Shoots.base#On this Tree]]') { Section '## Shoots' $sh; Note 'Tree views tidied'; continue }
    if ($t -ceq '![[Leaves.base#On this Tree]]') { Section '## Open Leaves' $lv; Note 'Tree views tidied'; continue }
    # 2.2 notes from before the Ledger (wide Shoot cards) and the quiet Shoot table.
    if ($t -ceq '![[Shoots.base#On this Tree|no-toolbar wide]]') { $O.Add($sh); Note 'Shoots as rows'; continue }
    if ($t -ceq '![[Leaves.base#On this Shoot]]') { $O.Add($ls); Note 'Leaves table quietened'; continue }
    $r = ''
    if ($map.ContainsKey($t)) { $r = $map[$t] }
    else {
      foreach ($sw in $swaps) {
        if ($t -ceq ('![[' + $sw[0] + ']]')) { $r = '![[' + $sw[1] + ']]'; break }
        if ($t.StartsWith('![[' + $sw[0] + '|', [System.StringComparison]::Ordinal)) { $r = '![[' + $sw[1] + $t.Substring($sw[0].Length + 3); break }
      }
    }
    if ($r -cne '') {
      if ($r -ceq $ls -and $O.Count -gt 0 -and $O[$O.Count - 1] -ceq '## Tasks') { $O.RemoveAt($O.Count - 1) }
      $O.Add($r); Note 'views embed updated'; continue
    }
    $O.Add($line)
  }

  # The Ledger: a note's header under the title; a Tree's sections in the order Open leaves,
  # Shoots, Related trees; a Shoot's Leaves headed; Related on Shoots and Leaves.
  # Changes only embed lines and the headings that go with them. (Mirrors ledger() in the .sh.)
  if ($kind) {
    function Find-Line([string]$x) { for ($i = $fmEnd; $i -lt $O.Count; $i++) { if ($O[$i].Trim() -ceq $x) { return $i } }; return -1 }
    $hasHeader = $false
    for ($i = $fmEnd; $i -lt $O.Count; $i++) { if ($O[$i].Trim().StartsWith('![[Header.base#')) { $hasHeader = $true } }
    if (-not $hasHeader) {
      if ($fmEnd -lt $O.Count -and $O[$fmEnd] -cne '') { $O.Insert($fmEnd, '') }
      $O.Insert($fmEnd, $hd); Note 'header added'
    }
    if ($newtype -ceq 'tree') {
      $a = Find-Line $lv; $b = Find-Line $sh; $c = Find-Line $rt
      if ($a -gt $fmEnd -and $b -gt $fmEnd -and $c -gt $fmEnd -and $O[$a - 1].StartsWith('## ') -and $O[$b - 1].StartsWith('## ') -and $O[$c - 1].StartsWith('## ') -and
          -not ($a -lt $b -and $b -lt $c -and $O[$a - 1] -ceq '## Open leaves' -and $O[$c - 1] -ceq '## Related trees')) {
        $p = [Math]::Min($a, [Math]::Min($b, $c)) - 1
        # Take the three headed sections out, bottom up (each with a blank line after it) ...
        foreach ($x in @(@($a, $b, $c) | Sort-Object -Descending)) {
          if ($x + 1 -lt $O.Count -and $O[$x + 1] -ceq '') { $O.RemoveAt($x + 1) }
          $O.RemoveAt($x); $O.RemoveAt($x - 1)
        }
        # ... and put them back where the first one was, in the new order.
        $block = @('## Open leaves', $lv, '', '## Shoots', $sh, '', '## Related trees', $rt)
        if ($p -lt $O.Count) { $block += '' }
        $O.InsertRange($p, [string[]]$block)
        Note 'Tree sections reordered: Open leaves, Shoots, Related trees'
      }
    }
    if ($newtype -ceq 'shoot') {
      $a = Find-Line $ls
      if ($a -ge 0 -and ($a -ceq 0 -or -not $O[$a - 1].StartsWith('## '))) {
        if ($a -gt $fmEnd -and $O[$a - 1] -cne '') { $O.Insert($a, ''); $a++ }
        $O.Insert($a, '## Leaves'); Note 'Leaves heading added'
      }
    }
    if (($newtype -ceq 'shoot' -or $newtype -ceq 'leaf') -and (Find-Line $re) -lt 0) {
      while ($O.Count -gt $fmEnd -and $O[$O.Count - 1] -ceq '') { $O.RemoveAt($O.Count - 1) }
      if ($O.Count -gt $fmEnd) { $O.Add('') }
      $O.Add('## Related'); $O.Add($re); Note 'Related added'
    }
  }

  if ($kept.Count -gt 0) {
    $O.Add('')
    $O.Add('> Migrated from v2.1: ' + ($kept -join '; ') + '.')
  }

  return [pscustomobject]@{ Lines = $O; Changes = ($script:changes -join '; '); NewType = $newtype }
}

$Folders = New-Object System.Collections.Hashtable ([StringComparer]::Ordinal)
$Folders['tree'] = 'Trees'
$Folders['shoot'] = 'Shoots'
$Folders['leaf'] = 'Leaves'
$Folders['reference'] = 'Reference'
$Skip = @('.obsidian', '.trash', '.almanac', 'Templates', 'Bases', '.git')

$Backup = $null
$Source = $null
if ($Apply -and $Destination -ne '') {
  Write-Output "Copying the v2.1 vault to: $Destination"
  try { Copy-Item -LiteralPath $Vault -Destination $Destination -Recurse -Force }
  catch {
    if (Test-Path -LiteralPath $Destination) { Remove-Item -LiteralPath $Destination -Recurse -Force }
    Write-Error "Copy failed; the v2.1 vault was not touched. $_"; exit 1
  }
  $Source = $Vault
  $Vault = $Destination
  $logDir = Join-Path $Vault '.almanac\logs'
  New-Item -ItemType Directory -Force -Path $logDir | Out-Null
  $Log = Join-Path $logDir "migrate-$Ts.log"
  [System.IO.File]::WriteAllText($Log, '', $Utf8)
  Say "Migrating a copy of $Source (left untouched) into $Vault"
} elseif ($Apply) {
  Write-Output "No -Destination was given, so this will migrate $Vault IN PLACE"
  Write-Output "(after copying it to $Vault-backup-v2.1-$Ts)."
  $answer = Read-Host 'Migrate this vault in place? Type y to go ahead'
  if ($answer -ne 'y') { Write-Output 'Stopped. Nothing was changed.'; exit 1 }
  $Backup = "$Vault-backup-v2.1-$Ts"
  if (Test-Path -LiteralPath $Backup) { Write-Error "Stopping: $Backup already exists."; exit 1 }
  Write-Output "Backing up the vault to: $Backup"
  try { Copy-Item -LiteralPath $Vault -Destination $Backup -Recurse -Force }
  catch { Write-Error "Backup failed; nothing was changed. $_"; exit 1 }
  $logDir = Join-Path $Vault '.almanac\logs'
  New-Item -ItemType Directory -Force -Path $logDir | Out-Null
  $Log = Join-Path $logDir "migrate-$Ts.log"
  [System.IO.File]::WriteAllText($Log, '', $Utf8)
  Say "Backup: $Backup"
}

# 1. Rewrite notes.
$count = 0
$files = Get-ChildItem -LiteralPath $Vault -Recurse -Force -File -Filter '*.md'
foreach ($f in $files) {
  $rel = $f.FullName.Substring($Vault.Length).TrimStart('\', '/')
  $parts = $rel -split '[\\/]'
  if ($parts.Count -gt 1 -and $Skip -contains $parts[0]) { continue }
  if ($rel -match '(^|[\\/])\.git([\\/]|$)') { continue }

  $res = Convert-Note $f.FullName
  if ($res.Changes -ceq '') { continue }
  $count++
  $dir = if ($parts.Count -gt 1) { ($parts[0..($parts.Count - 2)] -join '\') } else { '.' }
  $where = ''
  if ($Folders.ContainsKey($res.NewType) -and $dir -ne $Folders[$res.NewType]) {
    $dest = $Folders[$res.NewType]
    if (Test-Path -LiteralPath (Join-Path (Join-Path $Vault $dest) $f.Name)) { $where = " (stays put: a note of that name is already in $dest\)" }
    else { $where = " (then filed into $dest\)" }
  }
  if ($res.NewType -ceq '' -and $dir -eq 'Inbox') { $where = ' (then moved to Seeds\)' }
  if ($Apply) {
    $body = ''
    if ($res.Lines.Count -gt 0) { $body = ($res.Lines -join "`n") + "`n" }
    [System.IO.File]::WriteAllText($f.FullName, $body, $Utf8)
    Say "CHANGED ${rel}: $($res.Changes)$where"
  } else {
    Say "WOULD CHANGE ${rel}: $($res.Changes)$where"
  }
}

# 2. Install the v2.2 templates, views and settings.
# v2.1-only files. (v2.1's Bases\Seeds.base is replaced by 2.2's Seeds.base of the same name.)
$OldFiles = @('Templates\Seed.md', 'Templates\Task.md', 'Templates\Branch.md', 'Templates\Blocked.md', 'Bases\Branches.base', 'Bases\Tasks.base')
# Files from older 2.2 builds that are gone now: Inbox became Seeds; the Tending, Standup and Pruned
# pages became Home's Due a visit, Leaves and Shed.
$Retired = @('Bases\Inbox.base', 'Views\Tending.md', 'Views\Standup.md', 'Views\Pruned.md')
# Layouts from before the lock (2026-12-08): Big Tree and Small Tree became one Tree layout.
$OldLayouts = @('Templates\Layouts\Layout - Big Tree.md', 'Templates\Layouts\Layout - Small Tree.md')
if (-not $Apply) {
  Write-Output ''
  Write-Output 'Would then:'
  foreach ($o in $OldFiles) { if (Test-Path -LiteralPath (Join-Path $Vault $o)) { Write-Output "  remove the v2.1 file $o (it's in the backup)" } }
  foreach ($o in $Retired) { if (Test-Path -LiteralPath (Join-Path $Vault $o)) { Write-Output "  remove $o (it's in the backup; replaced by Seeds, Leaves, Shed and Home)" } }
  foreach ($o in $OldLayouts) { if (Test-Path -LiteralPath (Join-Path $Vault $o)) { Write-Output "  remove $o (it's in the backup; replaced by Layout - Tree)" } }
  Write-Output '  copy in the v2.2 Templates\, Bases\ and Views\ (replacing files of the same name)'
  Write-Output '  bookmarks: Home first, Shed added; Tending, Standup and Pruned removed'
  if (Test-Path -LiteralPath (Join-Path $Vault 'Tending.md')) { Write-Output "  remove the v2.1 Tending.md (it's in the backup)" }
  if (Test-Path -LiteralPath (Join-Path $Vault 'Views\Tending (v2.1).md')) { Write-Output "  remove Views\Tending (v2.1).md (it's in the backup)" }
  if ((Test-Path -LiteralPath (Join-Path $Vault 'Views\Parked.md')) -and -not (Test-Path -LiteralPath (Join-Path $Vault 'Views\Dormant.md'))) { Write-Output '  rename Views\Parked.md to Views\Dormant.md (and its bookmark)' }
  Write-Output '  update settings: property types, CSS snippets (almanac-ledger and the Plants icons on; quiet-views removed), new notes go to Seeds\'
  Write-Output '  make folders Seeds, Trees, Shoots, Leaves, Reference'
  Write-Output '  file every typed note into its folder, move untyped notes from Inbox\ to Seeds\, then remove the Inbox, Tasks and Branches folders if empty'
  Write-Output ''
  if ($Destination -ne '') {
    Write-Output "Dry run: $count notes would change, in a copy at $Destination. Nothing was changed. Run again with -Apply to make the copy and migrate it."
  } else {
    Write-Output "Dry run: $count notes would change. Nothing was changed. Run again with -Apply to migrate (a backup is made first)."
  }
  exit 0
}

foreach ($o in ($OldFiles + $Retired + $OldLayouts)) {
  $p = Join-Path $Vault $o
  if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force; Say "REMOVED $o (kept in the backup)" }
}
foreach ($d in @('Templates', 'Bases', 'Views')) { New-Item -ItemType Directory -Force -Path (Join-Path $Vault $d) | Out-Null }
Copy-Item -Path (Join-Path $New 'Templates\*') -Destination (Join-Path $Vault 'Templates') -Recurse -Force
Copy-Item -Path (Join-Path $New 'Bases\*') -Destination (Join-Path $Vault 'Bases') -Recurse -Force
foreach ($o in @('Tending.md', 'Views\Tending (v2.1).md')) {
  $p = Join-Path $Vault $o
  if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force; Say "REMOVED $o (kept in the backup)" }
}
$parked = Join-Path $Vault 'Views\Parked.md'
$dormant = Join-Path $Vault 'Views\Dormant.md'
if ((Test-Path -LiteralPath $parked) -and -not (Test-Path -LiteralPath $dormant)) {
  [System.IO.File]::Move($parked, $dormant); Say 'RENAMED Views\Parked.md -> Views\Dormant.md'
  $bm = Join-Path $Vault '.obsidian\bookmarks.json'
  if (Test-Path -LiteralPath $bm) {
    $txt = [System.IO.File]::ReadAllText($bm)
    if ($txt.Contains('"Views/Parked.md"')) {
      [System.IO.File]::WriteAllText($bm, $txt.Replace('"Views/Parked.md"', '"Views/Dormant.md"'), (New-Object System.Text.UTF8Encoding($false)))
      Say 'UPDATED bookmark Parked -> Dormant'
    }
  }
}
Copy-Item -Path (Join-Path $New 'Views\*') -Destination (Join-Path $Vault 'Views') -Recurse -Force
Say 'INSTALLED v2.2 Templates, Bases and Views (Views pages replaced: the Ledger pages, each with the Views footer)'
$bm = Join-Path $Vault '.obsidian\bookmarks.json'
if (Test-Path -LiteralPath $bm) {
  $txt = [System.IO.File]::ReadAllText($bm, $Utf8)
  if (-not $txt.Contains('"Views/Home.md"')) {
    if ($txt -match '"items"\s*:\s*\[') {
      $txt = [regex]::Replace($txt, '("items"\s*:\s*\[)', ('$1' + "`n" + '    { "type": "file", "ctime": 1764547200000, "path": "Views/Home.md" },'), 1)
      $txt = [regex]::Replace($txt, ',(\s*\])', '$1')
      [System.IO.File]::WriteAllText($bm, $txt, $Utf8); Say 'BOOKMARKED Views/Home first'
    } else { Say "BOOKMARKS couldn't add Home: bookmark Views/Home by hand" }
  }
} else {
  Copy-Item -LiteralPath (Join-Path $New '.obsidian\bookmarks.json') -Destination $bm; Say 'BOOKMARKED every page in Views\'
}
# Pages that are gone: their bookmarks go too, and Pruned's place goes to Shed.
try {
  $txt = [System.IO.File]::ReadAllText($bm, $Utf8); $was = $txt
  function BmItem([string]$p) { '\{[^{}]*"path"\s*:\s*"' + [regex]::Escape($p) + '"[^{}]*\}' }
  $shedItem = '{ "type": "file", "ctime": 1764547200000, "path": "Views/Shed.md" }'
  if ($txt -notmatch (BmItem 'Views/Shed.md')) { $txt = $txt.Replace('"Views/Pruned.md"', '"Views/Shed.md"') }
  foreach ($p in @('Views/Tending.md', 'Views/Standup.md', 'Views/Pruned.md', 'Tending.md', 'Views/Tending (v2.1).md')) {
    $txt = [regex]::Replace($txt, (BmItem $p) + '\s*,?\s*', '')
  }
  $txt = [regex]::Replace($txt, ',(\s*\])', '$1')
  if ($txt -notmatch (BmItem 'Views/Shed.md')) {
    if ($txt -match '\[\s*\]') { $txt = [regex]::Replace($txt, '\[\s*\]', ('[' + "`n    " + $shedItem + "`n  ]"), 1) }
    else { $txt = [regex]::Replace($txt, '(\})(\s*\]\s*\}\s*)$', ('$1,' + "`n    " + $shedItem + '$2')) }
  }
  if ($txt -ne $was) { [System.IO.File]::WriteAllText($bm, $txt, $Utf8); Say 'BOOKMARKS Tending, Standup and Pruned removed; Shed bookmarked' }
} catch {
  Say "BOOKMARKS couldn't update: bookmark Views\Shed and remove Tending, Standup and Pruned by hand"
}

$snip = Join-Path $Vault '.obsidian\snippets'
New-Item -ItemType Directory -Force -Path $snip | Out-Null
Copy-Item -Path (Join-Path $New '.obsidian\snippets\*.css') -Destination $snip -Force
# quiet-views grew into almanac-ledger.
$qv = Join-Path $snip 'quiet-views.css'
if (Test-Path -LiteralPath $qv) { Remove-Item -LiteralPath $qv -Force; Say 'REMOVED snippet quiet-views (now part of almanac-ledger)' }
$ap = Join-Path $Vault '.obsidian\appearance.json'
if (-not (Test-Path -LiteralPath $ap)) {
  Copy-Item -LiteralPath (Join-Path $New '.obsidian\appearance.json') -Destination $ap
} else {
  $apText = [System.IO.File]::ReadAllText($ap, $Utf8)
  if ($apText -match '"enabledCssSnippets"\s*:\s*\[') {
    $apText = $apText -replace '"quiet-views"\s*,\s*', '' -replace ',\s*"quiet-views"', '' -replace '"quiet-views"', ''
    $want = @('hide-templates', 'hide-bases', 'almanac-ledger')
    if ($apText -notmatch '"almanac-icons-') { $want += 'almanac-icons-plants' }
    foreach ($sn in $want) {
      if ($apText -notmatch ('"' + $sn + '"')) {
        $apText = [regex]::Replace($apText, '("enabledCssSnippets"\s*:\s*\[)', ('$1"' + $sn + '", '))
        $apText = $apText -replace ',\s*\]', ']'
      }
    }
    [System.IO.File]::WriteAllText($ap, $apText, $Utf8)
  } else {
    Say "SETTINGS couldn't turn the CSS snippets on: Settings > Appearance > CSS snippets"
  }
}
Copy-Item -LiteralPath (Join-Path $New '.obsidian\types.json') -Destination (Join-Path $Vault '.obsidian\types.json') -Force
$app = Join-Path $Vault '.obsidian\app.json'
$appText = if (Test-Path -LiteralPath $app) { [System.IO.File]::ReadAllText($app, $Utf8) } else { '' }
if ($appText -match '"newFileFolderPath"') {
  $appText = [regex]::Replace($appText, '"newFileFolderPath":\s*"[^"]*"', '"newFileFolderPath": "Seeds"')
  [System.IO.File]::WriteAllText($app, $appText, $Utf8)
  Say 'SETTINGS new notes now go to Seeds\'
} else {
  Say "SETTINGS couldn't set the new-notes folder: set it by hand (Settings > Files and links > Default location for new notes: Seeds)"
}
Say 'SETTINGS property types and CSS snippets updated'

foreach ($d in @('Seeds', 'Trees', 'Shoots', 'Leaves', 'Reference')) { New-Item -ItemType Directory -Force -Path (Join-Path $Vault $d) | Out-Null }

& (Join-Path $PSScriptRoot 'sort-notes.ps1') -Vault $Vault -Apply | ForEach-Object { Say $_ }

# Whatever is left in an older 2.2 Inbox\ is untyped (or of an unknown type): it's a Seed.
$inbox = Join-Path $Vault 'Inbox'
if (Test-Path -LiteralPath $inbox) {
  foreach ($s in (Get-ChildItem -LiteralPath $inbox -File -Filter '*.md')) {
    $dest = Join-Path (Join-Path $Vault 'Seeds') $s.Name
    if (Test-Path -LiteralPath $dest) { Say "LEFT Inbox\$($s.Name) (a note of that name is already in Seeds\)" }
    else { [System.IO.File]::Move($s.FullName, $dest); Say "MOVED Inbox\$($s.Name) -> Seeds\$($s.Name)" }
  }
}

foreach ($d in @('Inbox', 'Tasks', 'Branches')) {
  $p = Join-Path $Vault $d
  # A vault first copied from the repo has a .gitkeep in Inbox\: alone, it shouldn't keep the folder.
  $gk = Join-Path $p '.gitkeep'
  if ((Test-Path -LiteralPath $gk) -and @(Get-ChildItem -LiteralPath $p -Force).Count -ceq 1) { Remove-Item -LiteralPath $gk -Force }
  if ((Test-Path -LiteralPath $p) -and -not (Get-ChildItem -LiteralPath $p -Force)) {
    Remove-Item -LiteralPath $p -Force; Say "REMOVED empty folder $d\"
  }
}

Say ''
if ($Backup) { Say "Migrated: $count notes changed. Backup: $Backup" }
else { Say "Migrated: $count notes changed in $Vault. The v2.1 vault is untouched: $Source" }
Say "Next: open the vault, open Views\Shed, and check Odd notes and Seeds. Log: $Log"
