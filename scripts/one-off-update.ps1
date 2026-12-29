# Almanac: update an existing 2.2 vault's own files to the new layout, once: the lists, pages, templates,
# styling and bookmarks. Run one-off-move.ps1 first. This won't run without the backup that makes.
# (Windows PowerShell 5.1 or later. There's no Mac version, on purpose.)
#
#   powershell -ExecutionPolicy Bypass -File one-off-update.ps1 -Vault "C:\path\to\vault"           dry run
#   powershell -ExecutionPolicy Bypass -File one-off-update.ps1 -Vault "C:\path\to\vault" -Apply    updates, and logs
#
# The new files come from the vault folder next to this script's own folder, so keep the two together.
#
# This file is plain ASCII, because PowerShell 5.1 misreads anything else without a byte-order mark.

param(
  [Parameter(Mandatory = $true)][string]$Vault,
  [switch]$Apply,
  [string]$New = ''   # where the new files are: the vault folder this script came with, unless you say (the tests do)
)

$ErrorActionPreference = 'Stop'
if (-not $New) { $New = Join-Path (Split-Path -Parent $PSScriptRoot) 'vault' }

$Utf8 = New-Object System.Text.UTF8Encoding($false, $true)
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$Folders = @('.obsidian/snippets', 'Bases', 'Templates', 'Views')   # what's copied in. Settings aren't, as they're the owner's
$OldFiles = @('Tree', 'Shoot', 'Leaf', 'Reference', 'Healthy', 'Thirsty', 'Drowning', 'Active', 'Waiting', 'Dormant', 'Done', 'Pruned' | ForEach-Object { "Templates/$_.md" }) +
  @('Tree', 'Shoot', 'Leaf' | ForEach-Object { "Templates/Layouts/Layout - $_.md" }) + 'Views/Dormant.md'
$Bookmarks = '.obsidian/bookmarks.json'

