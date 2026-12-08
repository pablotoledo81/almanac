# Almanac v2.2: file each typed note into its kind's folder. (Windows PowerShell 5.1 or later.)
#
#   powershell -ExecutionPolicy Bypass -File sort-notes.ps1 -Vault "C:\path\to\vault"           dry run
#   powershell -ExecutionPolicy Bypass -File sort-notes.ps1 -Vault "C:\path\to\vault" -Apply    moves, and logs
#
# tree -> Trees\, shoot -> Shoots\, leaf -> Leaves\, reference -> Reference\.
# Never deletes and never overwrites: if a note of the same name is already in
# the target folder, the note is left where it is and reported.
# Untyped notes (Seeds) and notes of an unknown type are left alone.
# Skips .obsidian, .trash, .almanac, Templates, Bases and Views.
# Moving is safe for links: Obsidian finds [[links]] by note name.

param(
  [Parameter(Mandatory = $true)][string]$Vault,
  [switch]$Apply
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Vault -PathType Container)) { Write-Error "No such folder: [$Vault] (check for a trailing backslash before the closing quote, or doubled quotes)"; exit 1 }
$Vault = (Resolve-Path -LiteralPath $Vault).ProviderPath.TrimEnd('\', '/')
if (-not (Test-Path -LiteralPath (Join-Path $Vault '.obsidian') -PathType Container)) {
  Write-Error "Stopping: $Vault has no .obsidian folder, so it doesn't look like a vault."; exit 1
}

$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Skip = @('.obsidian', '.trash', '.almanac', 'Templates', 'Bases', 'Views', '.git')
$Folders = New-Object System.Collections.Hashtable ([StringComparer]::Ordinal)
$Folders['tree'] = 'Trees'
$Folders['shoot'] = 'Shoots'
$Folders['leaf'] = 'Leaves'
$Folders['reference'] = 'Reference'

function Get-NoteType([string]$Path) {
  $lines = [System.IO.File]::ReadAllText($Path, $Utf8) -split "`n"
  if ($lines.Count -lt 1 -or $lines[0].TrimEnd("`r") -cne '---') { return '' }
  for ($i = 1; $i -lt $lines.Count; $i++) {
    $l = $lines[$i].TrimEnd("`r")
    if ($l -ceq '---') { return '' }
    if ($l -cmatch '^type:') {
      $v = $l.Substring(5).Replace('"', '').Replace("'", '').Trim()
      return $v
    }
  }
  return ''
}

$Log = $null
if ($Apply) {
  $logDir = Join-Path $Vault '.almanac\logs'
  New-Item -ItemType Directory -Force -Path $logDir | Out-Null
  $Log = Join-Path $logDir ("sort-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + ".log")
  [System.IO.File]::WriteAllText($Log, '', $Utf8)
}

function Say([string]$Text) {
  Write-Output $Text
  if ($Log) { [System.IO.File]::AppendAllText($Log, $Text + "`n", $Utf8) }
}

$moved = 0; $would = 0; $clashes = 0

$files = Get-ChildItem -LiteralPath $Vault -Recurse -Force -File -Filter '*.md'
foreach ($f in $files) {
  $rel = $f.FullName.Substring($Vault.Length).TrimStart('\', '/')
  $parts = $rel -split '[\\/]'
  if ($parts.Count -gt 1 -and $Skip -contains $parts[0]) { continue }
  if ($rel -match '(^|[\\/])\.git([\\/]|$)') { continue }

  $t = Get-NoteType $f.FullName
  if (-not $Folders.ContainsKey($t)) { continue }
  $target = $Folders[$t]
  $dir = if ($parts.Count -gt 1) { ($parts[0..($parts.Count - 2)] -join '\') } else { '.' }
  if ($dir -eq $target) { continue }

  $name = $f.Name
  $dest = Join-Path (Join-Path $Vault $target) $name
  if (Test-Path -LiteralPath $dest) {
    Say "LEFT  $rel  (a note called `"$name`" is already in $target\)"
    $clashes++
    continue
  }
  if ($Apply) {
    New-Item -ItemType Directory -Force -Path (Join-Path $Vault $target) | Out-Null
    [System.IO.File]::Move($f.FullName, $dest)
    Say "MOVED $rel -> $target\$name"
    $moved++
  } else {
    Say "WOULD MOVE $rel -> $target\$name"
    $would++
  }
}

if ($Apply) {
  Say "Done: $moved moved, $clashes left because of a name clash. Log: $Log"
} else {
  Write-Output "Dry run: $would would move, $clashes would be left because of a name clash."
  Write-Output "Nothing was changed. Run again with -Apply to move them."
}
