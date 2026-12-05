# Almanac: move a v2.1 vault onto the v2.2 prototype. (Windows PowerShell 5.1 or later.)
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
  if ($n -ge 1 -and $L[0] -eq '---') {
    for ($i = 1; $i -lt $n; $i++) { if ($L[$i] -eq '---') { $e = $i; break } }
  }

  $entries = New-Object System.Collections.Generic.List[object]
  $type = ''
  if ($e -gt 0) {
    for ($i = 1; $i -lt $e; $i++) {
      if ($L[$i] -match '^[A-Za-z_][A-Za-z0-9_-]*:') {
        $idx = $L[$i].IndexOf(':')
        $k = $L[$i].Substring(0, $idx)
        $v = $L[$i].Substring($idx + 1).Trim()
        $entries.Add([pscustomobject]@{ Key = $k; Val = $v; Start = $i; End = $i })
        if ($k -eq 'type') { $type = Unq $v }
      } elseif ($entries.Count -gt 0) {
        $entries[$entries.Count - 1].End = $i
      }
    }
  }

  $newtype = $type; $pkey = ''
  if ($type -eq 'seed')   { $newtype = '';     Note 'Seed -> no type (inbox)' }
  if ($type -eq 'task')   { $newtype = 'leaf'; $pkey = 'shoot';  Note 'Task -> Leaf' }
  if ($type -eq 'shoot')  { $pkey = 'branch' }
  if ($type -eq 'branch') { $newtype = 'tree'; $pkey = 'tree';   Note 'Branch -> Tree' }

  $O = New-Object System.Collections.Generic.List[string]
  # Short names: the mobile app cuts long ones off. Never overwrites a value.
  $rename = @{ 'next_visit_on' = 'visit_due'; 'created_on' = 'created'; 'finished_on' = 'done'; 'finished' = 'done'; 'parents' = 'related' }
  $keys = @($entries | ForEach-Object { $_.Key })
  if ($e -gt 0) {
    $O.Add('---')
    foreach ($en in $entries) {
      $k = $en.Key
      if ($k -eq 'type') {
        if ($type -eq 'seed') { continue }
        if ($newtype -ne $type) { $O.Add("type: $newtype"); continue }
      } elseif ($pkey -ne '' -and $k -eq $pkey) {
        Note "$k -> related"
        if ($en.Val -eq '[]') { $O.Add('related: []') }
        elseif ($en.Val -ne '') { $O.Add('related:'); $O.Add('  - ' + $en.Val) }
        else { $O.Add('related:'); for ($i = $en.Start + 1; $i -le $en.End; $i++) { $O.Add($L[$i]) } }
        continue
      } elseif ($k -eq 'state') {
        $s = Unq $en.Val
        if ($s -eq 'Blocked') { $O.Add('state: Dormant'); Note 'Blocked -> Dormant'; $kept.Add('was Blocked'); continue }
        if ($s -eq 'Overwatered') { $O.Add('state: Drowning'); Note 'Overwatered -> Drowning'; continue }
      } elseif ($rename.ContainsKey($k)) {
        $nk = $rename[$k]
        if ($keys -contains $nk) { Note "$k left: $nk is already set" }
        else {
          $O.Add($nk + ':' + $L[$en.Start].Substring($k.Length + 1)); Note "$k -> $nk"
          for ($i = $en.Start + 1; $i -le $en.End; $i++) { $O.Add($L[$i]) }
          continue
        }
      } elseif ($k -eq 'due_on' -or $k -eq 'visited_on' -or $k -eq 'interval_days') {
        $s = Unq $en.Val
        Note "$k retired"
        if ($s -ne '') {
          if ($k -eq 'due_on') { $kept.Add("due $s") }
          if ($k -eq 'visited_on') { $kept.Add("last visited $s") }
          if ($k -eq 'interval_days') { $kept.Add("visit every $s days") }
        }
        continue
      }
      for ($i = $en.Start; $i -le $en.End; $i++) { $O.Add($L[$i]) }
    }
    $hasNv = $false
    foreach ($en in $entries) { if ($en.Key -eq 'next_visit_on' -or $en.Key -eq 'visit_due') { $hasNv = $true } }
    if (($newtype -eq 'tree' -or $newtype -eq 'shoot' -or $newtype -eq 'leaf') -and -not $hasNv) {
      $O.Add('visit_due:'); Note 'visit_due added'
    }
    $O.Add('---')
    if ($O.Count -eq 2) { $O.Clear(); Note 'empty properties block removed' }
  }

  $map = @{
    '![[Tasks.base#For this Shoot]]'       = '![[Leaves.base#On this Shoot|no-toolbar]]'
    '![[Tasks.base#All for this Shoot]]'   = '![[Leaves.base#On this Shoot|no-toolbar]]'
    '![[Tasks.base#Standup]]'              = '![[Leaves.base#Standup]]'
    '![[Tasks.base#Open]]'                 = '![[Leaves.base#Open]]'
    '![[Tasks.base#Loose]]'                = '![[Leaves.base#Open]]'
    '![[Tasks.base#Pruned]]'               = '![[Pruned.base#Pruned]]'
    '![[Seeds.base#Seeds]]'                = '![[Inbox.base#Inbox]]'
    '![[Trees.base#Trees]]'                = '![[Trees.base#All Trees]]'
    '![[Branches.base#All Branches]]'      = '![[Trees.base#All Trees]]'
    '![[Branches.base#Pruned]]'            = '![[Pruned.base#Pruned]]'
    '![[Shoots.base#Dormant and Blocked]]' = '![[Shoots.base#Dormant Shoots]]'
  }
  # A Tree's views: headed sections, embedded with |no-toolbar (quiet-views.css).
  # 2.2 notes with the first layout (Part of + four bare embeds) are updated too.
  $rt = '![[Trees.base#Related Trees|no-toolbar]]'
  # A Tree's Shoots are wide cards (|no-toolbar wide); a Shoot's Leaves table is quiet too.
  $sh = '![[Shoots.base#On this Tree|no-toolbar wide]]'
  $ls = '![[Leaves.base#On this Shoot|no-toolbar]]'
  $lv = '![[Leaves.base#On this Tree|no-toolbar]]'
  function Section([string]$head, [string]$embed) {
    if ($O.Count -gt 0 -and $O[$O.Count - 1] -ne '') { $O.Add('') }
    $O.Add($head); $O.Add($embed)
  }
  $start = if ($e -gt 0) { $e + 1 } else { 0 }
  for ($i = $start; $i -lt $n; $i++) {
    $line = $L[$i]; $t = $line.Trim()
    if ($t -eq '## Tree Remarks') { $O.Add('## Visit log'); Note 'Tree Remarks -> Visit log'; continue }
    if ($t -eq '![[Shoots.base#On this Branch]]' -or $t -eq '![[Branches.base#On this Tree]]') {
      if ($O.Count -gt 0 -and ($O[$O.Count - 1] -eq '## Branches' -or $O[$O.Count - 1] -eq '## Shoots')) { $O.RemoveAt($O.Count - 1) }
      Section '## Related Trees' $rt; Section '## Shoots' $sh; Section '## Open Leaves' $lv
      Note 'views embed updated'; continue
    }
    if ($t -eq '![[Trees.base#Part of]]') { Note 'Part of view removed'; continue }
    if ($t -eq '![[Trees.base#Related Trees]]') { Section '## Related Trees' $rt; Note 'Tree views tidied'; continue }
    if ($t -eq '![[Shoots.base#On this Tree]]') { Section '## Shoots' $sh; Note 'Tree views tidied'; continue }
    if ($t -eq '![[Leaves.base#On this Tree]]') { Section '## Open Leaves' $lv; Note 'Tree views tidied'; continue }
    # 2.2 notes from before the wide Shoot cards and the quiet Shoot table.
    if ($t -eq '![[Shoots.base#On this Tree|no-toolbar]]') { $O.Add($sh); Note 'Shoots as wide cards'; continue }
    if ($t -eq '![[Leaves.base#On this Shoot]]') { $O.Add($ls); Note 'Leaves table quietened'; continue }
    if ($map.ContainsKey($t)) {
      $r = $map[$t]
      if ($r -eq $ls -and $O.Count -gt 0 -and $O[$O.Count - 1] -eq '## Tasks') { $O.RemoveAt($O.Count - 1) }
      $O.Add($r); Note 'views embed updated'; continue
    }
    $O.Add($line)
  }

  if ($kept.Count -gt 0) {
    $O.Add('')
    $O.Add('> Migrated from v2.1: ' + ($kept -join '; ') + '.')
  }

  return [pscustomobject]@{ Lines = $O; Changes = ($script:changes -join '; '); NewType = $newtype }
}

