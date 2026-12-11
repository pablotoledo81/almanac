# Almanac: copy every note of a 2.2 vault (for example one used to try the Almanac out) into an
# adopted vault (SPEC.md §17.4). Windows PowerShell 5.1 or later. merge-2.2.sh (with
# lib/AlmanacMerge.pm) is the Mac version and follows the same rules. Never moves, never
# overwrites: a name already taken arrives as "<name> (merged)", with a "Merge clash - <name>" Seed.
#
#   powershell -ExecutionPolicy Bypass -File merge-2.2.ps1 -Vault "C:\adopted vault" -Source "C:\source vault"           dry run
#   powershell -ExecutionPolicy Bypass -File merge-2.2.ps1 -Vault "C:\adopted vault" -Source "C:\source vault" -Apply    y, backup, merge
#   powershell -ExecutionPolicy Bypass -File merge-2.2.ps1 -Vault "C:\adopted vault" -Source "C:\source vault" -Rehearsal -Apply
#
# Run it from the repo checkout. The source is never changed. Logs go to "<vault>-almanac-logs\".
# Close Obsidian before -Apply.

param(
  [Parameter(Mandatory = $true)][string]$Vault,
  [string]$Source = '',
  [switch]$Rehearsal,
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/almanac-adoption.ps1')
$KindFolder = NewDict; $KindFolder['tree'] = 'Trees'; $KindFolder['shoot'] = 'Shoots'; $KindFolder['leaf'] = 'Leaves'; $KindFolder['reference'] = 'Reference'

function Stop-Plan($p, [string]$why) { $p.Stops.Add($why) }
function Kind-Word([string]$t) { if ($t -eq '') { return 'a Seed' }; return "a $t" }

function Not-On22([string]$root, [string]$almanacDir) {
  foreach ($topDir in @('Templates', 'Bases', 'Views')) {
    foreach ($f in (AllFiles "$almanacDir/$topDir")) {
      if ((BaseOf $f) -ceq '.gitkeep') { continue }
      $pth = "$topDir/$f"
      if (-not [System.IO.File]::Exists("$root/$pth")) { return "$pth is missing" }
      if ((Sha1File "$root/$pth") -cne (Sha1File "$almanacDir/$pth")) { return "$pth differs from the Almanac's" }
    }
  }
  return ''
}

function New-MergePlan([string]$target, [string]$src, [string]$almanacDir, [string]$today) {
  $p = [pscustomobject]@{ Stops = (NewList); Warnings = (NewList); Links = (NewList); Pairs = (NewList); Embeds = (NewList)
    Wrote = (NewList); Today = $today; Vault = $target; Source = $src; Copies = (NewList); TargetBefore = 0 }
  if (-not [System.IO.Directory]::Exists("$src/.obsidian")) { Stop-Plan $p "the source has no .obsidian folder: $src doesn't look like a vault" }
  if (-not [System.IO.Directory]::Exists("$target/.obsidian")) { Stop-Plan $p "no .obsidian folder: $target doesn't look like a vault"; return $p }
  $why = Not-On22 $target $installDir
  if ($why -ne '') { Stop-Plan $p "the vault isn't on 2.2: $why (adopt it first, or migrate it)" }
  $tnotes = (Walk $target).Notes
  foreach ($r in $tnotes) { $b = BaseOf $r; if ($b.StartsWith('Merged - ', [StringComparison]::Ordinal) -and $b.EndsWith('.md', [StringComparison]::Ordinal)) { Stop-Plan $p "already merged: $r is a run record" } }
  foreach ($l in (EarlierApplies $target 'merge')) {
    Stop-Plan $p ("already merged: the log $l in " + (BaseOf (LogsDir $target)) + "/ is an earlier apply (after a restore, move it into rolled-back/)")
  }
  if (-not [System.IO.Directory]::Exists("$src/.obsidian")) { return $p }
  $snotes = (Walk $src).Notes
  $p.TargetBefore = $tnotes.Count
  $taken = NewDict
  foreach ($x in $tnotes) { $l = Lci (Stem $x); if (-not $taken.ContainsKey($l)) { $taken[$l] = $x } }
  $tkind = NewDict
  $occupied = NewDict
  foreach ($x in $tnotes) { $occupied[(Lci $x)] = $true }
  $srcName = BaseOf $src
  $rename = NewDict

  foreach ($rel in $snotes) {
    $text = ReadText "$src/$rel"
    if (-not (IsUtf8File "$src/$rel")) { Stop-Plan $p "$rel in the source isn't UTF-8 text: save it as UTF-8 first" }
    $e = (FmEntries (SplitNote $text)).Entries
    $type = FmValue $e 'type'; $state = FmValue $e 'state'
    $name = Stem $rel
    $folder = if ($KindFolder.ContainsKey($type)) { $KindFolder[$type] } else { 'Seeds' }
    $c = [pscustomobject]@{ Old = $rel; Name = $name; NewName = $name; Type = $type; State = $state; Text = $text; Renamed = $false; New = ''; Out = $null }
    $l = Lci $name
    if ($taken.ContainsKey($l)) {
      $mn = "$name (merged)"
      if ($taken.ContainsKey((Lci $mn))) { Stop-Plan $p ("$mn is already a note (" + $taken[(Lci $mn)] + "): the merge may have run before") }
      $seed = "Merge clash - $name"
      if ($taken.ContainsKey((Lci $seed))) { Stop-Plan $p ("$seed is already a note (" + $taken[(Lci $seed)] + "): the merge may have run before") }
      $c.NewName = $mn; $c.Renamed = $true
      $rename[$l] = $mn
      $thereKind = if ($tkind.ContainsKey($taken[$l])) { $tkind[$taken[$l]] } else { $null }
      $p.Pairs.Add([pscustomobject]@{ Name = $name; There = $taken[$l]; Merged = "$folder/$mn.md"; Seed = "Seeds/$seed.md"; ThereKind = $thereKind; MergedKind = $type; ThereMine = $false })
      $taken[(Lci $seed)] = "Seeds/$seed.md"
    }
    $c.New = "$folder/$($c.NewName).md"
    if ($occupied.ContainsKey((Lci $c.New))) { Stop-Plan $p "$($c.New) is already a note: the merge may have run before" }
    $occupied[(Lci $c.New)] = $true
    $taken[(Lci $c.NewName)] = $c.New
    $tkind[$c.New] = $type
    $p.Copies.Add($c)
  }
  foreach ($pr in $p.Pairs) {
    if ($null -ne $pr.ThereKind) { continue }
    $t = ReadText "$target/$($pr.There)"; if ($null -eq $t) { $t = '' }
    $pr.ThereKind = FmValue (FmEntries (SplitNote $t)).Entries 'type'
    $pr.ThereMine = $true
  }

  $have = NewDict
  foreach ($f in (AllFiles $target)) { if ($f -match '(^|/)\.') { continue }; $have[(Lci $f)] = $true; $have[(Lci (BaseOf $f))] = $true }
  $script:mctx = [pscustomobject]@{ P = $p; C = $null; Rename = $rename; Have = $have }
  $eval = [System.Text.RegularExpressions.MatchEvaluator] {
    param($m)
    $x = $script:mctx
    $bang = $m.Groups[1].Value; $tgt = $m.Groups[2].Value; $head = $m.Groups[3].Value; $alias = $m.Groups[4].Value
    $whole = $m.Value
    $bare = $tgt; $ext = ''
    if ($bare.EndsWith('.md', [StringComparison]::Ordinal)) { $bare = $bare.Substring(0, $bare.Length - 3); $ext = '.md' }
    $lt = Lci $bare
    $res = $whole
    if (-not $tgt.Contains('/') -and $x.Rename.ContainsKey($lt)) {
      $res = "$bang[[" + $x.Rename[$lt] + "$ext$head$alias]]"
      $x.P.Links.Add(@($x.C.New, $whole, $res))
    } elseif ($tgt.Contains('/') -and $x.Rename.ContainsKey((Lci (BaseOf $bare)))) {
      $x.P.Warnings.Add(@('folder path', "$($x.C.New): $whole points at a renamed note; not rewritten"))
    }
    $bt = BaseOf $tgt
    $em = [regex]::Match($bt, '\.([^.]+)$')
    if ($bang -ne '' -and $em.Success -and $em.Groups[1].Value -cne 'md') {
      if (-not ($x.Have.ContainsKey((Lci $tgt)) -or $x.Have.ContainsKey((Lci $bt)))) { $x.P.Embeds.Add(@($x.C.New, $whole)) }
    }
    return $res
  }
  foreach ($c in $p.Copies) {
    $script:mctx.C = $c
    $c.Out = [regex]::Replace($c.Text, $LINK, $eval)
  }
  foreach ($pr in $p.Pairs) {
    $thereFrom = if ($pr.ThereMine) { 'was already in this vault' } else { "also came from $srcName" }
    $t = "Two notes now share the name $($pr.Name).`n`n" +
      "- [[$($pr.Name)]] ${thereFrom}: " + (Kind-Word $pr.ThereKind) + ".`n" +
      "- [[$($pr.Name) (merged)]] came from ${srcName}: " + (Kind-Word $pr.MergedKind) + ".`n`n" +
      "To do: join the two on a Visit. Move across what's worth keeping, point links at the one you keep, then Prune or delete the spare. Then delete this note.`n"
    $p.Wrote.Add(@($pr.Seed, 'seed', $t))
  }
  return $p
}

function Add-Record($p, $o) {
  $n = $p.Copies.Count
  $in = $p.TargetBefore + $n
  $out = $in + $p.Pairs.Count + 1
  $t = "Notes from another vault were merged into this one on $($p.Today).`n`n" +
    "- Script: merge-2.2, from the Almanac repo at version $($o.Version)`n" +
    "- Source vault: " + (BaseOf $p.Source) + "`n" +
    "- Notes in: $in ($($p.TargetBefore) here, $n from the source)`n- Notes out: $out`n" +
    "- Log: $($o.LogName), in the folder " + (BaseOf (LogsDir $o.LogVault)) + " next to this vault`n`n" +
    "Keep this note: it stops merge-2.2 running on this vault a second time.`n"
  $p.Wrote.Add(@("Seeds/Merged - $($p.Today).md", 'seed', $t))
}

function New-MergeReport($p, $o) {
  $r = NewReport
  Sec $r 'run' @('key', 'value')
  foreach ($x in @(@('tool', 'merge-2.2'), @('mode', $(if ($o.Apply) { 'apply' } else { 'dry run' })), @('where', $(if ($o.Rehearsal) { 'rehearsal copy' } else { 'in place' })),
      @('vault', $p.Vault), @('source', $p.Source), @('changed', $o.Target), @('backup', $o.Backup), @('version', $o.Version), @('date', $p.Today), @('log', $o.Log))) { Row $r 'run' $x }
  Sec $r 'stops' @('reason')
  foreach ($s in $p.Stops) { Row $r 'stops' @($s) }
  if ($p.Stops.Count -gt 0) {
    Sec $r 'result' @('message')
    Row $r 'result' @('Stopped before changing anything. Fix the vault by hand, then run the tool again.')
    return $r
  }
  Sec $r 'warnings' @('kind', 'detail')
  foreach ($x in $p.Warnings) { Row $r 'warnings' $x }
  Sec $r 'notes' @('old', 'new', 'kind', 'state', 'renamed')
  foreach ($c in $p.Copies) {
    $kind = if ($c.Type -eq '') { 'seed' } else { $c.Type }
    $ren = if ($c.Renamed) { 'yes' } else { 'no' }
    Row $r 'notes' @($c.Old, $c.New, $kind, $c.State, $ren)
  }
  Sec $r 'links' @('note', 'old', 'new')
  foreach ($x in $p.Links) { Row $r 'links' $x }
  Sec $r 'pairs' @('name', 'vault note', 'merged note', 'seed')
  foreach ($x in $p.Pairs) { Row $r 'pairs' @($x.Name, $x.There, $x.Merged, $x.Seed) }
  Sec $r 'embeds' @('note', 'embed')
  foreach ($x in $p.Embeds) { Row $r 'embeds' $x }
  Sec $r 'wrote' @('note', 'kind')
  foreach ($x in $p.Wrote) { Row $r 'wrote' @($x[0], $x[1]) }
  $n = $p.Copies.Count
  $in = $p.TargetBefore + $n
  if ($o.Apply) { $outn = (Walk $o.Target).Notes.Count }
  else {
    $after = NewDict
    foreach ($x in (Walk $p.Vault).Notes) { $after[$x] = $true }
    foreach ($c in $p.Copies) { $after[$c.New] = $true }
    foreach ($x in $p.Wrote) { $after[$x[0]] = $true }
    $outn = $after.Count
  }
  Sec $r 'counts' @('count', 'value')
  $match = if ($outn -eq $in + $p.Pairs.Count + 1) { 'yes' } else { 'no' }
  foreach ($x in @(@('vault notes before', "$($p.TargetBefore)"), @('source notes', "$n"), @('pairs', "$($p.Pairs.Count)"), @('run record', '1'),
      @('notes in', "$in"), @('notes out', "$outn"), @('counts match', $match))) { Row $r 'counts' $x }
  Sec $r 'result' @('message')
  if ($o.Apply) { Row $r 'result' @('Merged. Next: check-2.2 with this log, then the quick look (SPEC.md §17.6).') }
  else { Row $r 'result' @('Dry run: nothing was changed. Read the report; run again with --apply (or -Apply) to carry it out.') }
  return $r
}

function Invoke-Merge($p, [string]$W) {
  $errors = NewList
  foreach ($c in $p.Copies) {
    try {
      $dst = "$W/$($c.New)"
      if ([System.IO.File]::Exists($dst)) { throw "$($c.New) exists" }
      WriteText $dst $c.Out
      SetMtime $dst ([System.IO.File]::GetLastWriteTimeUtc("$($p.Source)/$($c.Old)"))
    } catch { $errors.Add("copy $($c.Old): " + $_.Exception.Message.Trim()) }
  }
  foreach ($x in $p.Wrote) {
    try { if ([System.IO.File]::Exists("$W/$($x[0])")) { throw "$($x[0]) exists" }; WriteText "$W/$($x[0])" $x[2] }
    catch { $errors.Add("write $($x[0]): " + $_.Exception.Message.Trim()) }
  }
  return , $errors
}

# ---------------------------------------------------------------------------
# The command line
# ---------------------------------------------------------------------------
if (-not [System.IO.Directory]::Exists($Vault) -or $Source -eq '' -or -not [System.IO.Directory]::Exists($Source)) {
  SayErr 'Usage: merge-2.2.ps1 -Vault <adopted vault> -Source <source vault> [-Rehearsal] [-Apply]'; exit 1
}
$InstallDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'vault'
if (-not [System.IO.File]::Exists((Join-Path $InstallDir 'Templates/Tree.md'))) { SayErr "Stopping: can't find the Almanac's files in $InstallDir. Run this from the repo's scripts folder."; exit 1 }
$InstallDir = (Resolve-Path -LiteralPath $InstallDir).ProviderPath
$Vault = (Resolve-Path -LiteralPath $Vault).ProviderPath.TrimEnd('\', '/')
$Source = (Resolve-Path -LiteralPath $Source).ProviderPath.TrimEnd('\', '/')
if ($Vault -eq $Source) { SayErr 'Stopping: the source and the vault are the same folder.'; exit 1 }
$today = Today; $ts = Stamp
$o = [pscustomobject]@{ Version = (RepoVersion (Split-Path -Parent $PSScriptRoot)); Apply = $false; Rehearsal = [bool]$Rehearsal; Target = ''; Backup = ''; LogName = ''; Log = ''; LogVault = '' }
$p = New-MergePlan $Vault $Source $InstallDir $today
$copy = if ($Rehearsal) { "$Vault-rehearsal-$today" } else { '' }
if ($Rehearsal -and [System.IO.File]::Exists("$Vault/.obsidian/core-plugins.json")) {
  $cpOk = $false
  try { $cpj = JsonRead (ReadText "$Vault/.obsidian/core-plugins.json"); $cpOk = (IsArr $cpj) -or (IsObj $cpj) } catch { $cpOk = $false }
  if (-not $cpOk) { Stop-Plan $p "can't read .obsidian/core-plugins.json, so a rehearsal couldn't turn Sync off in the copy" }
}
if ($Rehearsal -and ([System.IO.Directory]::Exists($copy) -or [System.IO.File]::Exists($copy))) { Stop-Plan $p "$copy already exists: merge into it in place, or delete it" }

if (-not $Apply -or $p.Stops.Count -gt 0) {
  $o.Target = if ($Rehearsal) { $copy } else { $Vault }
  $o.LogName = "merge-dryrun-$ts.log"; $o.LogVault = $Vault
  $o.Log = (LogsDir $Vault) + "/$($o.LogName)"
  if ($p.Stops.Count -eq 0) { Add-Record $p $o }
  $title = if ($Apply) { 'merge-2.2 apply (stopped)' } else { 'merge-2.2 dry run' }
  $text = Render (New-MergeReport $p $o) $title
  Say $text
  try { WriteText $o.Log $text } catch { SayErr "Couldn't write the log $($o.Log): $($_.Exception.Message)" }
  if ($p.Stops.Count -gt 0) { exit 2 }
  exit 0
}
$W = $Vault
if ($Rehearsal) {
  Say "Copying the vault to $copy (the rehearsal works only on the copy).`n"
  try { CopyTree $Vault $copy } catch { SayErr "Copy failed: $($_.Exception.Message). Nothing in the vault was changed."; exit 3 }
  $cp = "$copy/.obsidian/core-plugins.json"
  if ([System.IO.File]::Exists($cp)) {
    try {
      $j = JsonRead (ReadText $cp)
      if (IsArr $j) { $keep = NewList; foreach ($x in $j) { if (-not ($x -is [string] -and $x -ceq 'sync')) { $keep.Add($x) } }; WriteText $cp (JsonWrite $keep $true 0) }
      elseif (IsObj $j) { OSet $j 'sync' $false; WriteText $cp (JsonWrite $j $true 0) }
    } catch { }
  }
  $W = $copy
} else {
  Say "This merges $Source into $Vault IN PLACE, after a full backup of the vault next to it.`nObsidian must be closed, and any folder sync paused.`nType y to go ahead: "
  $ans = [Console]::In.ReadLine()
  if ($null -eq $ans) { $ans = '' }
  $ans = $ans.TrimEnd()
  if ($ans -cne 'y' -and $ans -cne 'Y') { Say "Stopped. Nothing was changed.`n"; exit 1 }
  $bk = "$Vault-backup-merge-$ts"
  if ([System.IO.Directory]::Exists($bk)) { SayErr "Stopping: $bk already exists."; exit 1 }
  Say "Backing up the vault to $bk`n"
  try { CopyTree $Vault $bk } catch { SayErr "Backup failed: $($_.Exception.Message). Nothing in the vault was changed."; exit 3 }
  $o.Backup = $bk
}
$o.Apply = $true; $o.Target = $W; $o.LogVault = $W
$o.LogName = "merge-apply-$ts.log"
$o.Log = (LogsDir $W) + "/$($o.LogName)"
Add-Record $p $o
$errors = Invoke-Merge $p $W
$r = New-MergeReport $p $o
if ($errors.Count -gt 0) {
  Sec $r 'errors' @('error')
  foreach ($e in $errors) { Row $r 'errors' @($e) }
  Row $r 'result' @('Something failed part-way. Restore from the backup (SPEC.md §17.6); never fix by hand.')
}
$text = Render $r 'merge-2.2 apply'
Say $text
try { WriteText $o.Log $text } catch { SayErr "Couldn't write the log $($o.Log): $($_.Exception.Message)" }
if ($errors.Count -gt 0) { exit 3 }
exit 0
