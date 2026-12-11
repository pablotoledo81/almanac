# Almanac: write a vault's adoption rules file, .almanac\adopt-rules.txt, by asking.
# (Windows PowerShell 5.1 or later.) write-adopt-rules.sh is the Mac version.
#
#   powershell -ExecutionPolicy Bypass -File write-adopt-rules.ps1 -Vault "C:\path\to\vault"
#   (or, without -Vault, from inside the vault's root folder)
#
# It lists the vault's top-level folders and asks which is the inbox, the projects folder and the
# reference folder, and which folder inside reference holds finished plans. It lists the dotted
# name prefixes of notes in the root and asks which, if any, marks areas (they become Trees).
# Then it writes the rules file (UTF-8, no byte-order mark) and shows it. Nothing else is touched.
# SPEC.md section 17.2 says what each rule does; adopt-2.2's dry run is where you check the result.

param([string]$Vault = '.')
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Vault -PathType Container)) { Write-Host "Stopping: $Vault isn't a folder."; exit 1 }
$Vault = (Resolve-Path -LiteralPath $Vault).ProviderPath
if (-not (Test-Path -LiteralPath (Join-Path $Vault '.obsidian') -PathType Container)) {
  Write-Host "Stopping: $Vault has no .obsidian folder, so it isn't a vault's root."; exit 1
}
$RulesDir = Join-Path $Vault '.almanac'
$RulesFile = Join-Path $RulesDir 'adopt-rules.txt'
Write-Host "Vault: $Vault"
if (Test-Path -LiteralPath $RulesFile) {
  Write-Host 'A rules file already exists:'
  Get-Content -LiteralPath $RulesFile | ForEach-Object { Write-Host "  $_" }
  if ((Read-Host 'Replace it? (y/n)') -ne 'y') { Write-Host 'Left as it is.'; exit 0 }
}

function Show([string[]]$names) { for ($k = 0; $k -lt $names.Count; $k++) { Write-Host ('  {0,2}. {1}' -f ($k + 1), $names[$k]) } }
# Ask for one item from a list, by number. Enter means none.
function Pick([string]$question, [string[]]$names) {
  while ($true) {
    $a = (Read-Host "$question (number, or Enter for none)").Trim()
    if ($a -eq '') { return '' }
    $i = 0
    if ([int]::TryParse($a, [ref]$i) -and $i -ge 1 -and $i -le $names.Count) { return $names[$i - 1] }
    Write-Host "  Type a number from 1 to $($names.Count), or just press Enter."
  }
}
function Folders([string]$dir) {
  return @(Get-ChildItem -LiteralPath $dir -Directory -Force |
    Where-Object { -not $_.Name.StartsWith('.') -and @('Templates', 'Bases', 'Views') -cnotcontains $_.Name } |
    ForEach-Object { $_.Name } | Sort-Object)
}

$top = Folders $Vault
$inbox = ''; $projects = ''; $reference = ''; $archive = ''; $prefix = ''
if ($top.Count -gt 0) {
  Write-Host ''; Write-Host 'Top-level folders:'; Show $top; Write-Host ''
  $inbox     = Pick 'Inbox folder (its notes become Seeds)' $top
  $projects  = Pick 'Projects folder (each subfolder becomes a Shoot)' $top
  $reference = Pick 'Reference folder (its notes become References)' $top
}
if ($reference -ne '') {
  $subs = Folders (Join-Path $Vault $reference)
  if ($subs.Count -gt 0) {
    Write-Host ''; Write-Host "Folders inside ${reference}:"; Show $subs
    $archive = Pick 'Folder of finished plans (its notes become Done Shoots)' $subs
  }
}

# Dotted prefixes of root notes: "Area.Health" gives "Area."; "A.B.Health" gives "A.B.".
$counts = @{}
Get-ChildItem -LiteralPath $Vault -File -Force -Filter '*.md' | ForEach-Object {
  $base = $_.Name.Substring(0, $_.Name.Length - 3)
  $dot = $base.LastIndexOf('.')
  if ($dot -gt 0 -and $dot -lt $base.Length - 1) { $p = $base.Substring(0, $dot + 1); if ($counts.ContainsKey($p)) { $counts[$p]++ } else { $counts[$p] = 1 } }
}
if ($counts.Count -gt 0) {
  $prefixes = @($counts.Keys | Sort-Object)
  Write-Host ''; Write-Host 'Notes in the top folder whose names start with a dotted prefix:'
  for ($k = 0; $k -lt $prefixes.Count; $k++) { Write-Host ('  {0,2}. {1}  ({2} notes)' -f ($k + 1), $prefixes[$k], $counts[$prefixes[$k]]) }
  $prefix = Pick 'Prefix that marks areas of your life (they become Trees)' $prefixes
}

$picked = @(@($inbox, $projects, $reference) | Where-Object { $_ -ne '' })
if (@($picked | Select-Object -Unique).Count -ne $picked.Count) { Write-Host 'Stopping: the same folder was picked twice. Run it again.'; exit 1 }

$lines = @('# Written by write-adopt-rules (SPEC.md section 17.2 says what each rule does)', 'seeds /')
if ($inbox -ne '')     { $lines += "seeds $inbox" }
if ($projects -ne '')  { $lines += "projects $projects" }
if ($reference -ne '') { $lines += "reference $reference" }
if ($archive -ne '')   { $lines += "done-shoots $reference/$archive" }
if ($prefix -ne '')    { $lines += "tree-prefix $prefix" }

[System.IO.Directory]::CreateDirectory($RulesDir) | Out-Null
[System.IO.File]::WriteAllText($RulesFile, (($lines -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))

Write-Host ''; Write-Host "Wrote ${RulesFile}:"
$lines | ForEach-Object { Write-Host "  $_" }
$left = @($top | Where-Object { $picked -cnotcontains $_ })
if ($left.Count -gt 0) { Write-Host ''; Write-Host "No rule covers these folders, so adoption leaves them exactly as they are: $($left -join ', ')" }
Write-Host ''; Write-Host 'Next: the dry run (check-2.2 -DryRun adopt) checks these rules against the vault.'