$Folders = @{ 'tree' = 'Trees'; 'shoot' = 'Shoots'; 'leaf' = 'Leaves'; 'reference' = 'Reference' }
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
  if ($res.Changes -eq '') { continue }
  $count++
  $dir = if ($parts.Count -gt 1) { ($parts[0..($parts.Count - 2)] -join '\') } else { '.' }
  $where = ''
  if ($Folders.ContainsKey($res.NewType) -and $dir -ne $Folders[$res.NewType]) {
    $dest = $Folders[$res.NewType]
    if (Test-Path -LiteralPath (Join-Path (Join-Path $Vault $dest) $f.Name)) { $where = " (stays put: a note of that name is already in $dest\)" }
    else { $where = " (then filed into $dest\)" }
  }
  if ($res.NewType -eq '' -and $dir -eq 'Seeds') { $where = ' (then moved to Inbox\)' }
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
$OldFiles = @('Templates\Seed.md', 'Templates\Task.md', 'Templates\Branch.md', 'Templates\Blocked.md', 'Bases\Branches.base', 'Bases\Seeds.base', 'Bases\Tasks.base')
if (-not $Apply) {
  Write-Output ''
  Write-Output 'Would then:'
  foreach ($o in $OldFiles) { if (Test-Path -LiteralPath (Join-Path $Vault $o)) { Write-Output "  remove the v2.1 file $o (it's in the backup)" } }
  Write-Output '  copy in the v2.2 Templates\, Bases\ and Views\ (replacing files of the same name)'
  if (Test-Path -LiteralPath (Join-Path $Vault 'Tending.md')) { Write-Output "  remove the v2.1 Tending.md (it's in the backup; the new one is Views\Tending.md)" }
  if (Test-Path -LiteralPath (Join-Path $Vault 'Views\Tending (v2.1).md')) { Write-Output "  remove Views\Tending (v2.1).md (it's in the backup)" }
  if ((Test-Path -LiteralPath (Join-Path $Vault 'Views\Parked.md')) -and -not (Test-Path -LiteralPath (Join-Path $Vault 'Views\Dormant.md'))) { Write-Output '  rename Views\Parked.md to Views\Dormant.md (and its bookmark)' }
  Write-Output '  update settings: property types, CSS snippets, new notes go to Inbox\'
  Write-Output '  make folders Inbox, Trees, Shoots, Leaves, Reference; move untyped notes from Seeds\ to Inbox\'
  Write-Output '  file every typed note into its folder, then remove the Seeds, Tasks and Branches folders if empty'
  Write-Output ''
  if ($Destination -ne '') {
    Write-Output "Dry run: $count notes would change, in a copy at $Destination. Nothing was changed. Run again with -Apply to make the copy and migrate it."
  } else {
    Write-Output "Dry run: $count notes would change. Nothing was changed. Run again with -Apply to migrate (a backup is made first)."
  }
  exit 0
}

foreach ($o in $OldFiles) {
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
foreach ($v in (Get-ChildItem -LiteralPath (Join-Path $New 'Views') -File -Filter '*.md')) {
  $dest = Join-Path (Join-Path $Vault 'Views') $v.Name
  if (Test-Path -LiteralPath $dest) { Say "LEFT Views\$($v.Name) (already there)" } else { Copy-Item -LiteralPath $v.FullName -Destination $dest }
}
Say 'INSTALLED v2.2 Templates, Bases and Views'

$snip = Join-Path $Vault '.obsidian\snippets'
New-Item -ItemType Directory -Force -Path $snip | Out-Null
Copy-Item -Path (Join-Path $New '.obsidian\snippets\*.css') -Destination $snip -Force
$ap = Join-Path $Vault '.obsidian\appearance.json'
if (-not (Test-Path -LiteralPath $ap)) {
  Copy-Item -LiteralPath (Join-Path $New '.obsidian\appearance.json') -Destination $ap
} else {
  $apText = [System.IO.File]::ReadAllText($ap, $Utf8)
  if ($apText -match '"enabledCssSnippets"\s*:\s*\[') {
    foreach ($sn in @('hide-templates', 'hide-bases', 'quiet-views')) {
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
  $appText = [regex]::Replace($appText, '"newFileFolderPath":\s*"[^"]*"', '"newFileFolderPath": "Inbox"')
  [System.IO.File]::WriteAllText($app, $appText, $Utf8)
  Say 'SETTINGS new notes now go to Inbox\'
} else {
  Say "SETTINGS couldn't set the new-notes folder: set it by hand (Settings > Files and links > Default location for new notes: Inbox)"
}
Say 'SETTINGS property types and CSS snippets updated'

foreach ($d in @('Inbox', 'Trees', 'Shoots', 'Leaves', 'Reference')) { New-Item -ItemType Directory -Force -Path (Join-Path $Vault $d) | Out-Null }

& (Join-Path $PSScriptRoot 'sort-notes.ps1') -Vault $Vault -Apply | ForEach-Object { Say $_ }

# Whatever is left in Seeds\ is untyped (or of an unknown type): it goes to the inbox.
$seeds = Join-Path $Vault 'Seeds'
if (Test-Path -LiteralPath $seeds) {
  foreach ($s in (Get-ChildItem -LiteralPath $seeds -File -Filter '*.md')) {
    $dest = Join-Path (Join-Path $Vault 'Inbox') $s.Name
    if (Test-Path -LiteralPath $dest) { Say "LEFT Seeds\$($s.Name) (a note of that name is already in Inbox\)" }
    else { [System.IO.File]::Move($s.FullName, $dest); Say "MOVED Seeds\$($s.Name) -> Inbox\$($s.Name)" }
  }
}

foreach ($d in @('Seeds', 'Tasks', 'Branches')) {
  $p = Join-Path $Vault $d
  if ((Test-Path -LiteralPath $p) -and -not (Get-ChildItem -LiteralPath $p -Force)) {
    Remove-Item -LiteralPath $p -Force; Say "REMOVED empty folder $d\"
  }
}

Say ''
if ($Backup) { Say "Migrated: $count notes changed. Backup: $Backup" }
else { Say "Migrated: $count notes changed in $Vault. The v2.1 vault is untouched: $Source" }
Say "Next: open the vault, open Views\Tending, and check Odd notes. Log: $Log"
