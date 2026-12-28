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
$NoteClass = @('cssclasses:', '  - alm-note')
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

# The old lists, and the headings the templates put above them.
$OldLists = @($OldNotes.Values | ForEach-Object { $_ } | Where-Object { $_.StartsWith('![[') -and $_ -cne $Header } | Select-Object -Unique)
$OldHeadings = @($OldNotes.Values | ForEach-Object { $_ } | Where-Object { $_.StartsWith('## ') } | Select-Object -Unique)
$OldRelatedHeadings = @('## Related', '## Related trees')      # with a list under them these always go, and text there moves

# The new body, around what someone wrote.
function Get-NewBody([string[]]$Writing) {
  if ($Writing.Count -eq 0) { $Writing = @('') }
  $top = @('', $Header)
  if ((Get-Roles $Writing) -ccontains 'description') {
    if ($Writing[0] -cnotmatch $AnyHeading) { $top += '' }
    if ($Writing[-1].TrimEnd() -ceq '## Description') { $Writing += '' }   # room to write, as in the template
  } else { $top += '## Description' }
  return $top + $Writing + @('', '## Related', $NewRelated)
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

# Which lines sit inside a code block or a comment, where nothing counts as a known line or a heading.
# Open is the kind of block that's still open at the end, or ''.
function Get-Blocks([string[]]$Lines) {
  $inside = New-Object bool[] $Lines.Count
  $fence = ''; $least = 0; $most = 0   # the fence that opened a code block, and how far in its lines and its end can be
  $close = ''                          # what ends the comment we're in
  for ($i = 0; $i -lt $Lines.Count; $i++) {
    $l = $Lines[$i].Replace("`t", '    ')
    $indent = $l.Length - $l.TrimStart().Length
    if ($fence -and $l.Trim() -and $indent -lt $least) { $fence = '' }   # the list item it was in has ended
    if ($fence) {
      $inside[$i] = $true
      $end = $l.Trim()
      if ($indent -le $most -and $end.Length -ge $fence.Length -and $end.Trim($fence[0]) -eq '') { $fence = '' }
      continue
    }
    if (-not $close -and $l -cmatch '^(\s*(?:(?:[-*+]|\d{1,9}[.)])\s+)*)(`{3,}(?=[^`]*$)|~{3,})') {
      $inside[$i] = $true
      $fence = $Matches[2]
      $inList = $Matches[1].Trim() -ne '' -or $indent -gt 3
      $least = if ($inList) { $Matches[1].Length } else { 0 }
      $most = $Matches[1].Length + 3
      continue
    }
    # Comments: %% to %%, or <!-- to -->, but not in `code`.
    $inside[$i] = $close -ne ''
    $rest = if ($close) { $l } else { $l -creplace '(?<!`)(`+)(?!`).*?(?<!`)\1(?!`)', '' }
    while ($true) {
      if ($close) {
        $at = $rest.IndexOf($close, [StringComparison]::Ordinal)
        if ($at -lt 0) { break }
        $rest = $rest.Substring($at + $close.Length); $close = ''
      }
      if ($rest -cnotmatch '%%|<!--') { break }
      $close = if ($Matches[0] -ceq '%%') { '%%' } else { '-->' }
      $rest = $rest.Substring($rest.IndexOf($Matches[0], [StringComparison]::Ordinal) + $Matches[0].Length)
    }
  }
  $open = if ($fence) { 'code block' } elseif ($close) { 'comment' } else { '' }
  return [pscustomobject]@{ Inside = $inside; Open = $open }
}

# What each line of a body is: header, list, new list, description, heading (level 1 or 2), or text.
$AnyHeading = '^ {0,3}#{1,6}(\s|$)'
function Get-Roles([string[]]$Lines) {
  $inside = (Get-Blocks $Lines).Inside
  $roles = @(for ($i = 0; $i -lt $Lines.Count; $i++) {
      $l = $Lines[$i].TrimEnd()
      if ($inside[$i]) { 'text' }
      elseif ($l -ceq $Header) { 'header' }
      elseif ($l -ceq $NewRelated) { 'new list' }
      elseif ($OldLists -ccontains $l) { 'list' }
      elseif ($l -ceq '## Description') { 'description' }
      elseif ($l -cmatch '^ {0,3}#{1,2}(\s|$)') { 'heading' }
      else { 'text' }
    })
  return , $roles
}

# Takes the old header, lists and headings out of a body. Writing is what's left, in its new order,
# and Notes is what to say about it in the log.
function Get-Writing([string[]]$Lines) {
  $roles = Get-Roles $Lines
  $isKnown = @('header', 'list', 'new list')
  $go = New-Object bool[] $Lines.Count     # known lines, which go
  $move = New-Object bool[] $Lines.Count   # text that moves to the end
  $notes = @()
  for ($i = 0; $i -lt $Lines.Count; $i++) {
    if ($isKnown -ccontains $roles[$i]) { $go[$i] = $true; continue }
    $heading = $Lines[$i].TrimEnd()
    if ($roles[$i] -cne 'heading' -or $OldHeadings -cnotcontains $heading) { continue }
    # What's under this heading, up to the next one or a second header.
    $hasList = $false; $hasText = $false
    for ($end = $i + 1; $end -lt $Lines.Count -and @('header', 'heading', 'description') -cnotcontains $roles[$end]; $end++) {
      if ($isKnown -ccontains $roles[$end]) { $hasList = $true } elseif ($Lines[$end].Trim()) { $hasText = $true }
    }
    if (-not $hasList) { continue }   # someone's own heading
    if ($OldRelatedHeadings -ccontains $heading) {
      $go[$i] = $true
      if ($hasText) {
        for ($j = $i + 1; $j -lt $end; $j++) { $move[$j] = $true }
        $notes += "moved the text under $heading to the end of your writing"
      }
    } elseif ($hasText) { $notes += "kept $heading, as you wrote under it" }
    else { $go[$i] = $true }
  }

  # What's left is in pieces, with a blank line between each and the next.
  $writing = @()
  foreach ($moving in $false, $true) {
    $piece = @()
    for ($i = 0; $i -le $Lines.Count; $i++) {
      if ($i -lt $Lines.Count -and -not $go[$i] -and $move[$i] -eq $moving) { $piece += $Lines[$i]; continue }
      $piece = Get-Trimmed $piece
      if ($piece.Count) {
        if ($writing.Count) { $writing += '' }
        $writing += $piece
      }
      $piece = @()
    }
  }
  $roles = Get-Roles $writing
  for ($i = 0; $i -lt $writing.Count; $i++) {
    if ($roles[$i] -ceq 'heading' -and $writing[$i].TrimEnd() -ceq '## Related') { $notes += 'kept your own ## Related, so the note now has two'; break }
  }
  $inside = (Get-Blocks $writing).Inside
  for ($i = 0; $i -lt $writing.Count; $i++) {
    if ($inside[$i] -and $OldLists -ccontains $writing[$i].TrimEnd()) { $notes += 'left an old list as it was, inside a code block or a comment'; break }
  }
  return [pscustomobject]@{ Writing = $writing; Notes = $notes }
}

# Is this note on the new layout already?
function Test-NewLayout([string[]]$Lines) {
  $end = [array]::IndexOf($Lines, '---', 1)
  if ($Lines[0] -cne '---' -or $end -lt 0) { return $false }
  $properties = $Lines[0..$end]
  foreach ($p in 'related:', 'visit_due:', 'created:') {
    if (-not ($properties | Where-Object { $_.StartsWith($p, [StringComparison]::Ordinal) })) { return $false }
  }
  if (-not ($properties -cmatch '^\s*- alm-note$') -or $properties -cmatch '^\s*- ["'']?alm-(tree|shoot|leaf)["'']?\s*$') { return $false }
  $roles = Get-Roles @($Lines | Select-Object -Skip ($end + 1))
  return $roles -ccontains 'header' -and $roles -ccontains 'new list' -and $roles -cnotcontains 'list'
}

# A note's properties with the new class, and with the ones a Reference never had. Every other line stays as it is.
# Why says what this script can't handle yet, or is ''.
function Get-NewProperties([string[]]$Lines, [string]$Type, [string]$Path) {
  $stop = { param($why) [pscustomobject]@{ Lines = @(); Why = $why } }
  $values = New-Object System.Collections.Hashtable ([StringComparer]::Ordinal)
  $key = ''; $new = @(); $hasClass = $false
  foreach ($l in $Lines) {
    if ($l -cmatch '^([^\s:#"''\[\]{}-][^:]*):(?:\s+(.*))?$') {
      $key = $Matches[1]
      if ($values.ContainsKey($key)) { return & $stop "has the property $key twice" }
      $values[$key] = "$($Matches[2])".Trim()
      if ($key -ceq 'cssclasses' -and $values[$key]) { return & $stop 'has its classes on one line' }
    } elseif ($key -eq '' -or $l -cnotmatch '^(\s+\S|- )') { return & $stop "has a line in its properties that isn't one: $l" }
    elseif ($key -ceq 'cssclasses' -and $l -cmatch '^(\s*- )["'']?alm-(tree|shoot|leaf|note)["'']?\s*$') {
      if ($hasClass) { continue }
      $l = $Matches[1] + 'alm-note'; $hasClass = $true
    }
    $new += $l
  }
  if ($values.ContainsKey('created') -and $values['created'] -eq '') { return & $stop 'has a blank created' }
  $missing = @('related', 'visit_due', 'created' | Where-Object { -not $values.ContainsKey($_) })
  if ($Type -cne 'reference' -and $missing.Count) { return & $stop "has no $($missing -join ' or ')" }
  if (-not $hasClass -and ($Type -cne 'reference' -or $values.ContainsKey('cssclasses'))) { return & $stop 'has no Almanac class' }
  foreach ($p in $missing) { $new += if ($p -ceq 'created') { "created: $(Get-FileDate $Path)" } else { "${p}:" } }
  if (-not $hasClass) { $new += $NoteClass }
  return [pscustomobject]@{ Lines = $new; Why = '' }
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

  if ($type -eq '') {
    if ($lines[0] -ceq '---') { return & $leave "a Seed with properties, which this script can't handle yet" }
    $body = $lines
    $new = @('---', 'related:', 'visit_due:', "created: $(Get-FileDate $Path)") + $NoteClass + @('---')
  } else {
    $end = [array]::IndexOf($lines, '---', 1)
    if ($end -lt 0) { return & $leave "its properties have no closing ---, so they can't be read safely" }
    $properties = Get-NewProperties $lines[1..($end - 1)] $type $Path
    if ($properties.Why) { return & $leave "$($properties.Why), which this script can't handle yet" }
    $new = @('---') + $properties.Lines + @('---')
    $body = @($lines | Select-Object -Skip ($end + 1))
  }
  $open = (Get-Blocks $body).Open
  if ($open) { return & $leave "ends in an unclosed $open, so the new Related list would land inside it" }
  $kept = Get-Writing $body
  $new += Get-NewBody $kept.Writing
  $newText = ($new -join "`n") + "`n"
  if ($newText -ceq $text) { return & $leave 'already on the new layout' }
  return [pscustomobject]@{ Rel = $Rel; Path = $Path; Old = $text; New = $newText; Notes = $kept.Notes; Why = '' }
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
  foreach ($l in $p.Notes) { Say "    $l" }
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
