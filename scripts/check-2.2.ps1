# Almanac: check a 2.2 vault after adopt-2.2, merge-2.2 or a migration (SPEC.md §17.5). Read-only.
# Windows PowerShell 5.1 or later. check-2.2.sh (with lib/AlmanacCheck.pm) is the Mac version and
# follows the same rules.
#
#   powershell -ExecutionPolicy Bypass -File check-2.2.ps1 -Vault "C:\vault" -Before "C:\backup or source" -Log "C:\the tool's log"   checks a to i
#   powershell -ExecutionPolicy Bypass -File check-2.2.ps1 -Vault "C:\vault"                       checks b, d, f, h and i only
#   powershell -ExecutionPolicy Bypass -File check-2.2.ps1 -Vault "C:\vault" -DryRun adopt         the adopt dry run changes nothing (and a rerun stops)
#   powershell -ExecutionPolicy Bypass -File check-2.2.ps1 -Vault "C:\vault" -DryRun merge -Source "C:\source vault"
#   powershell -ExecutionPolicy Bypass -File check-2.2.ps1 -Vault "C:\vault" -Restored -Before "C:\backup"   after a restore
#
# Prints, and logs to "<vault>-almanac-logs\", one line per check and per failure, then PASS or
# FAIL (n). Exits non-zero on a failure.

