# A rehearsal of one-off-move.md, and both scripts, on a made-up 2.2 vault. It runs the commands in the instructions themselves,
# in order, first on a copy of the vault, which is optional, and then on the vault, and then goes back to the backup.
# Only the paths are changed. (Windows PowerShell 5.1, as the instructions use robocopy.)
#
#   powershell -ExecutionPolicy Bypass -File one-off-move-rehearsal.ps1 -OldVault <2.2.3's vault folder>
#
# Prints what each step did, a line for each failure and a summary, and exits with 1 if anything failed.
# This file is plain ASCII, because PowerShell 5.1 misreads anything else without a byte-order mark.

param(
  [Parameter(Mandatory = $true)][string]$OldVault
)

$ErrorActionPreference = 'Stop'
$Scripts = Split-Path -Parent $PSScriptRoot
$Branch = Split-Path -Parent $Scripts
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('almanac-rehearsal-' + [guid]::NewGuid().ToString('N'))
$RealVault = Join-Path $Tmp 'My [made-up] vault'
$Work = Join-Path $Tmp 'work'
$RealBackup = ''   # known once it's made
$script:Pass = 0; $script:Fail = 0

function Check([bool]$Ok, [string]$What) {
  if ($Ok) { $script:Pass++; Write-Output "  ok    $What" } else { $script:Fail++; Write-Output "FAIL $What" }
}
function Same([string]$Got, [string]$Want, [string]$What) {
  $ok = [string]::Equals($Got, $Want, [StringComparison]::Ordinal)
  Check $ok $(if ($ok) { $What } else { "$What`n--- expected`n$Want`n--- got`n$Got`n---" })
}
function Read-Text([string]$Path) { return [System.IO.File]::ReadAllText($Path, $Utf8) }
# Every file under a folder and its hash, apart from the logs. With dates, its creation date too.
function Get-Files([string]$Root, [switch]$Dates) {
  $rows = @(Get-ChildItem -LiteralPath $Root -Recurse -Force -File | ForEach-Object {
      $rel = $_.FullName.Substring($Root.Length + 1).Replace('\', '/')
      if ($rel -like '.almanac/*') { return }
      $row = "$rel`t$((Get-FileHash -LiteralPath $_.FullName).Hash)"
      if ($Dates) { $row += "`t$($_.CreationTimeUtc.ToString('s'))`t$($_.LastWriteTimeUtc.ToString('s'))" }
      $row })
  [array]::Sort($rows, [System.StringComparer]::Ordinal)
  return $rows -join "`n"
}

# ---------------------------------------------------------------------------
# The commands in the instructions: each heading's PowerShell blocks, in order
# ---------------------------------------------------------------------------
$Steps = @{}
$heading = ''; $block = $null
foreach ($l in (Read-Text (Join-Path $Scripts 'one-off-move.md')).Replace("`r", '').Split("`n")) {
  if ($null -ne $block) {
    if ($l -ceq '```') { $Steps[$heading] = @($Steps[$heading]) + ($block -join "`n"); $block = $null } else { $block += $l }
  } elseif ($l -ceq '```powershell') { $block = @() }
  elseif ($l -cmatch '^## (?:\d+\. )?(.+)$') { $heading = $Matches[1]; $Steps[$heading] = @() }
}
# One block, with this rehearsal's paths in place of the examples. Dot-source it, so its variables last, as in a real window.
function Get-Step([string]$Heading, [int]$Number) {
  $text = @($Steps[$Heading])[$Number - 1]
  if (-not $text) { throw "the instructions have no block $Number under '$Heading'" }
  $text = $text.Replace('C:\path\to\vault', $RealVault).Replace('C:\path\to\almanac-one-off-move', $Branch).Replace('C:\path\to\backup', $RealBackup).Replace('C:\almanac-move', $Work)
  return [scriptblock]::Create("`$ErrorActionPreference = 'Continue'`n$text")
}
# Prints what a step said, and checks that it gave no errors.
function Show([string]$What, $Out) {
  $script:ErrorActionPreference = 'Stop'   # the step ran with Continue, as in a real window
  Write-Output "== $What"
  foreach ($o in $Out) { Write-Output "  | $o" }
  Check (-not @($Out | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }).Count) "$What gives no errors"
}