function Stop-Run([string]$Why) { [Console]::Error.WriteLine("Stopping: $Why Nothing was changed."); exit 1 }
function Get-In([string]$Root, [string]$Rel) { return [System.IO.Path]::Combine($Root, $Rel.Replace('/', [System.IO.Path]::DirectorySeparatorChar)) }
function Get-Hash([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Say([string]$Text) {
  Write-Output $Text
  [System.IO.File]::AppendAllText($Log, $Text + "`n", $Utf8)
}

# A symbolic link or a junction. OneDrive's files count as links to Windows, but not here.
function Test-Link([string]$Path) {
  $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
  return [bool]($item -and @('SymbolicLink', 'Junction') -contains $item.LinkType)
}

# The backup that one-off-move.ps1 made of this vault, or ''. It writes its log only once the backup is complete.
function Get-Backup {
  $logs = Get-In $Vault '.almanac/logs'
  if (-not (Test-Path -LiteralPath $logs)) { return '' }
  foreach ($f in Get-ChildItem -LiteralPath $logs -File | Where-Object { $_.Name -match '^one-off-move-\d.*\.log$' } | Sort-Object Name -Descending) {
    $text = [System.IO.File]::ReadAllText($f.FullName, $Utf8)
    if ($text -notmatch '(?m)^Vault: (.*)$' -or $Matches[1] -ne $Vault) { continue }   # a copied vault has the original's logs
    if ($text -match '(?m)^Backup: (.*)$' -and (Test-Path -LiteralPath $Matches[1] -PathType Container)) { return $Matches[1] }
  }
  return ''
}

# The bookmarks without any for the Dormant page. Everything else stays exactly as it's written.
function Remove-DormantBookmark([string]$Text) {
  [void]($Text.TrimStart([char]0xFEFF) | ConvertFrom-Json)   # stops if it's broken
  $from = 0
  while ($true) {
    # The next { } with no other { } in it, apart from any in quotes.
    $m = ([regex]'\{(?:[^{}"]|"(?:[^"\\]|\\.)*")*\}').Match($Text, $from)
    if (-not $m.Success) { break }
    $from = $m.Index + $m.Length
    $b = try { $m.Value | ConvertFrom-Json } catch { $null }
    if (-not $b -or $b.type -cne 'file' -or $b.path -cne 'Views/Dormant.md') { continue }
    # It goes with the comma after it, or the one before if it's last.
    $before = $Text.Substring(0, $m.Index); $after = $Text.Substring($from)
    if ($after -match '^\s*,\s*') { $after = $after.Substring($Matches[0].Length) } else { $before = $before -replace ',\s*$', '' }
    $Text = $before + $after
    $from = $before.Length
  }
  [void]($Text.TrimStart([char]0xFEFF) | ConvertFrom-Json)
  return $Text
}

# ---------------------------------------------------------------------------
# Is it safe to start?
# ---------------------------------------------------------------------------
if (-not (Test-Path -LiteralPath $Vault -PathType Container)) { Stop-Run "no such folder: [$Vault] (check for a trailing backslash before the closing quote, or doubled quotes)." }
$Vault = (Resolve-Path -LiteralPath $Vault).ProviderPath
if ($Vault -ne [System.IO.Path]::GetPathRoot($Vault)) { $Vault = $Vault.TrimEnd('\', '/') }
if (-not (Test-Path -LiteralPath (Join-Path $Vault '.obsidian') -PathType Container)) { Stop-Run "$Vault has no .obsidian folder, so it doesn't look like a vault." }
if (-not (Test-Path -LiteralPath $New -PathType Container)) { Stop-Run "the new files aren't in $New. Keep this script in the folder it came in." }
$New = (Resolve-Path -LiteralPath $New).ProviderPath.TrimEnd('\', '/')
$slash = [System.IO.Path]::DirectorySeparatorChar
if (($New + $slash).StartsWith($Vault.TrimEnd('\', '/') + $slash, [StringComparison]::OrdinalIgnoreCase)) { Stop-Run "the new files are inside the vault. Move the folder this script came in out of the vault." }
if (-not (Test-Path -LiteralPath (Get-In $New 'Templates/Almanac/Seed.md') -PathType Leaf)) { Stop-Run "there's no Templates\Almanac\Seed.md in $New. Get the one-off-move branch again." }
$backup = Get-Backup
if (-not $backup) { Stop-Run "there's no backup of this vault from one-off-move.ps1, or it's been moved. Run that first, with -Apply." }
if ($Apply -and (Get-Process -Name 'Obsidian' -ErrorAction SilentlyContinue)) { Stop-Run "Obsidian is open. Close it first, as it can write over the bookmarks." }

# ---------------------------------------------------------------------------
# Work everything out before changing anything
# ---------------------------------------------------------------------------
$copies = @(foreach ($folder in $Folders) {
    $root = Get-In $New $folder
    if (-not (Test-Path -LiteralPath $root -PathType Container)) { Stop-Run "there's no $folder folder in $New." }
    foreach ($f in Get-ChildItem -LiteralPath $root -Recurse -Force -File | Sort-Object FullName) {
      $rel = $f.FullName.Substring($New.Length + 1).Replace('\', '/')
      $to = Get-In $Vault $rel
      $word = if (-not (Test-Path -LiteralPath $to)) { 'ADD' } elseif ((Get-Hash $to) -ne (Get-Hash $f.FullName)) { 'REPLACE' } else { 'SAME' }
      [pscustomobject]@{ Rel = $rel; From = $f.FullName; To = $to; Word = $word }
    }
  })
$same = @($copies | Where-Object { $_.Word -eq 'SAME' }).Count
$copies = @($copies | Where-Object { $_.Word -ne 'SAME' })
$deletes = @($OldFiles | Where-Object { Test-Path -LiteralPath (Get-In $Vault $_) })

# A link leads outside the vault, to files the backup doesn't have.
$paths = @('.obsidian', 'Templates/Almanac', 'Templates/Layouts', $Bookmarks) + $Folders + @($copies | ForEach-Object { $_.Rel }) + $deletes
foreach ($rel in $paths) { if (Test-Link (Get-In $Vault $rel)) { Stop-Run "$rel is a link to somewhere else, so it isn't in the backup. Update this vault by hand." } }

$check = ''; $oldBookmarks = $null; $newBookmarks = $null
$bookmarksPath = Get-In $Vault $Bookmarks
if (Test-Path -LiteralPath $bookmarksPath) {
  try {
    $oldBookmarks = $Utf8.GetString([System.IO.File]::ReadAllBytes($bookmarksPath))
    $newBookmarks = Remove-DormantBookmark $oldBookmarks
  } catch {
    $newBookmarks = $oldBookmarks
    $check = "the bookmarks can't be read safely, so they weren't changed. If Dormant is there, remove it in Obsidian"
  }
}
$bookmarkGoes = -not [string]::Equals($oldBookmarks, $newBookmarks, [StringComparison]::Ordinal)

# ---------------------------------------------------------------------------
# Do it, or say what it would do
# ---------------------------------------------------------------------------
$logDir = Get-In $Vault '.almanac/logs'
$logName = if ($Apply) { 'one-off-update' } else { 'one-off-update-dry-run' }
$Log = Join-Path $logDir "$logName-$Stamp.log"
for ($n = 2; Test-Path -LiteralPath $Log; $n++) { $Log = Join-Path $logDir "$logName-$Stamp-$n.log" }

if ($Apply) { Say 'Almanac one-off update' } else { Say 'DRY RUN of the Almanac one-off update. Nothing was changed.' }
Say "Vault: $Vault"
Say "New files: $New"
Say "The old files are in: $backup"
Say ''

$done = @{ ADD = 'ADDED'; REPLACE = 'REPLACED'; DELETE = 'DELETED' }
$counts = @{ ADD = 0; REPLACE = 0; DELETE = 0 }
$failed = 0
# One change: does it if this isn't a dry run, and logs it.
function Invoke-Change([string]$Word, [string]$What, [scriptblock]$Do) {
  if ($Apply) {
    try { & $Do } catch { $script:failed++; Say "FAILED ${What}: $($_.Exception.Message)"; return }
    Say "$($done[$Word]) $What"
  } else { Say "WOULD $Word $What" }
  $counts[$Word]++
}

foreach ($c in $copies) {
  Invoke-Change $c.Word $c.Rel {
    [System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($c.To)) | Out-Null
    [System.IO.File]::Copy($c.From, $c.To, $true)
    if ((Get-Hash $c.To) -ne (Get-Hash $c.From)) { throw "it was copied, but isn't right" }
  }
}
# Nothing goes until every new file is in.
if (-not $failed) {
  foreach ($rel in $deletes) { Invoke-Change 'DELETE' $rel { [System.IO.File]::Delete((Get-In $Vault $rel)) } }
  if ($bookmarkGoes) { Invoke-Change 'DELETE' 'the Dormant bookmark' { [System.IO.File]::WriteAllBytes($bookmarksPath, $Utf8.GetBytes($newBookmarks)) } }
  $layouts = Get-In $Vault 'Templates/Layouts'
  if ($Apply -and (Test-Path -LiteralPath $layouts) -and -not (Get-ChildItem -LiteralPath $layouts -Force)) {
    try { [System.IO.Directory]::Delete($layouts) } catch { Say "The empty Templates/Layouts folder couldn't be deleted. You can delete it yourself." }
  }
}
if ($check) { Say "CHECK $check" }

Say ''
$total = $counts['ADD'] + $counts['REPLACE'] + $counts['DELETE']
Say "SUMMARY: $($counts['ADD']) $(if ($Apply) { 'added' } else { 'to add' }), $($counts['REPLACE']) $(if ($Apply) { 'replaced' } else { 'to replace' }), $($counts['DELETE']) $(if ($Apply) { 'deleted' } else { 'to delete' }), $failed failed, $same already right"
$with = if ($check) { ' See the CHECK line above.' } else { '' }
if ($failed) { Say "RESULT: DIDN'T FULLY WORK. See the FAILED lines above, then run it again. It only does what's left.$with" }
elseif (-not $total) { Say "RESULT: NOTHING TO DO. The vault's files are already the new ones.$with" }
elseif ($Apply) { Say "RESULT: WORKED. The vault's files are the new ones.$with" }
else { Say "RESULT: READY. Nothing was changed. Run again with -Apply to update the files.$with" }
Write-Output "Log: $Log"
if ($failed) { exit 1 }
