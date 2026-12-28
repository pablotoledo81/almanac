# Almanac: move the notes in an existing 2.2 vault to the new layout, once.
# (Windows PowerShell 5.1 or later. There's no Mac version, on purpose.)
#
#   powershell -ExecutionPolicy Bypass -File one-off-move.ps1 -Vault "C:\path\to\vault"           dry run
#   powershell -ExecutionPolicy Bypass -File one-off-move.ps1 -Vault "C:\path\to\vault" -Apply    backs up, moves, and logs
#
# This file is plain ASCII, because PowerShell 5.1 misreads anything else without a byte-order mark.

param(
  [Parameter(Mandatory = $true)][string]$Vault,
  [switch]$Apply,
  [string]$BackupFolder = ''   # where the backup goes: next to the vault, unless you choose a folder outside it
)

$ErrorActionPreference = 'Stop'

$Utf8 = New-Object System.Text.UTF8Encoding($false, $true)   # stops at anything that isn't UTF-8
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$Skip = @('Templates', 'Views', 'Bases')                      # at the top of the vault
$SkipAnywhere = @('.obsidian', '.trash', '.almanac', '.git')

# ---------------------------------------------------------------------------
# What the notes look like, before and after
# ---------------------------------------------------------------------------
$Header = '![[Header.base#Header|no-toolbar alm-header]]'
$NewRelated = '![[Related.base#Related|no-toolbar alm-subgroups alm-related]]'

# Each kind's note as the 2.2 templates make it. DATE stands for the date it was made.
$OldNotes = New-Object System.Collections.Hashtable ([StringComparer]::Ordinal)
$OldNotes['tree'] = @('---', 'type: tree', 'related:', 'state: Healthy', 'visit_due:', 'created: DATE', 'cssclasses:', '  - alm-tree', '---', '',
    $Header, '', '## Open leaves', '![[Leaves.base#On this Tree|no-toolbar]]', '', '## Shoots', '![[Shoots.base#On this Tree|no-toolbar]]', '',
    '## Related trees', '![[Trees.base#Related Trees|no-toolbar]]')
$OldNotes['shoot'] = @('---', 'type: shoot', 'related:', 'state: Active', 'visit_due:', 'created: DATE', 'done:', 'cssclasses:', '  - alm-shoot', '---', '',
    $Header, '', '## Leaves', '![[Leaves.base#On this Shoot|no-toolbar]]', '', '## Related', '![[Related.base#Named here|no-toolbar]]')
$OldNotes['leaf'] = @('---', 'type: leaf', 'related:', 'state: Active', 'visit_due:', 'created: DATE', 'done:', 'cssclasses:', '  - alm-leaf', '---', '',
    $Header, '', '## Related', '![[Related.base#Named here|no-toolbar]]')
$OldNotes['reference'] = @('---', 'type: reference', '---')

# The old lists.
$OldLines = @($OldNotes.Values | ForEach-Object { $_ } | Where-Object { $_.StartsWith('![[') -and $_ -cne $Header } | Select-Object -Unique)

function Get-NewBody([string[]]$Writing) {
  if ($Writing.Count -eq 0) { $Writing = @('') }
  return @('', $Header, '## Description') + $Writing + @('', '## Related', $NewRelated)
}

# ---------------------------------------------------------------------------
# Working out one note's change
# ---------------------------------------------------------------------------
# The value of `type`, or '' if there's none. Read the way sort-notes reads it.
function Get-NoteType([string[]]$Lines) {
  if ($Lines[0] -cne '---') { return '' }
  for ($i = 1; $i -lt $Lines.Count -and $Lines[$i] -cne '---'; $i++) {
    if ($Lines[$i] -cmatch '^type:') { return $Lines[$i].Substring(5).Replace('"', '').Replace("'", '').Trim() }
  }
  return ''
}

# The file's creation or modified date, whichever is earlier.
function Get-FileDate([string]$Path) {
  $made = [System.IO.File]::GetCreationTime($Path); $changed = [System.IO.File]::GetLastWriteTime($Path)
  if ($changed -lt $made) { $made = $changed }
  return $made.ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
}

# Lines without the blank ones at either end.
function Get-Trimmed([string[]]$Lines) {
  $a = 0; $b = $Lines.Count - 1
  while ($a -le $b -and $Lines[$a].Trim() -eq '') { $a++ }
  while ($b -ge $a -and $Lines[$b].Trim() -eq '') { $b-- }
  if ($a -gt $b) { return , @() }
  return , @($Lines[$a..$b])
}