param(
  [Parameter(Mandatory = $true)][string]$Vault,
  [string]$Before = '',
  [string]$Log = '',
  [string]$DryRun = '',
  [string]$Source = '',
  [switch]$Restored
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/almanac-adoption.ps1')

$CheckNames = @(@('a', 'Nothing lost'), @('b', 'Front matter reads'), @('c', 'Kinds and states as planned'),
  @('d', 'Odd notes would be empty'), @('e', 'Filed by kind'), @('f', 'Every related link resolves'),
  @('g', "The tools' own Seeds link only to things that exist"), @('h', 'The 2.2 install is intact'), @('i', 'Settings hold'))
$KindFolder = NewDict; $KindFolder['tree'] = 'Trees'; $KindFolder['shoot'] = 'Shoots'; $KindFolder['leaf'] = 'Leaves'; $KindFolder['reference'] = 'Reference'

# ---------------------------------------------------------------------------
# Reading the vault
# ---------------------------------------------------------------------------
function Load-Vault([string]$root) {
  $walked = Walk $root
  $byPath = NewDict
  foreach ($r in $walked.Notes) {
    $t = ReadText "$root/$r"
    $s = SplitNote $t
    $e = (FmEntries $s).Entries
    $byPath[$r] = [pscustomobject]@{ Text = $t; Split = $s; Entries = $e; Type = (FmValue $e 'type'); State = (FmValue $e 'state') }
  }
  $paths = NewDict; $names = NewDict
  foreach ($f in (AllFiles $root)) {
    if ($f -match '(^|/)\.') { continue }
    $paths[(Lci $f)] = $true
    $b = BaseOf $f
    $names[(Lci $b)] = $true
    if ($b.EndsWith('.md', [StringComparison]::Ordinal)) { $names[(Lci ($b.Substring(0, $b.Length - 3)))] = $true }
  }
  return [pscustomobject]@{ Notes = $walked.Notes; N = $byPath; Paths = $paths; Names = $names }
}
function Resolves($vx, [string]$target) {
  $l = Lci $target
  if ($target.Contains('/')) { return ($vx.Paths.ContainsKey($l) -or $vx.Paths.ContainsKey("$l.md")) }
  return $vx.Names.ContainsKey($l)
}
function Link-Targets([string]$text) { $out = NewList; foreach ($m in [regex]::Matches($text, $LINK)) { $out.Add($m.Groups[2].Value) }; return , $out }

# The Odd notes rules, read from the checkout's vault/Bases/Odd.base (SPEC.md §8).
function Odd-Rules([string]$installDir) {
  $t = ReadText "$installDir/Bases/Odd.base"
  if ($null -eq $t) { $t = '' }
  $sets = @{}
  foreach ($k in @('known', 'health', 'work', 'anyState')) {
    $vals = New-Object 'System.Collections.Generic.List[string]'
    $m = [regex]::Match($t, "(?m)^\s*$([regex]::Escape($k)):\s*'(.*)'\s*$")
    if ($m.Success) { foreach ($q in [regex]::Matches($m.Groups[1].Value, '"([^"]+)"')) { $vals.Add($q.Groups[1].Value) } }
    $sets[$k] = $vals
  }
  $any = New-Object 'System.Collections.Generic.List[string]'
  foreach ($k in @('health', 'work', 'anyState')) { $any.AddRange($sets[$k]) }
  return [pscustomobject]@{ Known = $sets['known']; Health = $sets['health']; Work = $sets['work']; Any = $any }
}
function Odd-Problem($rules, $x) {
  $type = $x.Type; $state = $x.State
  if (-not $rules.Known.Contains($type)) { return 'Unknown type' }
  if ($type -ceq 'reference') { if ($state -ne '') { return 'Reference with a state' }; return '' }
  if ($state -eq '') { return 'No state' }
  if (-not $rules.Any.Contains($state)) { return 'Unknown state' }
  if ($type -ceq 'tree' -and $rules.Work.Contains($state)) { return 'Tree in a work state' }
  if ($type -cne 'tree' -and $rules.Health.Contains($state)) { return "Health state on a $type" }
  $cls = FmItems (FmFind $x.Entries 'cssclasses')
  if (-not ($cls -ccontains "alm-$type")) { return 'No look class: apply its template again' }
  return ''
}

function Default-Settings {
  $l = NewList
  foreach ($x in @(@('app.json', 'newFileLocation', '"folder"'), @('app.json', 'newFileFolderPath', '"Seeds"'),
      @('app.json', 'propertiesInDocument', '"hidden"'), @('app.json', 'alwaysUpdateLinks', 'true'),
      @('core-plugins.json', 'templates', 'true'), @('core-plugins.json', 'bases', 'true'),
      @('templates.json', 'folder', '"Templates"'), @('templates.json', 'dateFormat', '"YYYY-MM-DD"'))) { $l.Add($x) }
  foreach ($t in $TYPES) { $l.Add(@('types.json', "types/$($t[0])", "`"$($t[1])`"")) }
  return , $l
}
function Setting-Holds([string]$root, [string]$file, [string]$key, [string]$want) {
  $t = ReadText "$root/.obsidian/$file"
  $j = $null; $ok = $false
  if ($null -ne $t) { try { $j = JsonRead $t; $ok = $true } catch { $ok = $false } }
  if (-not $ok) { return "$file can't be read" }
  if (IsArr $j) {
    $on = $false
    foreach ($x in $j) { if ($x -is [string] -and $x -ceq $key) { $on = $true } }
    if (($want -ceq 'true' -and $on) -or ($want -ceq '(none)' -and -not $on)) { return '' }
    $state = if ($on) { 'on' } else { 'off' }
    return "${file}: $key is $state"
  }
  $parts = @($key)
  if ($file -ceq 'types.json') { $parts = @($key.Split('/')) }
  $cur = $j
  foreach ($part in $parts) {
    if (-not (IsObj $cur) -or -not (OHas $cur $part)) { if ($want -ceq '(none)') { return '' }; return "${file}: $key is missing (should be $want)" }
    $cur = OGet $cur $part
  }
  $have = JCompact $cur
  if ($have -ceq $want) { return '' }
  return "${file}: $key is $have (should be $want)"
}

# ---------------------------------------------------------------------------
# The checks
# ---------------------------------------------------------------------------
function Run-Checks([string]$root, [string]$installDir, [string]$beforeDir, [string]$logFile, $out) {
  $vx = Load-Vault $root
  $full = ($beforeDir -ne '' -and $logFile -ne '')
  $tool = ''; $rows = NewList; $wrote = NewList; $run = NewDict; $logData = $null
  if ($full) {
    $logData = ReadLog $logFile
    if ($null -eq $logData -or -not $logData.ContainsKey('notes')) { $out.Add("FAIL a: can't read the log $logFile"); return 1 }
    if ($logData.ContainsKey('run')) { foreach ($x in $logData['run']) { $run[$x[0]] = $x[1] } }
    if ($run.ContainsKey('tool')) { $tool = $run['tool'] }
    $rows = $logData['notes']
    if ($logData.ContainsKey('wrote')) { $wrote = $logData['wrote'] }
  }
  $fail = NewDict
  foreach ($c in $CheckNames) { $fail[$c[0]] = (New-Object 'System.Collections.Generic.List[string]') }
  $warn = New-Object 'System.Collections.Generic.List[string]'

  if ($full) {
    # a. Nothing lost.
    $bx = Load-Vault $beforeDir
    $have = NewDict; foreach ($r in $vx.Notes) { $have[$r] = $true }
    $wantSet = NewDict
    if ($tool -ceq 'adopt-2.2') {
      $nb = $bx.Notes.Count
      if ($nb -ne $rows.Count) { $fail['a'].Add("the before-vault has $nb notes, the log lists $($rows.Count)") }
    } else {
      foreach ($r in $bx.Notes) {
        $wantSet[$r] = $true
        if (-not $have.ContainsKey($r)) { $fail['a'].Add("$r was in the vault before the merge and is gone") }
        elseif ($vx.N[$r].Text -cne $bx.N[$r].Text) { $fail['a'].Add("$r was changed: the merge never edits the vault's own notes") }
      }
      if ($run.ContainsKey('source') -and [System.IO.Directory]::Exists($run['source'])) {
        $sx = (Walk $run['source']).Notes.Count
        if ($sx -ne $rows.Count) { $fail['a'].Add("the source has $sx notes, the log lists $($rows.Count)") }
      }
    }
    foreach ($r in $rows) { $wantSet[$r[1]] = $true; if (-not $have.ContainsKey($r[1])) { $fail['a'].Add("$($r[1]) is missing (it was $($r[0]))") } }
    foreach ($w in $wrote) { $wantSet[$w[0]] = $true; if (-not $have.ContainsKey($w[0])) { $fail['a'].Add("$($w[0]) is missing (the tool wrote it)") } }
    foreach ($r in $vx.Notes) { if (-not $wantSet.ContainsKey($r)) { $fail['a'].Add("$r isn't in the log") } }
  }

  # b. Front matter reads.
  foreach ($r in $vx.Notes) {
    $x = $vx.N[$r]
    if ($x.Text.StartsWith($BOM + $BOM, [StringComparison]::Ordinal)) { $fail['b'].Add("$r starts with two byte-order marks"); continue }
    $s = $x.Split
    if (-not ($s.Lines.Count -gt 0 -and $s.Lines[0] -ceq '---')) { continue }
    if ($s.Fe -lt 0) { $fail['b'].Add("${r}: the front matter never closes with ---"); continue }
    $seen = NewDict
    for ($i = 1; $i -lt $s.Fe; $i++) {
      $l = $s.Lines[$i]
      if ($l -match '^\s*$' -or $l -match '^\s*#' -or $l -match '^[ \t]' -or $l -cmatch '^-(\s|$)') { continue }
      $m = [regex]::Match($l, '^([^\s#:][^:]*):(\s|$)')
      if ($m.Success) { $k = $m.Groups[1].Value; if ($seen.ContainsKey($k)) { $fail['b'].Add("${r}: the property $k appears twice") }; $seen[$k] = $true; continue }
      $fail['b'].Add("${r}: front matter line $($i + 1) doesn't parse: $l")
    }
  }

  if ($full) {
    # c. Kinds and states as planned.
    foreach ($r in $rows) {
      $kind = $r[2]; $state = $r[3]
      if ($kind -ceq 'none' -or -not $vx.N.ContainsKey($r[1])) { continue }
      $x = $vx.N[$r[1]]
      $wt = if ($kind -ceq 'seed') { '' } else { $kind }
      $show = { param($s) if ($s -eq '') { '(none)' } else { $s } }
      if ($x.Type -cne $wt) { $fail['c'].Add("$($r[1]) has type $(& $show $x.Type), planned $(& $show $wt)") }
      if ($x.State -cne $state) { $fail['c'].Add("$($r[1]) has state $(& $show $x.State), planned $(& $show $state)") }
    }
  }

  # d. Odd notes would be empty.
  $oddRules = Odd-Rules $installDir
  foreach ($r in $vx.Notes) {
    $x = $vx.N[$r]
    if ($x.Type -eq '') { continue }
    $pr = Odd-Problem $oddRules $x
    if ($pr -ne '') { $fail['d'].Add("${r}: $pr") }
  }

  if ($full) {
    # e. Filed by kind.
    $left = NewDict
    foreach ($r in $rows) { if ($r.Count -gt 7 -and $r[7].Contains('left:')) { $left[$r[1]] = $true } }
    $toCheck = NewList
    if ($tool -ceq 'adopt-2.2') { foreach ($r in $vx.Notes) { $toCheck.Add($r) } }
    else { foreach ($r in $rows) { $toCheck.Add($r[1]) }; foreach ($w in $wrote) { $toCheck.Add($w[0]) } }
    foreach ($r in $toCheck) {
      if ($left.ContainsKey($r) -or -not $vx.N.ContainsKey($r)) { continue }
      $t = $vx.N[$r].Type
      $wantDir = if ($t -eq '') { 'Seeds' } elseif ($KindFolder.ContainsKey($t)) { $KindFolder[$t] } else { $null }
      if ($null -eq $wantDir) { continue }
      if ((DirOf $r) -cne $wantDir) { $fail['e'].Add("$r should be in $wantDir/") }
    }
    foreach ($r in $rows) {
      $fl = if ($r.Count -gt 7) { $r[7] } else { '' }
      if ($fl.Contains('left: no rule')) { $warn.Add("left in place, no rule covered it: $($r[1])") }
      if ($fl.Contains('left: name taken')) { $warn.Add("left in place by a name clash: $($r[1])") }
      if ($tool -ceq 'merge-2.2' -and $r.Count -gt 4 -and $r[4] -ceq 'yes') { $warn.Add("(merged) pair: $($r[1])") }
    }
  }

  # f. Every related link resolves.
  foreach ($r in $vx.Notes) {
    foreach ($item in (FmItems (FmFind $vx.N[$r].Entries 'related'))) {
      foreach ($t in (Link-Targets $item)) { if (-not (Resolves $vx $t)) { $fail['f'].Add("${r}: related [[$t]] doesn't resolve") } }
    }
  }

  if ($full) {
    # g. The tools' own Seeds link only to things that exist.
    foreach ($w in $wrote) {
      if ($w[1] -cne 'seed' -or -not $vx.N.ContainsKey($w[0])) { continue }
      foreach ($t in (Link-Targets $vx.N[$w[0]].Text)) { if (-not (Resolves $vx $t)) { $fail['g'].Add("$($w[0]): [[$t]] doesn't exist") } }
    }
  }

  # h. The 2.2 install is intact.
  foreach ($topDir in @('Templates', 'Bases', 'Views')) {
    foreach ($f in (AllFiles "$installDir/$topDir")) {
      if ((BaseOf $f) -ceq '.gitkeep') { continue }
      $pth = "$topDir/$f"
      if (-not [System.IO.File]::Exists("$root/$pth")) { $fail['h'].Add("$pth is missing") }
      elseif ((Sha1File "$root/$pth") -cne (Sha1File "$installDir/$pth")) { $fail['h'].Add("$pth differs from the checkout's") }
    }
  }
  $on = NewList
  try { $ap = JsonRead (ReadText "$root/.obsidian/appearance.json"); if ((IsObj $ap) -and (IsArr (OGet $ap 'enabledCssSnippets'))) { $on = OGet $ap 'enabledCssSnippets' } } catch { }
  foreach ($s in $SNIPPETS_ON) {
    $there = $false; foreach ($x in $on) { if ($x -is [string] -and $x -ceq $s) { $there = $true } }
    if (-not $there) { $fail['h'].Add("the snippet $s is off") }
  }
  $first = $null
  try {
    $bm = JsonRead (ReadText "$root/.obsidian/bookmarks.json")
    if ((IsObj $bm) -and (IsArr (OGet $bm 'items'))) { $items = OGet $bm 'items'; if ($items.Count -gt 0 -and (IsObj $items[0])) { $first = OGet $items[0] 'path' } }
  } catch { }
  if (-not ($first -is [string] -and $first -ceq 'Views/Home.md')) { $fail['h'].Add("the bookmarks don't start with Home") }

  # i. Settings hold.
  $set = NewList
  if ($full -and $tool -ceq 'adopt-2.2') { if ($logData.ContainsKey('settings')) { foreach ($x in $logData['settings']) { $set.Add(@($x[0], $x[1], $x[3])) } } }
  else { $set = Default-Settings }
  foreach ($s in $set) { $why = Setting-Holds $root $s[0] $s[1] $s[2]; if ($why -ne '') { $fail['i'].Add($why) } }

  $fails = 0
  foreach ($c in $CheckNames) {
    $letter = $c[0]; $title = $c[1]
    if (-not $full -and @('a', 'c', 'e', 'g') -ccontains $letter) { $out.Add("-    $letter. $title (needs --before and --log)"); continue }
    $fl = $fail[$letter]
    foreach ($x in $fl) { $out.Add("FAIL ${letter}: $x") }
    if ($fl.Count -gt 0) { $out.Add("FAIL $letter. $title ($($fl.Count))") } else { $out.Add("ok   $letter. $title") }
    $fails += $fl.Count
  }
  foreach ($x in (SortOrdinal $warn)) { $out.Add("WARN $x") }
  return $fails
}

function Hash-All([string]$root) { $h = NewDict; foreach ($f in (AllFiles $root)) { $h[$f] = Sha1File "$root/$f" }; return $h }

function Run-Dry([string]$root, [string]$which, [string]$src, $out) {
  $hb = Hash-All $root
  $tool = if ($which -ceq 'adopt') { 'adopt-2.2' } else { 'merge-2.2' }
  $exe = (Get-Process -Id $PID).Path
  $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot "$tool.ps1"), '-Vault', $root)
  if ($which -ceq 'merge') { $argList += @('-Source', $src) }
  $text = (& $exe @argList 2>&1 | Out-String)
  $rc = $LASTEXITCODE
  $ha = Hash-All $root
  $fails = 0
  $all = NewDict
  foreach ($k in $hb.Keys) { $all[$k] = $true }; foreach ($k in $ha.Keys) { $all[$k] = $true }
  foreach ($f in (SortOrdinal $all.Keys)) {
    $why = if (-not $ha.ContainsKey($f)) { 'was removed' } elseif (-not $hb.ContainsKey($f)) { 'was added' } elseif ($hb[$f] -cne $ha[$f]) { 'was changed' } else { '' }
    if ($why -ne '') { $out.Add("FAIL dry run: $f $why"); $fails++ }
  }
  $record = if ($which -ceq 'adopt') { 'Adopted - ' } else { 'Merged - ' }
  $applied = $false
  foreach ($n in (Walk $root).Notes) { $b = BaseOf $n; if ($b.StartsWith($record, [StringComparison]::Ordinal) -and $b.EndsWith('.md', [StringComparison]::Ordinal)) { $applied = $true } }
  if ((EarlierApplies $root $which).Count -gt 0) { $applied = $true }
  $word = if ($which -ceq 'adopt') { 'already adopted' } else { 'already merged' }
  if ($applied) {
    if ($rc -eq 2 -and $text.Contains($word)) { $out.Add('ok   the rerun stops on the run record') }
    else { $out.Add("FAIL rerun: the $tool dry run doesn't stop on its run record"); $fails++ }
  } elseif ($rc -ne 0) {
    $stops = New-Object 'System.Collections.Generic.List[string]'
    $m = [regex]::Match(($text -replace "`r`n", "`n"), "(?s)## stops`nreason`n(.*?)`n`n")
    if ($m.Success) { foreach ($l in $m.Groups[1].Value.Split("`n")) { if ($l -ne '') { $stops.Add($l) } } } else { $stops.Add("$tool exited with $rc") }
    foreach ($s in $stops) { $out.Add("FAIL dry run: it stops: $s") }
    $fails += $stops.Count
  } else { $out.Add("ok   the $tool dry run would go ahead") }
  if ($fails -gt 0) { $out.Add("FAIL dry run ($fails)") } else { $out.Add('ok   the dry run changed no file') }
  return $fails
}

function Run-Restored([string]$root, [string]$backup, $out) {
  $ha = NewDict; foreach ($f in (AllFiles $root)) { $ha[$f] = $true }
  $hb = NewDict; foreach ($f in (AllFiles $backup)) { $hb[$f] = $true }
  $all = NewDict; foreach ($k in $ha.Keys) { $all[$k] = $true }; foreach ($k in $hb.Keys) { $all[$k] = $true }
  $fails = 0
  foreach ($f in (SortOrdinal $all.Keys)) {
    $why = if (-not $ha.ContainsKey($f)) { 'is missing' } elseif (-not $hb.ContainsKey($f)) { "isn't in the backup" } elseif ((Sha1File "$root/$f") -cne (Sha1File "$backup/$f")) { 'differs' } else { '' }
    if ($why -ne '') { $out.Add("FAIL restored: $f $why"); $fails++ }
  }
  if ($fails -gt 0) { $out.Add("FAIL restored ($fails)") } else { $out.Add('ok   every file matches the backup byte for byte') }
  return $fails
}

# ---------------------------------------------------------------------------
# The command line
# ---------------------------------------------------------------------------
$usage = 'Usage: check-2.2.ps1 -Vault <vault> [-Before <before-vault> -Log <log>] | -DryRun adopt | -DryRun merge -Source <vault> | -Restored -Before <backup>'
if (-not [System.IO.Directory]::Exists($Vault)) { SayErr $usage; exit 2 }
if ((($Before -ne '') -ne ($Log -ne '')) -and -not $Restored) { SayErr "Give -Before and -Log together.`n$usage"; exit 2 }
if ($DryRun -ne '' -and $DryRun -cne 'adopt' -and -not ($DryRun -ceq 'merge' -and $Source -ne '')) { SayErr $usage; exit 2 }
if ($Restored -and $Before -eq '') { SayErr $usage; exit 2 }
foreach ($x in @($Before, $Log, $Source)) { if ($x -ne '' -and -not (Test-Path -LiteralPath $x)) { SayErr "No such file or folder: $x"; exit 2 } }
$Vault = (Resolve-Path -LiteralPath $Vault).ProviderPath.TrimEnd('\', '/')
if ($Before -ne '') { $Before = (Resolve-Path -LiteralPath $Before).ProviderPath.TrimEnd('\', '/') }
if ($Source -ne '') { $Source = (Resolve-Path -LiteralPath $Source).ProviderPath.TrimEnd('\', '/') }
$NewDir = (Resolve-Path -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'vault')).ProviderPath

$out = New-Object 'System.Collections.Generic.List[string]'
$mode = if ($DryRun -ne '') { "dry run $DryRun" } elseif ($Restored) { 'restored' } elseif ($Log -ne '') { 'full' } else { 'basic' }
$out.Add('# check-2.2'); $out.Add("vault: $Vault")
$out.Add("before: $(if ($Before -ne '') { $Before } else { '-' })"); $out.Add("log: $(if ($Log -ne '') { $Log } else { '-' })")
$out.Add("mode: $mode"); $out.Add('')
if (-not [System.IO.Directory]::Exists("$Vault/.obsidian")) { $out.Add("FAIL vault: $Vault has no .obsidian folder"); $fails = 1 }
elseif ($DryRun -ne '') { $fails = Run-Dry $Vault $DryRun $Source $out }
elseif ($Restored) { $fails = Run-Restored $Vault $Before $out }
else { $fails = Run-Checks $Vault $NewDir $Before $Log $out }
$out.Add('')
if ($fails -gt 0) { $out.Add("FAIL ($fails)") } else { $out.Add('PASS') }
$text = ($out -join "`n") + "`n"
Say $text
$lf = (LogsDir $Vault) + '/check-' + (Stamp) + '.log'
try { WriteText $lf $text } catch { SayErr "Couldn't write the log ${lf}: $($_.Exception.Message)" }
if ($fails -gt 0) { exit 1 }
exit 0