# ---------------------------------------------------------------------------
# The made-up vault: 2.2.3's files, and notes made from its templates
# ---------------------------------------------------------------------------
function Put([string]$Rel, [string]$Content, [string]$Made = '2024-03-05') {
  $p = Join-Path $RealVault $Rel.Replace('/', '\')
  [System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($p)) | Out-Null
  [System.IO.File]::WriteAllText($p, $Content, $Utf8)
  [System.IO.File]::SetLastWriteTime($p, [datetime]"${Made}T12:00:00")
  [System.IO.File]::SetCreationTime($p, [datetime]"${Made}T11:00:00")
}
function Get-Made([string]$Template) { return (Read-Text (Join-Path $OldVault "Templates\$Template.md")).Replace("`r", '').Replace('{{date}}', '2025-01-02') }

try {
  Copy-Item -LiteralPath $OldVault -Destination $RealVault -Recurse -Force
  $tree = Get-Made 'Tree'; $shoot = Get-Made 'Shoot'; $leaf = Get-Made 'Leaf'; $reference = Get-Made 'Reference'
  $sprout = [char]::ConvertFromUtf32(0x1F331)
  # Straight from the templates.
  Put 'Trees/Garden.md' $tree
  Put 'Shoots/Build raised beds.md' $shoot
  Put 'Leaves/Buy cheese.md' $leaf
  Put 'Reference/Planting calendar.md' $reference
  Put 'Seeds/New idea.md' ''
  $plain = 'Trees/Garden.md', 'Shoots/Build raised beds.md', 'Leaves/Buy cheese.md', 'Reference/Planting calendar.md', 'Seeds/New idea.md'
  # Used for a while.
  Put 'Trees/Cooking.md' ($tree.Replace('Healthy', 'Thirsty').Replace('related:', "related:`n  - `"[[Garden]]`"") + (Get-Made 'Layouts/Layout - Tree') + "- a list of soups`n")
  Put 'Shoots/Plan the pond.md' ($shoot.Replace('Active', 'Dormant').Replace("---`n`n![[", "---`nSomewhere shady.`n`n![[") + (Get-Made 'Layouts/Layout - Shoot'))
  Put 'Leaves/Fix the tap [kitchen].md' ($leaf.Replace('related:', "related:`n  - `"[[Cooking]]`"") + "Needs a washer.`n")
  Put "Leaves/$sprout Sow beans.md" ($leaf.Replace('state: Active', 'state: Done').Replace('done:', 'done: 2025-04-01') + "`n" + $leaf.Substring($leaf.IndexOf('![[')))
  Put 'Seeds/Water butt.md' "Could catch rain from the shed roof.`n`n- how big?`n" '2023-07-08'
  # Left alone, or left for the owner.
  Put 'Welcome.md' "See [[Views/Dormant|Dormant]] for what's resting.`n"
  Put 'Leaves/Two colons.md' $leaf.Replace('done:', "done:`ntitle: Beds: a plan")
  # Someone's own files among the Almanac's.
  Put 'Templates/Meeting.md' "## Who was there`n"
  Put 'Templates/Layouts/Layout - Recipe.md' "## Ingredients`n"
  Put 'Views/My page.md' "![[Leaves.base#On this Tree|no-toolbar]]`n"
  Put '.obsidian/snippets/my-own.css' "/* mine */`n"
  $before = Get-Files $RealVault -Dates

  $newVault = Join-Path $Branch 'vault'
  $seed = (Read-Text (Join-Path $newVault 'Templates\Almanac\Seed.md')).Replace("`r", '')
  $seedBody = $seed.Substring($seed.IndexOf("---`n", 4) + 4)
  $seedEmbeds = @($seed.Split("`n") | Where-Object { $_.StartsWith('![[') }) -join "`n"

  # A vault after the move, against the finished vault files.
  function Test-Moved([string]$At, [string]$Name) {
    foreach ($rel in $plain) {
      $text = Read-Text (Join-Path $At $rel)
      Same $text.Substring($text.IndexOf("---`n", 4) + 4) $seedBody "${Name}: the body of $rel is the finished Seed template's"
    }
    $notes = @('Trees', 'Shoots', 'Leaves', 'Reference', 'Seeds' | ForEach-Object { Get-ChildItem -LiteralPath (Join-Path $At $_) -Filter '*.md' } | Where-Object { $_.Name -cne 'Two colons.md' })
    Check ($notes.Count -eq 10) "${Name}: all ten notes are there"
    foreach ($n in $notes) {
      $lines = (Read-Text $n.FullName).Split("`n")
      Same (@($lines | Where-Object { $_.StartsWith('![[') }) -join "`n") $seedEmbeds "${Name}: $($n.BaseName) has the Seed template's embed lines"
      Same (@($lines | Where-Object { $_ -cmatch '^\s+- alm-' }) -join "`n") '  - alm-note' "${Name}: and its class"
    }
    # The vault's own files are the finished ones, with nothing else but someone's own.
    foreach ($dir in 'Bases', 'Views', 'Templates', '.obsidian\snippets') {
      $want = @((Get-Files (Join-Path $newVault $dir)).Split("`n"))
      $got = @((Get-Files (Join-Path $At $dir)).Split("`n"))
      Same (@($want | Where-Object { $got -cnotcontains $_ }) -join "`n") '' "${Name}: every finished file is in $dir"
      $own = @($got | Where-Object { $want -cnotcontains $_ } | ForEach-Object { $_.Split("`t")[0] })
      $mine = switch ($dir) { 'Views' { 'My page.md' } 'Templates' { "Layouts/Layout - Recipe.md`nMeeting.md" } '.obsidian\snippets' { 'my-own.css' } default { '' } }
      Same ($own -join "`n") $mine "${Name}: and nothing else in $dir but someone's own files"
    }
  }

  # -------------------------------------------------------------------------
  $o = . (Get-Step 'Get ready' 1) 2>&1; Show 'Get ready: set the folders' $o
  Same ($o -join ' ') 'True True True' 'the folders are all found'
  Same $vault $RealVault 'they point at the vault'
  $o = . (Get-Step 'Optional: try it on a copy first' 1) 2>&1; Show 'Make a copy' $o
  Check ($vault -cne $RealVault) 'now they point at the copy'
  Same (Get-Files $vault -Dates) $before 'the copy matches the vault, dates included'

  foreach ($which in 'copy', 'vault') {
    if ($which -ceq 'vault') {
      Same (Get-Files $RealVault -Dates) $before 'trying it on the copy left the vault alone'
      $o = . (Get-Step 'Get ready' 1) 2>&1; Show 'Set the folders again' $o
      Same $vault $RealVault 'now they point at the vault again'
    }
    $o = . (Get-Step 'Do a dry run' 1) 2>&1; Show "${which}: dry run" $o
    Check ("$o" -cmatch 'RESULT: READY, WITH 1 THING TO LOOK AT') "${which}: the dry run is ready"
    Same (Get-Files $vault -Dates) $before "${which}: and changed nothing"
    $o = . (Get-Step 'Do a dry run' 2) 2>&1; Show "${which}: the dates it would fill in" $o
    Same ($o -join "`n") "2023-07-08  Seeds/Water butt.md`n2024-03-05  Reference/Planting calendar.md`n2024-03-05  Seeds/New idea.md" "${which}: each date, oldest first"
    $o = . (Get-Step 'Move the notes' 1) 2>&1; Show "${which}: move the notes" $o
    Check ("$o" -cmatch 'RESULT: WORKED, WITH 1 THING TO LOOK AT') "${which}: it worked"
    $o = . (Get-Step 'Update the vault''s files' 1) 2>&1; Show "${which}: dry run of the vault's files" $o
    Check ("$o" -cmatch 'RESULT: READY\.') "${which}: the vault's files are ready"
    Check (-not @($o | Where-Object { $_ -cmatch '^WOULD .*(Meeting|Recipe|My page|my-own)' }).Count) "${which}: and nobody's own files are listed"
    $o = . (Get-Step 'Update the vault''s files' 2) 2>&1; Show "${which}: update the vault's files" $o
    Check ("$o" -cmatch 'RESULT: WORKED\.') "${which}: they're updated"
    Same (Read-Text (Join-Path $vault '.obsidian\bookmarks.json')) (Read-Text (Join-Path $newVault '.obsidian\bookmarks.json')) "${which}: the bookmarks are the finished ones"
    Test-Moved $vault $which
    $o = . (Get-Step 'Check it' 1) 2>&1; Show "${which}: a second dry run" $o
    Check ("$o" -cmatch 'RESULT: NOTHING CHANGED, WITH 1 THING TO LOOK AT') "${which}: nothing is left to move but the skipped note"
    $o = . (Get-Step 'Check it' 2) 2>&1; Show "${which}: look for anything old" $o
    $found = @($o | ForEach-Object { "$_".Split("`t")[0] } | Sort-Object -Unique)
    Same ($found -join "`n") (@('Leaves\Two colons.md', 'Views\My page.md', 'Welcome.md') -join "`n") "${which}: only the skipped note and someone's own pages use anything old"
  }

  # -------------------------------------------------------------------------
  $made = @(Get-ChildItem -LiteralPath $backups | Where-Object { $_.Name.StartsWith('My [made-up] vault-backup-') })
  Check ($made.Count -eq 1) 'the vault has one backup'
  $log = Get-ChildItem -LiteralPath "$RealVault\.almanac\logs" | Where-Object { $_.Name -notlike '*dry-run*' } | Sort-Object Name | Select-Object -First 1
  $RealBackup = [regex]::Match((Read-Text $log.FullName), '(?m)^Backup: (.*)$').Groups[1].Value
  Same $RealBackup $made[0].FullName 'the log says where'
  Same (Get-Files $RealBackup -Dates) $before 'the backup is the whole old vault, dates included'
  $o = . (Get-Step 'Going back' 1) 2>&1; Show 'Going back: copy the backup over' $o
  $o = . (Get-Step 'Going back' 2) 2>&1; Show 'Going back: delete the new templates' $o
  Same (Get-Files $RealVault -Dates) $before 'the vault is as it was, dates included'
} finally {
  if (Test-Path -LiteralPath $Tmp) { Remove-Item -LiteralPath $Tmp -Recurse -Force }
}

Write-Output "Rehearsal: $script:Pass passed, $script:Fail failed (PowerShell $($PSVersionTable.PSVersion))"
if ($script:Fail) { exit 1 }