# Is this note on the new layout already?
function Test-NewLayout([string[]]$Lines) {
  $end = [array]::IndexOf($Lines, '---', 1)
  if ($Lines[0] -cne '---' -or $end -lt 0) { return $false }
  $properties = $Lines[0..$end]; $body = $Lines[$end..($Lines.Count - 1)]
  foreach ($p in 'related:', 'visit_due:', 'created:') {
    if (-not ($properties | Where-Object { $_.StartsWith($p, [StringComparison]::Ordinal) })) { return $false }
  }
  if ($properties -cnotcontains '  - alm-note' -or $properties -cmatch '^  - alm-(tree|shoot|leaf)$') { return $false }
  if ($body -cnotcontains $Header -or $body -cnotcontains $NewRelated) { return $false }
  return -not ($body | Where-Object { $OldLines -ccontains $_ })
}

# What should happen to one note: New is its new text, or $null to leave it alone, and Why says why.
function Get-Plan([string]$Path, [string]$Rel) {
  $leave = { param($why) [pscustomobject]@{ Rel = $Rel; Path = $Path; Old = $null; New = $null; Why = $why } }
  try { $text = $Utf8.GetString([System.IO.File]::ReadAllBytes($Path)) }
  catch [System.ArgumentException] { return & $leave "isn't UTF-8 text, so it can't be read safely" }
  catch { return & $leave "can't be read: $($_.Exception.Message)" }

  $mark = [string][char]0xFEFF
  $lines = $text.TrimStart($mark).Replace("`r", '').Split("`n")
  $type = Get-NoteType $lines
  $inSeeds = $Rel -like 'Seeds/*'
  if ($type -eq '' -and -not $inSeeds) { return & $leave "no type, and not in Seeds" }
  if ($type -ne '' -and -not $OldNotes.ContainsKey($type)) { return & $leave "unknown type: $type" }
  if (Test-NewLayout $lines) { return & $leave 'already on the new layout' }
  if ($text.Contains("`r")) { return & $leave "Windows line endings, which this script can't handle yet" }

  if ($text.StartsWith($mark, [StringComparison]::Ordinal)) { return & $leave "a byte-order mark, which this script can't handle yet" }

  $classes = @('cssclasses:', '  - alm-note')
  if ($type -eq '') {
    if ($lines[0] -ceq '---') { return & $leave "a Seed with properties, which this script can't handle yet" }
    if ($lines | Where-Object { $OldLines -ccontains $_.Trim() -or $_ -match '^\s*(!\[\[Header\.base|#+\s+(Description|Related|Related trees)\s*$)' }) {
      return & $leave "a Seed with an Almanac heading or list in it, which this script can't handle yet"
    }
    $new = @('---', 'related:', 'visit_due:', "created: $(Get-FileDate $Path)") + $classes + @('---') + (Get-NewBody (Get-Trimmed $lines))
  } else {
    # Only a note that's still exactly what its template made, whatever the date.
    $old = $OldNotes[$type] -join "`n"
    $dates = @($lines | Where-Object { $_ -cmatch '^created: \d{4}-\d\d-\d\d$' })
    if ($dates.Count -eq 1) { $old = $old.Replace('created: DATE', $dates[0]) }
    if ($text.TrimEnd("`n") -cne $old) { return & $leave "changed since its template was applied, which this script can't handle yet" }
    $end = [array]::IndexOf($lines, '---', 1)
    if ($type -ceq 'reference') {
      $new = $lines[0..($end - 1)] + @('related:', 'visit_due:', "created: $(Get-FileDate $Path)") + $classes + @('---')
    } else {
      $new = $lines[0..$end] -creplace '^  - alm-(tree|shoot|leaf)$', '  - alm-note'
    }
    $new += Get-NewBody @()
  }
  return [pscustomobject]@{ Rel = $Rel; Path = $Path; Old = $text; New = ($new -join "`n") + "`n"; Why = '' }
}

# The lines in $From that aren't in $To, leaving out blank ones.
function Get-Missing([string]$From, [string]$To) {
  $count = New-Object 'System.Collections.Generic.Dictionary[string,int]' ([StringComparer]::Ordinal)
  foreach ($l in $To.Split("`n")) { $n = 0; [void]$count.TryGetValue($l, [ref]$n); $count[$l] = $n + 1 }
  foreach ($l in $From.Split("`n")) {
    if ($l.Trim() -eq '') { continue }
    $n = 0; [void]$count.TryGetValue($l, [ref]$n)
    if ($n -gt 0) { $count[$l] = $n - 1 } else { $l }
  }
}

