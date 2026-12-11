# Almanac: adopt a vault of plain notes onto 2.2, following the rules file in the vault
# (.almanac\adopt-rules.txt). Windows PowerShell 5.1 or later. SPEC.md §17.3 says exactly what it
# does; SETUP.md says how to use it. adopt-2.2.sh (with lib/AlmanacAdopt.pm) is the Mac version
# and follows the same rules, line for line where it can.
#
#   powershell -ExecutionPolicy Bypass -File adopt-2.2.ps1 -Vault "C:\path\to\vault"                     dry run
#   powershell -ExecutionPolicy Bypass -File adopt-2.2.ps1 -Vault "C:\path\to\vault" -Rehearsal -Apply   adopt a copy
#   powershell -ExecutionPolicy Bypass -File adopt-2.2.ps1 -Vault "C:\path\to\vault" -Apply              y, backup, adopt in place
#
# Run it from the repo checkout: it installs the Almanac's files from ..\vault.
# Logs go to "<vault>-almanac-logs\" next to the vault. Close Obsidian before -Apply.

param(
  [Parameter(Mandatory = $true)][string]$Vault,
  [switch]$Rehearsal,
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/almanac-adoption.ps1')
$LEFTOVER = 'Files left over from adoption'

function Stop-Plan($p, [string]$why) { $p.Stops.Add($why) }
function Warn($p, [string]$kind, [string]$detail) { $p.Warnings.Add(@($kind, $detail)) }

# ---------------------------------------------------------------------------
# The rules file (§17.2)
# ---------------------------------------------------------------------------
function Read-Rules($p, [string]$V) {
  $text = ReadText "$V/.almanac/adopt-rules.txt"
  if ($null -eq $text) { Stop-Plan $p 'no rules file: write .almanac/adopt-rules.txt (see SPEC.md §17.2)'; return $null }
  if ($text.StartsWith($BOM, [StringComparison]::Ordinal)) { $text = $text.Substring(1) }
  $folders = NewList; $prefixes = NewList; $seen = NewDict
  $n = 0
  foreach ($raw in $text.Split("`n")) {
    $n++
    $t = Trim2 ($raw.TrimEnd("`r"))
    if ($t -eq '' -or $t.StartsWith('#', [StringComparison]::Ordinal)) { continue }
    $m = [regex]::Match($t, '^(seeds|reference|projects|done-shoots|tree-prefix)[ \t]+(.+)$')
    if (-not $m.Success) { Stop-Plan $p "rules line $n isn't a rule: $t"; continue }
    $word = $m.Groups[1].Value; $val = Trim2 $m.Groups[2].Value
    if ($word -ceq 'tree-prefix') { $prefixes.Add([pscustomobject]@{ N = $n; Prefix = $val }); continue }
    $folder = $val.TrimEnd('/').TrimStart('/')
    $segs = @(); if ($folder -ne '') { $segs = @($folder.Split('/')) }
    $badSeg = @($segs | Where-Object { $_ -eq '' -or $_.StartsWith('.', [StringComparison]::Ordinal) }).Count -gt 0
    if ($badSeg -or ($segs.Count -gt 0 -and ($segs[0] -ceq 'Templates' -or $segs[0] -ceq 'Bases' -or $segs[0] -ceq 'Views'))) {
      Stop-Plan $p "rules line ${n}: the folder $val can't be used (hidden, or one of the Almanac's own folders)"; continue
    }
    if ($folder -ne '' -and -not (DirExact $V $folder)) { Stop-Plan $p "rules line ${n}: the folder $folder doesn't exist"; continue }
    $rootSeeds = ($folder -eq '' -and $word -ceq 'seeds')
    $key = if ($rootSeeds) { "`0seeds-root" } else { $folder }
    if ($seen.ContainsKey($key)) { Stop-Plan $p ("rules line ${n}: " + (ShowDir $folder) + " already has a rule on line " + $seen[$key]); continue }
    $seen[$key] = $n
    $depth = if ($folder -eq '') { if ($rootSeeds) { 0.5 } else { 0 } } else { $segs.Count }
    $folders.Add([pscustomobject]@{ N = $n; Word = $word; Folder = $folder; Depth = [double]$depth; RootOnly = $rootSeeds })
  }
  return [pscustomobject]@{ Folders = $folders; Prefixes = $prefixes }
}

function Rule-For($rules, [string]$dir) {
  $best = $null
  foreach ($r in $rules.Folders) {
    $f = $r.Folder
    $cov = if ($r.RootOnly) { $dir -eq '' } else { $f -eq '' -or $dir -ceq $f -or $dir.StartsWith("$f/", [StringComparison]::Ordinal) }
    if (-not $cov) { continue }
    if ($null -eq $best -or $r.Depth -gt $best.Depth) { $best = $r }
  }
  return $best
}

function Prefix-For($rules, [string]$name) {
  $best = $null
  $ln = Lci $name
  foreach ($x in $rules.Prefixes) {
    if (-not $ln.StartsWith((Lci $x.Prefix), [StringComparison]::Ordinal)) { continue }
    if ($null -eq $best -or $x.Prefix.Length -gt $best.Prefix.Length) { $best = $x }
  }
  return $best
}

# ---------------------------------------------------------------------------
# Settings (§17.3 step 2)
# ---------------------------------------------------------------------------
function SetK($o, [string]$k, $val, $rows, [string]$label = $null) {
  $had = OHas $o $k
  $old = OGet $o $k
  if ($had -and (JSame $old $val)) { return }
  OSet $o $k $val
  $oldText = if ($had) { JCompact $old } else { '(none)' }
  $rows.Add(@($(if ($label) { $label } else { $k }), $oldText, (JCompact $val)))
}
function StrOf($x) { if ($x -is [string]) { return $x }; return $null }

function Plan-Settings($p, [string]$V, [string]$NEW, [bool]$rehearsal, $moves) {
  $cur = NewDict
  foreach ($f in @('app', 'core-plugins', 'templates', 'hotkeys', 'types', 'bookmarks', 'appearance')) {
    $path = "$V/.obsidian/$f.json"
    if (-not [System.IO.File]::Exists($path)) { continue }
    $ok = $true; $val = $null
    try { $val = JsonRead (ReadText $path) } catch { $ok = $false }
    if (-not $ok -or (-not (IsObj $val) -and -not ($f -eq 'core-plugins' -and (IsArr $val)))) { Stop-Plan $p "can't read .obsidian/$f.json: it isn't valid JSON"; continue }
    $cur[$f] = $val
  }
  $files = NewList
  $add = { param($name, $obj, $rows) if ($rows.Count -gt 0) { $files.Add([pscustomobject]@{ File = "$name.json"; Obj = $obj; Rows = $rows }) } }

  # app.json
  $o = if ($cur.ContainsKey('app')) { $cur['app'] } else { JObj }; $r = NewList
  SetK $o 'newFileLocation' 'folder' $r; SetK $o 'newFileFolderPath' 'Seeds' $r
  SetK $o 'attachmentFolderPath' './' $r; SetK $o 'propertiesInDocument' 'hidden' $r
  SetK $o 'defaultViewMode' 'preview' $r; SetK $o 'alwaysUpdateLinks' $true $r
  & $add 'app' $o $r

  # core-plugins.json: an object of id: true/false, or an older array of ids (kept an array).
  $r = NewList
  $o = $null; if ($cur.ContainsKey('core-plugins')) { $o = $cur['core-plugins'] }
  if (IsArr $o) {
    $ids = New-Object 'System.Collections.Generic.List[string]'
    foreach ($x in $o) { if ($x -is [string]) { $ids.Add($x) } else { $ids.Add((JCompact $x)) } }
    $on = { param($id) if (-not $ids.Contains($id)) { $ids.Add($id); $r.Add(@($id, '(none)', 'true')) } }
    $off = { param($id) if ($ids.Contains($id)) { while ($ids.Remove($id)) { }; $r.Add(@($id, 'true', '(none)')) } }
    if ($rehearsal) { & $off 'sync' }
    & $on 'templates'; & $on 'bases'; & $off 'daily-notes'
    & $add 'core-plugins' (ArrOf $ids) $r
  } else {
    if ($null -eq $o) {
      # No file: start from the Almanac's full list, as a fresh vault has it.
      $o = JObj
      $src = JsonRead (ReadText "$NEW/.obsidian/core-plugins.json")
      foreach ($k in (OKeys $src)) { SetK $o $k (OGet $src $k) $r }
    }
    if ($rehearsal) { SetK $o 'sync' $false $r }
    SetK $o 'templates' $true $r; SetK $o 'bases' $true $r; SetK $o 'daily-notes' $false $r
    & $add 'core-plugins' $o $r
  }

  # templates.json
  $o = if ($cur.ContainsKey('templates')) { $cur['templates'] } else { JObj }; $r = NewList
  if (OHas $o 'folder') {
    $fv = OGet $o 'folder'
    $isStr = $fv -is [string]
    if (-not $isStr -or ($fv -ne '' -and $fv -cne 'Templates')) {
      $shown = if ($isStr) { $fv } else { JCompact $fv }
      Stop-Plan $p "templates.json puts templates in $shown; the Almanac needs Templates (change it by hand, or move your templates)"
    }
  }
  SetK $o 'folder' 'Templates' $r; SetK $o 'dateFormat' 'YYYY-MM-DD' $r
  & $add 'templates' $o $r

  # hotkeys.json: Mod+T inserts a template.
  $o = if ($cur.ContainsKey('hotkeys')) { $cur['hotkeys'] } else { JObj }; $r = NewList
  $id = 'templates:insert-template'
  $want = JsonRead '{"modifiers":["Mod"],"key":"T"}'
  $list = OGet $o $id
  $has = $false
  if (IsArr $list) { foreach ($x in $list) { if (JSame $x $want) { $has = $true } } }
  if (-not $has) {
    $newVal = NewList
    if (IsArr $list) { foreach ($x in $list) { $newVal.Add($x) } }
    $newVal.Add($want)
    SetK $o $id $newVal $r
  }
  & $add 'hotkeys' $o $r

  # types.json: the Almanac's property types; a clash (same name ignoring case, other type) stops.
  $o = if ($cur.ContainsKey('types')) { $cur['types'] } else { JObj }; $r = NewList
  $typeMap = OGet $o 'types'
  if (-not (IsObj $typeMap)) { $typeMap = JObj }
  foreach ($t in $TYPES) {
    $name = $t[0]; $type = $t[1]
    $hit = $null
    foreach ($k in $typeMap.K) { if ((Lci $k) -ceq $name) { $hit = $k; break } }
    if ($null -ne $hit) {
      $have = OGet $typeMap $hit
      if (-not ($have -is [string]) -or $have -cne $type) {
        $shown = if ($have -is [string]) { $have } else { JCompact $have }
        Stop-Plan $p "types.json gives $hit the type $shown; the Almanac needs $name as $type"
      }
      continue
    }
    OSet $typeMap $name $type
    $r.Add(@("types/$name", '(none)', (JCompact $type)))
  }
  if ($r.Count -gt 0) { OSet $o 'types' $typeMap }
  & $add 'types' $o $r

  # bookmarks.json: the six views pages first, then the existing bookmarks (paths of notes that move follow them).
  $o = if ($cur.ContainsKey('bookmarks')) { $cur['bookmarks'] } else { JObj }; $r = NewList
  $old = OGet $o 'items'
  if (-not (IsArr $old)) { $old = $null }
  $items = NewList; if ($null -ne $old) { $items = JCopy $old }
  $src = JsonRead (ReadText "$NEW/.obsidian/bookmarks.json")
  $srcBy = NewDict
  foreach ($i in (OGet $src 'items')) { $srcBy[(OGet $i 'path')] = $i }
  $pathOf = { param($i) if ((IsObj $i) -and ((OGet $i 'type') -is [string]) -and (OGet $i 'type') -ceq 'file' -and ((OGet $i 'path') -is [string])) { return (OGet $i 'path') }; return $null }
  $follow = { param($list)
    foreach ($i in $list) {
      $pth = & $pathOf $i
      if ($null -ne $pth -and $moves.ContainsKey($pth)) { OSet $i 'path' $moves[$pth] }
      if ((IsObj $i) -and (IsArr (OGet $i 'items'))) { & $follow (OGet $i 'items') }
    }
  }
  & $follow $items
  $newVal = NewList
  foreach ($val in $VIEWS) {
    $mine = $null
    foreach ($i in $items) { if ((& $pathOf $i) -ceq $val) { $mine = $i; break } }
    if ($null -ne $mine) { $newVal.Add($mine) } else { $newVal.Add((JCopy $srcBy[$val])) }
  }
  foreach ($i in $items) { $x = & $pathOf $i; if (-not ($null -ne $x -and $VIEWS -ccontains $x)) { $newVal.Add($i) } }
  if ($null -eq $old -or -not (JSame $old $newVal)) {
    OSet $o 'items' $newVal
    $oldText = if ($null -ne $old) { JCompact $old } else { '(none)' }
    $r.Add(@('items', $oldText, (JCompact $newVal)))
  }
  & $add 'bookmarks' $o $r

  # appearance.json: the four snippets on, as a set; the theme and everything else left alone.
  $o = if ($cur.ContainsKey('appearance')) { $cur['appearance'] } else { JObj }; $r = NewList
  $old = OGet $o 'enabledCssSnippets'
  $on = NewList
  if (IsArr $old) { foreach ($x in $old) { $on.Add($x) } }
  foreach ($s in $SNIPPETS_ON) {
    $there = $false
    foreach ($x in $on) { if ($x -is [string] -and $x -ceq $s) { $there = $true } }
    if (-not $there) { $on.Add($s) }
  }
  SetK $o 'enabledCssSnippets' $on $r
  & $add 'appearance' $o $r

  return , $files
}

# ---------------------------------------------------------------------------
# A note's new text (§17.3 step 4)
# ---------------------------------------------------------------------------
function Kind-Lines($fate) {
  switch ($fate.Kind) {
    'tree' { return @(@('type', @('type: tree')), @('related', @('related:')), @('state', @('state: Healthy')), @('visit_due', @('visit_due:')),
        @('created', @("created: $($fate.Created)")), @('cssclasses', @('cssclasses:', '  - alm-tree'))) }
    'shoot' {
      $done = if ($fate.Done -ne '') { "done: $($fate.Done)" } else { 'done:' }
      return @(@('type', @('type: shoot')), @('related', @('related:')), @('state', @("state: $($fate.State)")), @('visit_due', @('visit_due:')),
        @('created', @("created: $($fate.Created)")), @('done', @($done)), @('cssclasses', @('cssclasses:', '  - alm-shoot'))) }
    'reference' { return @(, @('type', @('type: reference'))) }
    'seed' { if ($fate.Related -ne '') { return @(, @('related', @('related:', "  - `"[[$($fate.Related)]]`""))) } }
  }
  return @()
}
$SECTIONS = @{
  tree  = @(@('## Open leaves', '![[Leaves.base#On this Tree|no-toolbar]]'), @('## Shoots', '![[Shoots.base#On this Tree|no-toolbar]]'), @('## Related trees', '![[Trees.base#Related Trees|no-toolbar]]'))
  shoot = @(@('## Leaves', '![[Leaves.base#On this Shoot|no-toolbar]]'), @('## Related', '![[Related.base#Named here|no-toolbar]]'))
}

function Transform([string]$text, $fate) {
  $add = @(Kind-Lines $fate)
  if ($add.Count -eq 0) { return $null }
  $n = SplitNote $text
  $fm = FmEntries $n
  $out = New-Object 'System.Collections.Generic.List[string]'
  $out.Add('---')
  $used = NewDict
  foreach ($a in $add) {
    $k = $a[0]; $lines = @($a[1])
    $have = FmFind $fm.Entries $k
    if ($null -ne $have -and $k -ceq 'cssclasses') {
      $mine = $lines[1].Substring(4)
      foreach ($l in $lines) { $out.Add($l) }
      foreach ($c in (FmItems $have)) { if ($c -cne $mine) { $out.Add("  - $c") } }
      $used[$k] = $true; continue
    }
    if ($null -ne $have -and ($k -ceq 'created' -or $k -ceq 'done' -or $k -ceq 'visit_due' -or ($k -ceq 'related' -and $fate.Kind -cne 'seed'))) {
      foreach ($l in $have.Lines) { $out.Add($l) }
      $used[$k] = $true; continue
    }
    if ($null -ne $have) { $used[$k] = $true }
    foreach ($l in $lines) { $out.Add($l) }
  }
  foreach ($l in $fm.Pre) { $out.Add($l) }
  foreach ($e in $fm.Entries) { if (-not $used.ContainsKey($e.Key)) { foreach ($l in $e.Lines) { $out.Add($l) } } }
  $out.Add('---')
  $body = New-Object 'System.Collections.Generic.List[string]'
  $start = if ($n.Fe -ge 0) { $n.Fe + 1 } else { 0 }
  for ($i = $start; $i -lt $n.Lines.Count; $i++) { $body.Add($n.Lines[$i]) }
  $endnl = $n.EndNl -or $body.Count -eq 0
  if ($SECTIONS.ContainsKey($fate.Kind)) {
    if ($body.Count -gt 0 -and $body[0] -ne '') { $body.Insert(0, '') }
    $body.Insert(0, $HEADER)
    foreach ($s in $SECTIONS[$fate.Kind]) {
      while ($body.Count -gt 0 -and $body[$body.Count - 1] -eq '') { $body.RemoveAt($body.Count - 1) }
      if ($body.Count -gt 0) { $body.Add('') }
      $body.Add($s[0]); $body.Add($s[1])
    }
    $endnl = $true
  }
  $all = New-Object 'System.Collections.Generic.List[string]'
  $all.AddRange($out); $all.AddRange($body)
  $res = [string]::Join($n.Eol, $all.ToArray())
  if ($endnl) { $res += $n.Eol }
  if ($n.Bom) { $res = $BOM + $res }
  return $res
}

function Push-Flag($f, [string]$flag) { $f.Flags.Add($flag) }

# ---------------------------------------------------------------------------
# The plan
# ---------------------------------------------------------------------------
function New-Plan([string]$V, [string]$NEW, [string]$today, [bool]$rehearsal) {
  $p = [pscustomobject]@{ Stops = (NewList); Warnings = (NewList); Links = (NewList); Settings = (NewList); Leftover = (NewList)
    Folders = (NewList); Wrote = (NewList); Install = (NewList); Vault = $V; Today = $today; Rehearsal = $rehearsal
    Fates = $null; Shoots = $null; SetFiles = $null }

  if (-not [System.IO.Directory]::Exists("$V/.obsidian")) { Stop-Plan $p "no .obsidian folder: this doesn't look like a vault"; return $p }
  $top = Entries $V
  foreach ($n in $top) {
    if ($n -cne '.obsidian' -and $n.StartsWith('.obsidian', [StringComparison]::Ordinal) -and [System.IO.Directory]::Exists("$V/$n")) {
      Stop-Plan $p "a second config folder, ${n}: only .obsidian may exist (Obsidian lets each device rename it, and the tool can't tell which is live)"
    }
  }
  $rules = Read-Rules $p $V
  $walked = Walk $V
  $notes = $walked.Notes; $files = $walked.Files; $dirs = $walked.Dirs

  foreach ($r in $notes) { $b = BaseOf $r; if ($b.StartsWith('Adopted - ', [StringComparison]::Ordinal) -and $b.EndsWith('.md', [StringComparison]::Ordinal)) { Stop-Plan $p "already adopted: $r is a run record" } }
  foreach ($l in (EarlierApplies $V 'adopt')) {
    Stop-Plan $p ("already adopted: the log $l in " + (BaseOf (LogsDir $V)) + "/ is an earlier apply (after a restore, move it into rolled-back/)")
  }

  $inst = NewList
  foreach ($topf in @('Templates', 'Bases', 'Views', '.obsidian/snippets')) {
    foreach ($f in (AllFiles "$NEW/$topf")) { if ((BaseOf $f) -cne '.gitkeep') { $inst.Add("$topf/$f") } }
  }
  foreach ($f in $inst) {
    $here = "$V/$f"
    if ([System.IO.File]::Exists($here) -or [System.IO.Directory]::Exists($here)) {
      if ([System.IO.File]::Exists($here) -and (Sha1File $here) -ceq (Sha1File "$NEW/$f")) { $p.Install.Add(@($f, 'already there')) }
      else { Stop-Plan $p "$f already exists with different content from the Almanac's" }
    } else { $p.Install.Add(@($f, 'write')) }
  }
  if ($null -eq $rules) { return (Finish-Settings $p $V $NEW (NewDict)) }

  $taken = NewDict
  foreach ($x in $notes) { $taken[(Lci (Stem $x))] = $x }
  $fates = NewList; $shoots = NewDict
  foreach ($r in $rules.Folders) {
    if ($r.Word -cne 'projects') { continue }
    $pf = $r.Folder
    foreach ($d in $dirs) {
      if ((DirOf $d) -cne $pf) { continue }
      $own = Rule-For $rules $d
      if ($null -eq $own -or -not [object]::ReferenceEquals($own, $r)) { continue }
      $name = BaseOf $d
      $l = Lci $name
      if ($taken.ContainsKey($l)) { Stop-Plan $p ("the Shoot $name (from $d/) would clash with " + $taken[$l]); continue }
      if ($shoots.ContainsKey($l)) { Stop-Plan $p ("two project folders would both make the Shoot ${name}: " + $shoots[$l].From + "/ and $d/"); continue }
      $shoots[$l] = [pscustomobject]@{ Name = $name; From = $d; Path = "Shoots/$name.md" }
    }
  }
  foreach ($rel in $notes) {
    $dir = DirOf $rel; $name = Stem $rel
    $f = [pscustomobject]@{ Now = $rel; After = $rel; Kind = 'none'; State = ''; Related = ''; Created = ''; Done = ''
      Flags = (New-Object 'System.Collections.Generic.List[string]'); Name = $name; Base = $name; Renamed = $false
      Text = $null; Entries = $null; Linked = $null; New = $null }
    $px = if ($dir -eq '') { Prefix-For $rules $name } else { $null }
    $r = Rule-For $rules $dir
    if ($null -ne $px) {
      $f.Kind = 'tree'; $f.State = 'Healthy'; $f.Name = $name.Substring($px.Prefix.Length); $f.Renamed = $true
    } elseif ($null -eq $r) { Push-Flag $f 'left: no rule' }
    elseif ($r.Word -ceq 'seeds') { $f.Kind = 'seed' }
    elseif ($r.Word -ceq 'reference') { $f.Kind = 'reference' }
    elseif ($r.Word -ceq 'done-shoots') { $f.Kind = 'shoot'; $f.State = 'Done' }
    elseif ($dir -ceq $r.Folder) { $f.Kind = 'shoot'; $f.State = 'Active' }
    else {
      $restp = if ($r.Folder -eq '') { $dir } else { $dir.Substring($r.Folder.Length + 1) }
      $f.Kind = 'seed'; $f.Related = $restp.Split('/')[0]
    }
    $fates.Add($f)
  }

  foreach ($f in $fates) {
    if ($f.Kind -ceq 'none') { continue }
    $f.Text = ReadText "$V/$($f.Now)"
    $f.Entries = (FmEntries (SplitNote $f.Text)).Entries
    $ty = FmValue $f.Entries 'type'
    if ($ty -ne '') { Stop-Plan $p "$($f.Now) already has type: $ty; adoption is for plain notes (remove it by hand, or move the note out of the rules)" }
    $st = FmValue $f.Entries 'state'
    if ($st -ne '' -and $f.Kind -cne 'seed') { Stop-Plan $p "$($f.Now) already has state: $st" }
    $rel = FmItems (FmFind $f.Entries 'related')
    if ($rel.Count -gt 0 -and $f.Related -ne '') { Stop-Plan $p "$($f.Now) already has related: it would need the Shoot $($f.Related)" }
  }

  foreach ($f in $fates) {
    if ($f.Kind -cne 'tree' -and $f.Kind -cne 'shoot') { continue }
    $t = FileTimes "$V/$($f.Now)"; $b = $t[0]; $m = $t[1]
    if ($b -eq 0) { $f.Created = DayOfEpoch $m; Push-Flag $f 'no creation date: used modified date' }
    elseif ($b -gt $m) { $f.Created = DayOfEpoch $m; Push-Flag $f 'created after modified: used modified date' }
    else { $f.Created = DayOfEpoch $b }
    if ($f.State -ceq 'Done') { $f.Done = DayOfEpoch $m }
    foreach ($k in @('created', 'done', 'visit_due')) {
      if ($null -ne (FmFind $f.Entries $k) -and ($k -cne 'done' -or $f.Kind -ceq 'shoot')) {
        Push-Flag $f "kept own $k"
        if ($k -ceq 'created') { $f.Created = FmValue $f.Entries $k }
        if ($k -ceq 'done') { $f.Done = FmValue $f.Entries $k }
      }
    }
    if (@($f.Flags | Where-Object { $_.Contains('used modified date') }).Count -gt 0) {
      $how = if ($b -ne 0) { 'after' } else { 'unknown, so' }
      Warn $p 'date' "$($f.Now): created $how modified; uses $($f.Created)"
    }
  }

  $newname = NewDict
  foreach ($k in $shoots.Keys) { $newname[$k] = $true }
  foreach ($f in $fates) {
    if ($f.Kind -cne 'tree') { continue }
    $l = Lci $f.Name
    if ($f.Name -eq '' -or $taken.ContainsKey($l) -or $newname.ContainsKey($l)) {
      $why = if ($f.Name -eq '') { 'nothing follows the prefix' } else { "$($f.Name) is taken" }
      Warn $p 'clash' "$($f.Now) keeps its full name: $why"
      Push-Flag $f 'prefix name taken: kept full name'
      $f.Name = $f.Base; $f.Renamed = $false
    }
    $newname[(Lci $f.Name)] = $true
  }

  $occupied = NewDict
  foreach ($x in $notes) { $occupied[(Lci $x)] = $true }
  foreach ($x in $files) { $occupied[(Lci $x)] = $true }
  foreach ($s in $shoots.Values) { $occupied[(Lci $s.Path)] = $true }
  $KindFolder = NewDict; $KindFolder['tree'] = 'Trees'; $KindFolder['shoot'] = 'Shoots'; $KindFolder['reference'] = 'Reference'; $KindFolder['seed'] = 'Seeds'
  foreach ($f in $fates) {
    if ($f.Kind -ceq 'none') { continue }
    $target = $KindFolder[$f.Kind] + "/$($f.Name).md"
    if ($target -ceq $f.Now) { continue }
    if ($occupied.ContainsKey((Lci $target))) {
      Warn $p 'clash' "$($f.Now) stays where it is: $target is taken"
      Push-Flag $f ("left: name taken in " + $KindFolder[$f.Kind] + "/")
      $f.Name = $f.Base; $f.Renamed = $false
      continue
    }
    $occupied[(Lci $target)] = $true
    $f.After = $target
  }
  $lw = "Seeds/$LEFTOVER.md"
  if ($notes -ccontains $lw) { Stop-Plan $p "$lw is already a note: rename it first" }

  $count = NewDict; $rename = NewDict; $moving = NewDict
  foreach ($x in $notes) { $l = Lci (Stem $x); if ($count.ContainsKey($l)) { $count[$l]++ } else { $count[$l] = 1 } }
  foreach ($f in $fates) {
    if ($f.After -cne $f.Now) { $moving[(Lci ($f.Now.Substring(0, $f.Now.Length - 3)))] = $f }
    if (-not ($f.Renamed -and $f.After -cne $f.Now)) { continue }
    $l = Lci $f.Base
    if ($count[$l] -gt 1) { Warn $p 'clash' "links to $($f.Base) aren't rewritten: more than one note has that name"; continue }
    $rename[$l] = $f.Name
  }
  $script:ctx = [pscustomobject]@{ P = $p; F = $null; Changed = $false; Rename = $rename; Moving = $moving }
  $eval = [System.Text.RegularExpressions.MatchEvaluator] {
    param($m)
    $c = $script:ctx
    $bang = $m.Groups[1].Value; $tgt = $m.Groups[2].Value; $head = $m.Groups[3].Value; $alias = $m.Groups[4].Value
    $whole = $m.Value
    $bare = $tgt; $ext = ''
    if ($bare.EndsWith('.md', [StringComparison]::Ordinal)) { $bare = $bare.Substring(0, $bare.Length - 3); $ext = '.md' }
    $lt = Lci $bare
    if ($tgt.Contains('/')) {
      if ($c.Moving.ContainsKey($lt)) { $mv = $c.Moving[$lt]; Warn $c.P 'folder path' "$($c.F.Now): $whole points at $($mv.Now), which moves to $($mv.After); not rewritten" }
      return $whole
    }
    if ($c.Rename.ContainsKey($lt)) {
      $newVal = "$bang[[" + $c.Rename[$lt] + "$ext$head$alias]]"
      $c.P.Links.Add(@($c.F.Now, $whole, $newVal)); $c.Changed = $true
      return $newVal
    }
    return $whole
  }
  foreach ($f in $fates) {
    if ($null -eq $f.Text) { $f.Text = ReadText "$V/$($f.Now)" }
    $script:ctx.F = $f; $script:ctx.Changed = $false
    $t = [regex]::Replace($f.Text, $LINK, $eval)
    if ($script:ctx.Changed) { $f.Linked = $t }
  }

  foreach ($f in $fates) {
    $src = if ($null -ne $f.Linked) { $f.Linked } else { $f.Text }
    $newVal = if ($f.Kind -ceq 'none') { $null } else { Transform $src $f }
    if ($null -eq $newVal -and $null -ne $f.Linked) { $newVal = $f.Linked }
    $f.New = $newVal
    if ($null -ne $newVal -and -not (IsUtf8File "$V/$($f.Now)")) { Stop-Plan $p "$($f.Now) isn't UTF-8 text: save it as UTF-8 first (the tool would have to change it)" }
  }

  foreach ($file in $files) { if ($null -ne (Rule-For $rules (DirOf $file))) { $p.Leftover.Add($file) } }
  foreach ($file in $p.Leftover) { if ((BaseOf $file) -match '[\[\]|#^]') { Warn $p 'file name' "$file can't be linked by name: rename it by hand" } }

  $out = NewDict; $into = NewDict
  foreach ($f in $fates) { if ($f.After -cne $f.Now) { $out[$f.Now] = $true }; $into[(DirOf $f.After)] = $true }
  $empty = NewDict
  $sortedDirs = @($dirs | Sort-Object -Property @{ Expression = { ($_.ToCharArray() | Where-Object { $_ -eq '/' }).Count }; Descending = $true })
  # Deepest first (the order within a depth doesn't matter: a folder only looks at its children).
  foreach ($d in $sortedDirs) {
    if ($KIND_FOLDERS -ccontains $d -or $into.ContainsKey($d)) { continue }
    $e = Entries "$V/$d"
    if ($null -eq $e) { continue }
    $moved = $false; $other = $false
    foreach ($x in $e) {
      $r = "$d/$x"
      if ($x -ceq '.DS_Store') { continue }
      elseif ($out.ContainsKey($r)) { $moved = $true }
      elseif ([System.IO.Directory]::Exists("$V/$r") -and -not (IsLink "$V/$r") -and $empty.ContainsKey($r)) { $moved = $true }
      else { $other = $true }
    }
    if ($moved -and -not $other) { $empty[$d] = $true }
  }
  foreach ($d in (SortOrdinal $empty.Keys)) { $p.Folders.Add("$d/") }

  foreach ($s in (@($shoots.Values) | Sort-Object -Property @{ Expression = { $_.Name } } -CaseSensitive)) {
    $fate = [pscustomobject]@{ Kind = 'shoot'; State = 'Active'; Created = $today; Done = ''; Related = '' }
    $p.Wrote.Add(@($s.Path, 'shoot', (Transform '' $fate)))
  }
  $p.Fates = $fates
  $p.Shoots = @($shoots.Values)
  $mv = NewDict
  foreach ($f in $fates) { if ($f.After -cne $f.Now) { $mv[$f.Now] = $f.After } }
  return (Finish-Settings $p $V $NEW $mv)
}

function Finish-Settings($p, [string]$V, [string]$NEW, $moves) {
  $p.SetFiles = Plan-Settings $p $V $NEW $p.Rehearsal $moves
  foreach ($sf in $p.SetFiles) { foreach ($row in $sf.Rows) { $p.Settings.Add(@($sf.File, $row[0], $row[1], $row[2])) } }
  return $p
}

function Add-ToolSeeds($p, $o) {
  if ($p.Leftover.Count -gt 0) {
    $t = "Files that adoption left where they were. For each one: move it elsewhere, delete it, or keep it next to the note that uses it. When the list is done, delete this note.`n`n"
    foreach ($x in $p.Leftover) { $t += "- [[$x]]`n" }
    $p.Wrote.Add(@("Seeds/$LEFTOVER.md", 'seed', $t))
  }
  $in = if ($null -ne $p.Fates) { $p.Fates.Count } else { 0 }
  $out = $in + $p.Wrote.Count + 1
  $t = "This vault was adopted onto the Almanac on $($p.Today).`n`n" +
    "- Script: adopt-2.2, from the Almanac repo at version $($o.Version)`n" +
    "- Notes in: $in`n- Notes out: $out`n" +
    "- Log: $($o.LogName), in the folder " + (BaseOf (LogsDir $o.Vault)) + " next to this vault`n`n" +
    "Keep this note: it stops adoption running on this vault a second time.`n"
  $p.Wrote.Add(@("Seeds/Adopted - $($p.Today).md", 'seed', $t))
}

# ---------------------------------------------------------------------------
# The report (§17.3: the dry run's report, in order)
# ---------------------------------------------------------------------------
function New-Report($p, $o) {
  $r = NewReport
  Sec $r 'run' @('key', 'value')
  Row $r 'run' @('tool', 'adopt-2.2')
  Row $r 'run' @('mode', $(if ($o.Apply) { 'apply' } else { 'dry run' }))
  Row $r 'run' @('where', $(if ($p.Rehearsal) { 'rehearsal copy' } else { 'in place' }))
  Row $r 'run' @('vault', $o.Vault)
  Row $r 'run' @('changed', $o.Target)
  Row $r 'run' @('backup', $o.Backup)
  Row $r 'run' @('version', $o.Version)
  Row $r 'run' @('date', $p.Today)
  Row $r 'run' @('log', $o.Log)
  Sec $r 'stops' @('reason')
  foreach ($s in $p.Stops) { Row $r 'stops' @($s) }
  if ($p.Stops.Count -gt 0) {
    Sec $r 'result' @('message')
    Row $r 'result' @('Stopped before changing anything. Fix the vault by hand, then run the tool again.')
    return $r
  }
  Sec $r 'warnings' @('kind', 'detail')
  $no = NewDict
  foreach ($f in $p.Fates) { if ($f.Kind -ceq 'none') { $no[(ShowDir (DirOf $f.Now))] = $true } }
  foreach ($d in (SortOrdinal $no.Keys)) { Row $r 'warnings' @('no rule', $d) }
  foreach ($k in @('date', 'clash', 'folder path', 'file name')) { foreach ($x in $p.Warnings) { if ($x[0] -ceq $k) { Row $r 'warnings' $x } } }
  Sec $r 'notes' @('now', 'after', 'kind', 'state', 'related', 'created', 'done', 'flags')
  foreach ($f in $p.Fates) {
    $rel = if ($f.Related -ne '') { "[[$($f.Related)]]" } else { '' }
    Row $r 'notes' @($f.Now, $f.After, $f.Kind, $f.State, $rel, $f.Created, $f.Done, ($f.Flags -join '; '))
  }
  Sec $r 'links' @('note', 'old', 'new')
  foreach ($x in $p.Links) { Row $r 'links' $x }
  Sec $r 'settings' @('file', 'key', 'old', 'new')
  foreach ($x in $p.Settings) { Row $r 'settings' $x }
  Sec $r 'leftover' @('file')
  foreach ($x in $p.Leftover) { Row $r 'leftover' @($x) }
  Sec $r 'folders' @('removed')
  foreach ($x in $p.Folders) { Row $r 'folders' @($x) }
  Sec $r 'install' @('file', 'action')
  foreach ($x in $p.Install) { Row $r 'install' $x }
  Sec $r 'wrote' @('note', 'kind')
  foreach ($x in $p.Wrote) { Row $r 'wrote' @($x[0], $x[1]) }
  $k = @{}
  foreach ($f in $p.Fates) { if ($k.ContainsKey($f.Kind)) { $k[$f.Kind]++ } else { $k[$f.Kind] = 1 } }
  $in = $p.Fates.Count
  $nshoots = $p.Shoots.Count
  $nleft = 0
  foreach ($x in $p.Wrote) { if ($x[0] -ceq "Seeds/$LEFTOVER.md") { $nleft = 1 } }
  $after = NewDict
  foreach ($f in $p.Fates) { $after[$f.After] = $true }
  foreach ($x in $p.Wrote) { $after[$x[0]] = $true }
  $outn = $after.Count
  Sec $r 'counts' @('count', 'value')
  Row $r 'counts' @('notes in', $in)
  foreach ($x in @('tree', 'shoot', 'reference', 'seed')) { $c = if ($k.ContainsKey($x)) { $k[$x] } else { 0 }; Row $r 'counts' @("${x}s", "$c") }
  $none = if ($k.ContainsKey('none')) { $k['none'] } else { 0 }
  Row $r 'counts' @('left (no rule)', "$none")
  Row $r 'counts' @('folder shoots', "$nshoots")
  Row $r 'counts' @('leftover seed', "$nleft")
  Row $r 'counts' @('run record', '1')
  Row $r 'counts' @('notes out', "$outn")
  Row $r 'counts' @('counts match', $(if ($outn -eq $in + $nshoots + $nleft + 1) { 'yes' } else { 'no' }))
  Sec $r 'result' @('message')
  if ($o.Apply) { Row $r 'result' @('Adopted. Next: check-2.2 with this log, then the quick look (SPEC.md §17.6).') }
  else { Row $r 'result' @('Dry run: nothing was changed. Read the report; run again with --apply (or -Apply) to carry it out.') }
  return $r
}

# ---------------------------------------------------------------------------
# Applying the plan (§17.3 steps 2 to 7) to $W: the vault itself, or the rehearsal copy.
# ---------------------------------------------------------------------------
function Invoke-Plan($p, [string]$W, [string]$NEW) {
  $errors = NewList
  $try = { param([string]$what, [scriptblock]$code) try { & $code } catch { $errors.Add("${what}: " + $_.Exception.Message.Trim()) } }
  # Settings first: in a rehearsal this turns Sync off in the copy before anything else.
  $ordered = @($p.SetFiles | Where-Object { $_.File -ceq 'core-plugins.json' }) + @($p.SetFiles | Where-Object { $_.File -cne 'core-plugins.json' })
  foreach ($sf in $ordered) { & $try "settings $($sf.File)" { WriteText "$W/.obsidian/$($sf.File)" (JsonWrite $sf.Obj $true 0) } }
  foreach ($i in $p.Install) {
    if ($i[1] -cne 'write') { continue }
    & $try "install $($i[0])" { $dst = "$W/$($i[0])"; MakeDirs ([System.IO.Path]::GetDirectoryName($dst)); [System.IO.File]::Copy("$NEW/$($i[0])", $dst) }
  }
  foreach ($d in $KIND_FOLDERS) { & $try "folder $d" { MakeDirs "$W/$d" } }
  foreach ($f in $p.Fates) {
    $src = "$W/$($f.Now)"
    if ($null -ne $f.New) {
      & $try "note $($f.Now)" { $m = [System.IO.File]::GetLastWriteTimeUtc($src); WriteText $src $f.New; SetMtime $src $m }
    }
    if ($f.After -cne $f.Now) {
      & $try "move $($f.Now)" {
        $dst = "$W/$($f.After)"
        if ([System.IO.File]::Exists($dst) -or [System.IO.Directory]::Exists($dst)) { throw "$($f.After) exists" }
        MakeDirs ([System.IO.Path]::GetDirectoryName($dst))
        [System.IO.File]::Move($src, $dst)
      }
    }
  }
  foreach ($x in $p.Wrote) {
    & $try "write $($x[0])" { if ([System.IO.File]::Exists("$W/$($x[0])")) { throw "$($x[0]) exists" }; WriteText "$W/$($x[0])" $x[2] }
  }
  for ($i = $p.Folders.Count - 1; $i -ge 0; $i--) {
    $d = $p.Folders[$i]
    & $try "folder $d" {
      $dir = "$W/" + $d.TrimEnd('/')
      if ([System.IO.File]::Exists("$dir/.DS_Store")) { [System.IO.File]::Delete("$dir/.DS_Store") }
      # Windows won't remove a read-only folder, and OneDrive marks some folders read-only.
      $di = New-Object System.IO.DirectoryInfo($dir)
      if (($di.Attributes -band [System.IO.FileAttributes]::ReadOnly) -ne 0) { $di.Attributes = $di.Attributes -band (-bnot [System.IO.FileAttributes]::ReadOnly) }
      [System.IO.Directory]::Delete($dir, $false)
    }
  }
  return , $errors
}

# ---------------------------------------------------------------------------
# The command line
# ---------------------------------------------------------------------------
if (-not [System.IO.Directory]::Exists($Vault)) { SayErr "No such folder: [$Vault] (check for a trailing backslash before the closing quote)"; exit 1 }
$NEW = Join-Path (Split-Path -Parent $PSScriptRoot) 'vault'
if (-not [System.IO.File]::Exists((Join-Path $NEW 'Templates/Tree.md'))) { SayErr "Stopping: can't find the Almanac's files in $NEW. Run this from the repo's scripts folder."; exit 1 }
$Vault = (Resolve-Path -LiteralPath $Vault).ProviderPath.TrimEnd('\', '/')
$NEW = (Resolve-Path -LiteralPath $NEW).ProviderPath
$repo = Split-Path -Parent $PSScriptRoot
$today = Today; $ts = Stamp
$o = [pscustomobject]@{ Vault = $Vault; Version = (RepoVersion $repo); Apply = $false; Target = ''; Backup = ''; LogName = ''; Log = '' }

$p = New-Plan $Vault $NEW $today ([bool]$Rehearsal)
$copy = if ($Rehearsal) { "$Vault-rehearsal-$today" } else { '' }
if ($Rehearsal -and ([System.IO.Directory]::Exists($copy) -or [System.IO.File]::Exists($copy))) { Stop-Plan $p "$copy already exists: delete it, or rehearse tomorrow" }

if (-not $Apply -or $p.Stops.Count -gt 0) {
  $o.Target = if ($Rehearsal) { $copy } else { $Vault }
  $o.LogName = "adopt-dryrun-$ts.log"
  $o.Log = (LogsDir $Vault) + "/$($o.LogName)"
  if ($p.Stops.Count -eq 0) { Add-ToolSeeds $p $o }
  $title = if ($Apply) { 'adopt-2.2 apply (stopped)' } else { 'adopt-2.2 dry run' }
  $text = Render (New-Report $p $o) $title
  Say $text
  try { WriteText $o.Log $text } catch { SayErr "Couldn't write the log $($o.Log): $($_.Exception.Message)" }
  if ($p.Stops.Count -gt 0) { exit 2 }
  exit 0
}

$W = $Vault
if ($Rehearsal) {
  Say "Copying the vault to $copy (the rehearsal works only on the copy).`n"
  try { CopyTree $Vault $copy } catch { SayErr "Copy failed: $($_.Exception.Message). Nothing in the vault was changed."; exit 3 }
  $W = $copy
} else {
  Say "This adopts $Vault IN PLACE, after a full backup next to it.`nObsidian must be closed, and any folder sync paused.`nType y to go ahead: "
  $ans = [Console]::In.ReadLine()
  if ($null -eq $ans) { $ans = '' }
  $ans = $ans.TrimEnd()
  if ($ans -cne 'y' -and $ans -cne 'Y') { Say "Stopped. Nothing was changed.`n"; exit 1 }
  $bk = "$Vault-backup-adopt-$ts"
  if ([System.IO.Directory]::Exists($bk)) { SayErr "Stopping: $bk already exists."; exit 1 }
  Say "Backing up the vault to $bk`n"
  try { CopyTree $Vault $bk } catch { SayErr "Backup failed: $($_.Exception.Message). Nothing in the vault was changed."; exit 3 }
  $o.Backup = $bk
}
$o.Apply = $true; $o.Target = $W
$o.LogName = "adopt-apply-$ts.log"
$o.Log = (LogsDir $W) + "/$($o.LogName)"
if ($Rehearsal) { $o.Vault = $W }
Add-ToolSeeds $p $o
$o.Vault = $Vault
$errors = Invoke-Plan $p $W $NEW
$r = New-Report $p $o
if ($errors.Count -gt 0) {
  Sec $r 'errors' @('error')
  foreach ($e in $errors) { Row $r 'errors' @($e) }
  Row $r 'result' @('Something failed part-way. Restore from the backup (SPEC.md §17.6); never fix by hand.')
}
$text = Render $r 'adopt-2.2 apply'
Say $text
try { WriteText $o.Log $text } catch { SayErr "Couldn't write the log $($o.Log): $($_.Exception.Message)" }
if ($errors.Count -gt 0) { exit 3 }
exit 0