# ---------------------------------------------------------------------------
# The vault
# ---------------------------------------------------------------------------
function Stop-Run([string]$Why) { [Console]::Error.WriteLine("Stopping: $Why"); exit 1 }

# A symbolic link or a junction. OneDrive's files count as links to Windows, but not here.
function Test-Link($Item) {
  if (-not ($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { return $false }
  return @('SymbolicLink', 'Junction') -contains (Get-Item -LiteralPath $Item.FullName -Force).LinkType
}

# Everything in the vault, in order: Rel is the path inside it, with forward slashes. Links aren't followed.
function Get-Everything([string]$Root) {
  $found = New-Object 'System.Collections.Generic.SortedDictionary[string,object]' ([StringComparer]::Ordinal)
  $queue = New-Object 'System.Collections.Generic.Queue[string]'
  $queue.Enqueue('')
  while ($queue.Count) {
    $dir = $queue.Dequeue()
    foreach ($i in Get-ChildItem -LiteralPath ([System.IO.Path]::Combine($Root, $dir)) -Force) {
      $rel = if ($dir) { "$dir/$($i.Name)" } else { $i.Name }
      $kind = if (Test-Link $i) { 'link' } elseif ($i.PSIsContainer) { 'folder' } else { 'file' }
      $found[$rel] = [pscustomobject]@{ Rel = $rel; Path = $i.FullName; Kind = $kind }
      if ($kind -eq 'folder') { $queue.Enqueue($rel) }
    }
  }
  return $found.Values
}

# A path nothing uses yet, in case two runs start in the same second.
function Get-FreePath([string]$Path, [string]$End) {
  $free = "$Path$End"
  for ($n = 2; Test-Path -LiteralPath $free; $n++) { $free = "$Path-$n$End" }
  return $free
}

function Get-Hash([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }

# Copies the whole vault into the folder $To, dates included, and checks every file against the original.
function Copy-Vault($Items, [string]$To) {
  foreach ($i in $Items) {
    $copy = [System.IO.Path]::Combine($To, $i.Rel.Replace('/', [System.IO.Path]::DirectorySeparatorChar))
    if ($i.Kind -eq 'folder') { [System.IO.Directory]::CreateDirectory($copy) | Out-Null }
    if ($i.Kind -ne 'file') { continue }
    [System.IO.File]::Copy($i.Path, $copy)
    $attributes = [System.IO.File]::GetAttributes($copy)
    [System.IO.File]::SetAttributes($copy, 'Normal')   # a read-only file's dates can't be set
    [System.IO.File]::SetCreationTimeUtc($copy, [System.IO.File]::GetCreationTimeUtc($i.Path))
    [System.IO.File]::SetLastWriteTimeUtc($copy, [System.IO.File]::GetLastWriteTimeUtc($i.Path))
    [System.IO.File]::SetAttributes($copy, $attributes)
    if ((Get-Hash $copy) -ne (Get-Hash $i.Path)) { throw "the copy of $($i.Rel) doesn't match" }
  }
}

# Writes one note, and keeps its creation date. The new text is written in full elsewhere, then swapped in,
# so a full disk or an interrupted run can't cut a note short.
function Write-Note($Plan) {
  if ($Utf8.GetString([System.IO.File]::ReadAllBytes($Plan.Path)) -cne $Plan.Old) { throw 'it changed while the script was running' }
  $made = [System.IO.File]::GetCreationTimeUtc($Plan.Path)
  $new = [System.IO.Path]::Combine($Vault, '.almanac', 'one-off-move.tmp')
  try {
    [System.IO.File]::WriteAllBytes($new, $Utf8.GetBytes($Plan.New))
    [System.IO.File]::Replace($new, $Plan.Path, [NullString]::Value)
  } finally { [System.IO.File]::Delete($new) }
  if ([System.IO.File]::GetCreationTimeUtc($Plan.Path) -ne $made) { [System.IO.File]::SetCreationTimeUtc($Plan.Path, $made) }
}

function Say([string]$Text) {
  Write-Output $Text
  [System.IO.File]::AppendAllText($Log, $Text + "`n", $Utf8)
}

if (-not (Test-Path -LiteralPath $Vault -PathType Container)) { Stop-Run "no such folder: [$Vault] (check for a trailing backslash before the closing quote, or doubled quotes)" }
$Vault = (Resolve-Path -LiteralPath $Vault).ProviderPath
if ($Vault -ne [System.IO.Path]::GetPathRoot($Vault)) { $Vault = $Vault.TrimEnd('\', '/') }
if (-not (Test-Path -LiteralPath (Join-Path $Vault '.obsidian') -PathType Container)) { Stop-Run "$Vault has no .obsidian folder, so it doesn't look like a vault." }

# Work everything out before changing anything.
$everything = @(Get-Everything $Vault)
$links = @($everything | Where-Object { $_.Kind -eq 'link' })
$plans = @(foreach ($f in $everything) {
    if ($f.Kind -ne 'file' -or [System.IO.Path]::GetExtension($f.Rel) -ne '.md') { continue }
    $folders = @($f.Rel.Split('/') | Select-Object -SkipLast 1)
    if ($folders.Count -and $Skip -contains $folders[0]) { continue }
    if ($folders | Where-Object { $SkipAnywhere -contains $_ }) { continue }
    Get-Plan $f.Path $f.Rel
  })
$changes = @($plans | Where-Object { $null -ne $_.New })
$left = @($plans | Where-Object { $null -eq $_.New })

$backup = ''
if ($Apply -and $changes.Count) {
  if ($BackupFolder) {
    if (-not (Test-Path -LiteralPath $BackupFolder -PathType Container)) { Stop-Run "no such backup folder: [$BackupFolder]. Nothing was changed." }
    $BackupFolder = (Resolve-Path -LiteralPath $BackupFolder).ProviderPath
  } else {
    $BackupFolder = Split-Path -Parent $Vault
    if (-not $BackupFolder) { Stop-Run "there's no folder next to $Vault. Choose one with -BackupFolder. Nothing was changed." }
  }
  $slash = [System.IO.Path]::DirectorySeparatorChar
  if (($BackupFolder.TrimEnd('\', '/') + $slash).StartsWith($Vault.TrimEnd('\', '/') + $slash, [StringComparison]::OrdinalIgnoreCase)) {
    Stop-Run "the backup folder is inside the vault. Choose one outside it. Nothing was changed."
  }
  $backupName = if (Split-Path -Leaf $Vault) { (Split-Path -Leaf $Vault) -replace '[:\\/]', '' } else { 'vault' }
  $backup = Get-FreePath (Join-Path $BackupFolder "$backupName-backup-$Stamp") ''
  Write-Output "Backing up to $backup"
  # A link or a short name can hide that the folder is inside the vault, so see whether the backup turns up there.
  try {
    [System.IO.Directory]::CreateDirectory($backup) | Out-Null
    $inside = @(Get-Everything $Vault | Where-Object { $_.Rel.Split('/')[-1] -eq (Split-Path -Leaf $backup) }).Count
    if ($inside) { [System.IO.Directory]::Delete($backup) }
  } catch { Stop-Run "the backup couldn't be made: $($_.Exception.Message) Nothing was changed." }
  if ($inside) { Stop-Run "the backup folder is inside the vault. Choose one outside it. Nothing was changed." }
  try { Copy-Vault $everything $backup }
  catch { Stop-Run "the backup couldn't be made: $($_.Exception.Message) Nothing was changed. If $backup exists, it isn't complete, so delete it." }
}

$logDir = [System.IO.Path]::Combine($Vault, '.almanac', 'logs')
[System.IO.Directory]::CreateDirectory($logDir) | Out-Null
$logName = if ($Apply) { 'one-off-move' } else { 'one-off-move-dry-run' }
$Log = Get-FreePath (Join-Path $logDir "$logName-$Stamp") '.log'

if ($Apply) { Say 'Almanac one-off move' } else { Say 'DRY RUN of the Almanac one-off move. Nothing was changed.' }
Say "Vault: $Vault"
if ($backup) { Say "Backup: $backup" }
Say ''

$failed = 0
foreach ($p in $changes) {
  if ($Apply) {
    try { Write-Note $p } catch { $failed++; Say "FAILED $($p.Rel): $($_.Exception.Message)"; continue }
    Say "CHANGED $($p.Rel)"
  } else {
    Say "WOULD CHANGE $($p.Rel)"
  }
  foreach ($l in Get-Missing $p.Old $p.New) { Say "    - $l" }
  foreach ($l in Get-Missing $p.New $p.Old) { Say "    + $l" }
}
Say ''
foreach ($p in $left) { Say "LEFT $($p.Rel): $($p.Why)" }
foreach ($l in $links) { Say "LEFT $($l.Rel): a link to somewhere else, so it wasn't followed or backed up" }
Say ''
if ($Apply) { Say "Done: $($changes.Count - $failed) changed, $($left.Count) left alone, $failed failed." }
else { Say "$($changes.Count) would change, $($left.Count) would be left alone. Run again with -Apply to change them." }
Write-Output "Log: $Log"
if ($failed) { exit 1 }
