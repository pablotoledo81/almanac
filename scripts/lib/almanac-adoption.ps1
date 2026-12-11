# Almanac 2.2: the shared code behind adopt-2.2.ps1, merge-2.2.ps1 and check-2.2.ps1 (SPEC.md §17).
# Windows PowerShell 5.1 or later. AlmanacAdoption.pm is the Perl twin used by the .sh scripts: the
# two follow the same rules and must print the same reports and write the same files.
#
# Text is read and written as UTF-8 without a byte-order mark, through .NET. JSON is read and
# written by the small reader and writer below (not ConvertFrom-Json / ConvertTo-Json), so both
# shells write the same bytes: objects keep their key order, numbers keep their exact text,
# one-item arrays stay arrays, and output is indented like Obsidian's (2 spaces).

$script:Utf8 = New-Object System.Text.UTF8Encoding($false)
$script:BOM = [string][char]0xFEFF
$script:HEADER = '![[Header.base#Header|no-toolbar alm-header]]'
$script:KIND_FOLDERS = @('Seeds', 'Trees', 'Shoots', 'Leaves', 'Reference')
$script:SNIPPETS_ON = @('hide-templates', 'hide-bases', 'almanac-ledger', 'almanac-icons-plants')
$script:VIEWS = @('Home', 'Trees', 'Shoots', 'Leaves', 'Dormant', 'Shed') | ForEach-Object { "Views/$_.md" }
$script:TYPES = @(@('type', 'text'), @('related', 'multitext'), @('state', 'text'), @('visit_due', 'date'), @('created', 'date'), @('done', 'date'))
$script:LINK = '(!?)\[\[([^\[\]|#\r\n]*)((?:#[^\[\]|\r\n]*)?)((?:\|[^\[\]\r\n]*)?)\]\]'
$script:TrimChars = [char[]]@(' ', "`t")

# ===========================================================================
# Small helpers
# ===========================================================================
function Trim2([string]$s) { return $s.Trim($script:TrimChars) }
function Lci([string]$s) { return $s.ToLowerInvariant() }
function BaseOf([string]$p) { $i = $p.LastIndexOf([char]'/'); if ($i -ge 0) { return $p.Substring($i + 1) }; return $p }
function DirOf([string]$p) { $i = $p.LastIndexOf([char]'/'); if ($i -ge 0) { return $p.Substring(0, $i) }; return '' }
function Stem([string]$p) { $b = BaseOf $p; if ($b.EndsWith('.md', [StringComparison]::Ordinal)) { return $b.Substring(0, $b.Length - 3) }; return $b }
function JoinRel([string]$d, [string]$n) { if ($d -eq '') { return $n }; return "$d/$n" }
function ShowDir([string]$d) { if ($d -eq '') { return '/' }; return "$d/" }
function NewDict { return New-Object 'System.Collections.Generic.Dictionary[string,object]' ([StringComparer]::Ordinal) }
function NewList { return , (New-Object 'System.Collections.Generic.List[object]') }
function SortOrdinal($items) {
  $l = New-Object 'System.Collections.Generic.List[string]'
  foreach ($x in $items) { $l.Add([string]$x) }
  $l.Sort([System.StringComparer]::Ordinal)
  return , ($l.ToArray())
}
function ReadText([string]$f) {
  if (-not [System.IO.File]::Exists($f)) { return $null }
  return $script:Utf8.GetString([System.IO.File]::ReadAllBytes($f))
}
function IsUtf8File([string]$f) {
  $strict = New-Object System.Text.UTF8Encoding($false, $true)
  try { [void]$strict.GetString([System.IO.File]::ReadAllBytes($f)); return $true } catch { return $false }
}
function WriteText([string]$f, [string]$s) {
  $d = [System.IO.Path]::GetDirectoryName($f)
  if ($d) { [System.IO.Directory]::CreateDirectory($d) | Out-Null }
  [System.IO.File]::WriteAllBytes($f, $script:Utf8.GetBytes($s))
}
function MakeDirs([string]$d) { if ($d -ne '') { [System.IO.Directory]::CreateDirectory($d) | Out-Null } }
function Today { return (Get-Date).ToString('yyyy-MM-dd') }
function Stamp { return (Get-Date).ToString('yyyyMMdd-HHmmss') }
function DayOfEpoch([long]$t) { return [DateTimeOffset]::FromUnixTimeSeconds($t).LocalDateTime.ToString('yyyy-MM-dd') }
function Sha1File([string]$f) {
  $sha = [System.Security.Cryptography.SHA1]::Create()
  try { return ([BitConverter]::ToString($sha.ComputeHash([System.IO.File]::ReadAllBytes($f)))).Replace('-', '').ToLowerInvariant() } finally { $sha.Dispose() }
}
function IsLink([string]$path) {
  # Only a symbolic link or a junction counts. Other reparse points, such as OneDrive's
  # Files On-Demand placeholders, are ordinary files and folders (as Perl's -l sees them on a Mac).
  $item = New-Object System.IO.FileInfo($path)
  if (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -eq 0) { return $false }
  $lt = (Get-Item -LiteralPath $path -Force).LinkType
  return ($lt -eq 'SymbolicLink' -or $lt -eq 'Junction')
}

# Entries of a folder (names), sorted; $null if it can't be read.
function Entries([string]$d) {
  if (-not [System.IO.Directory]::Exists($d)) { return $null }
  $names = @([System.IO.Directory]::GetFileSystemEntries($d) | ForEach-Object { [System.IO.Path]::GetFileName($_) })
  return , (SortOrdinal $names)
}

# Does a folder exist with exactly this name, letter case included? (Mac and Windows ignore case.)
function DirExact([string]$root, [string]$rel) {
  $cur = $root
  foreach ($seg in $rel.Split('/')) {
    $e = Entries $cur
    if ($null -eq $e -or -not ($e -ccontains $seg)) { return $false }
    $cur = "$cur/$seg"
    if (-not [System.IO.Directory]::Exists($cur) -or (IsLink $cur)) { return $false }
  }
  return $true
}

# ===========================================================================
# Walking a vault (see AlmanacAdoption.pm walk: the same rules)
# ===========================================================================
function Walk([string]$root) {
  $notes = NewList; $files = NewList; $dirs = NewList
  $stack = New-Object 'System.Collections.Generic.Queue[string]'
  $stack.Enqueue('')
  while ($stack.Count -gt 0) {
    $rel = $stack.Dequeue()
    $abs = if ($rel -eq '') { $root } else { "$root/$rel" }
    $e = Entries $abs
    if ($null -eq $e) { continue }
    foreach ($n in $e) {
      if ($n.StartsWith('.', [StringComparison]::Ordinal)) { continue }
      if ($rel -eq '' -and ($n -ceq 'Templates' -or $n -ceq 'Bases' -or $n -ceq 'Views')) { continue }
      $r = JoinRel $rel $n
      $full = "$abs/$n"
      if (IsLink $full) { continue }
      if ([System.IO.Directory]::Exists($full)) { $dirs.Add($r); $stack.Enqueue($r) }
      elseif ([System.IO.File]::Exists($full)) { if ($n.EndsWith('.md', [StringComparison]::Ordinal)) { $notes.Add($r) } else { $files.Add($r) } }
    }
  }
  return [pscustomobject]@{ Notes = (SortOrdinal $notes); Files = (SortOrdinal $files); Dirs = (SortOrdinal $dirs) }
}

function AllFiles([string]$root) {
  $out = NewList
  $stack = New-Object 'System.Collections.Generic.Queue[string]'
  $stack.Enqueue('')
  while ($stack.Count -gt 0) {
    $rel = $stack.Dequeue()
    $abs = if ($rel -eq '') { $root } else { "$root/$rel" }
    $e = Entries $abs
    if ($null -eq $e) { continue }
    foreach ($n in $e) {
      $r = JoinRel $rel $n
      $full = "$abs/$n"
      if (IsLink $full) { continue }
      if ([System.IO.Directory]::Exists($full)) { $stack.Enqueue($r) } elseif ([System.IO.File]::Exists($full)) { $out.Add($r) }
    }
  }
  return , (SortOrdinal $out)
}

# ===========================================================================
# JSON: an order-keeping reader and an Obsidian-style writer
# ===========================================================================
# Objects: @{ T='obj'; K=keys in order; M=dictionary }. Numbers: @{ T='num'; V=exact text }.
# true/false: [bool]. null: $null. Arrays: List[object]. Strings: [string].
function JObj { return [pscustomobject]@{ T = 'obj'; K = (New-Object 'System.Collections.Generic.List[string]'); M = (NewDict) } }
function JNum([string]$t) { return [pscustomobject]@{ T = 'num'; V = $t } }
function IsObj($v) { return ($v -is [psobject] -and $null -ne $v.PSObject.Properties['T'] -and $v.T -eq 'obj') }
function IsNum($v) { return ($v -is [psobject] -and $null -ne $v.PSObject.Properties['T'] -and $v.T -eq 'num') }
function IsArr($v) { return ($v -is [System.Collections.Generic.List[object]]) }
function OGet($o, [string]$k) { if ($o.M.ContainsKey($k)) { return , $o.M[$k] }; return $null }
function OHas($o, [string]$k) { return $o.M.ContainsKey($k) }
function OKeys($o) { return , ($o.K.ToArray()) }
function OSet($o, [string]$k, $v) { if (-not $o.M.ContainsKey($k)) { $o.K.Add($k) }; $o.M[$k] = $v }
function ODel($o, [string]$k) { if ($o.M.ContainsKey($k)) { [void]$o.M.Remove($k); [void]$o.K.Remove($k) } }
function ArrOf($items) { $l = NewList; foreach ($x in $items) { $l.Add($x) }; return , $l }

function JsonRead([string]$text) {
  if ($text.StartsWith($script:BOM, [StringComparison]::Ordinal)) { $text = $text.Substring(1) }
  $st = [pscustomobject]@{ S = $text; P = 0 }
  $v = JV $st
  JWs $st
  if ($st.P -ne $st.S.Length) { throw 'bad json' }
  return , $v
}
function JWs($st) { while ($st.P -lt $st.S.Length -and " `t`r`n".IndexOf($st.S[$st.P]) -ge 0) { $st.P++ } }
function JEat($st, [string]$lit) {
  if ($st.P + $lit.Length -le $st.S.Length -and [string]::CompareOrdinal($st.S, $st.P, $lit, 0, $lit.Length) -eq 0) { $st.P += $lit.Length; return $true }
  return $false
}
function JV($st) {
  JWs $st
  if (JEat $st '{') {
    $o = JObj
    JWs $st
    if (JEat $st '}') { return $o }
    while ($true) {
      JWs $st
      $k = JS $st; if ($null -eq $k) { throw 'bad json' }
      JWs $st; if (-not (JEat $st ':')) { throw 'bad json' }
      $v = JV $st
      OSet $o $k $v
      JWs $st
      if (JEat $st ',') { continue }
      if (JEat $st '}') { break }
      throw 'bad json'
    }
    return $o
  }
  if (JEat $st '[') {
    $a = NewList
    JWs $st
    if (JEat $st ']') { return , $a }
    while ($true) {
      $v = JV $st
      $a.Add($v)
      JWs $st
      if (JEat $st ',') { continue }
      if (JEat $st ']') { break }
      throw 'bad json'
    }
    return , $a
  }
  $s = JS $st
  if ($null -ne $s) { return $s }
  $m = [regex]::Match($st.S.Substring($st.P), '^-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][-+]?[0-9]+)?')
  if ($m.Success -and $m.Length -gt 0) { $st.P += $m.Length; return (JNum $m.Value) }
  if (JEat $st 'true') { return $true }
  if (JEat $st 'false') { return $false }
  if (JEat $st 'null') { return $null }
  throw 'bad json'
}
function JS($st) {
  if (-not (JEat $st '"')) { return $null }
  $sb = New-Object System.Text.StringBuilder
  while ($true) {
    if ($st.P -ge $st.S.Length) { throw 'bad json' }
    $c = $st.S[$st.P]
    if ($c -eq '"') { $st.P++; return $sb.ToString() }
    if ([int]$c -lt 0x20) { throw 'bad json' }
    if ($c -eq '\') {
      if ($st.P + 1 -ge $st.S.Length) { throw 'bad json' }
      $e = $st.S[$st.P + 1]
      switch -CaseSensitive ([string]$e) {
        '"' { [void]$sb.Append('"') } '\' { [void]$sb.Append('\') } '/' { [void]$sb.Append('/') }
        'b' { [void]$sb.Append([char]8) } 'f' { [void]$sb.Append([char]12) } 'n' { [void]$sb.Append("`n") }
        'r' { [void]$sb.Append("`r") } 't' { [void]$sb.Append("`t") }
        'u' {
          $hex = $st.S.Substring($st.P + 2, [Math]::Min(4, $st.S.Length - $st.P - 2))
          if ($hex -notmatch '^[0-9a-fA-F]{4}$') { throw 'bad json' }
          [void]$sb.Append([char][Convert]::ToInt32($hex, 16)); $st.P += 4
        }
        default { throw 'bad json' }
      }
      $st.P += 2; continue
    }
    [void]$sb.Append($c); $st.P++
  }
}

function JsonStr([string]$s) {
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.Append('"')
  foreach ($c in $s.ToCharArray()) {
    $i = [int]$c
    if ($c -eq '\') { [void]$sb.Append('\\') }
    elseif ($c -eq '"') { [void]$sb.Append('\"') }
    elseif ($i -eq 8) { [void]$sb.Append('\b') }
    elseif ($i -eq 12) { [void]$sb.Append('\f') }
    elseif ($i -eq 10) { [void]$sb.Append('\n') }
    elseif ($i -eq 13) { [void]$sb.Append('\r') }
    elseif ($i -eq 9) { [void]$sb.Append('\t') }
    elseif ($i -lt 0x20) { [void]$sb.Append(('\u{0:x4}' -f $i)) }
    else { [void]$sb.Append($c) }
  }
  [void]$sb.Append('"')
  return $sb.ToString()
}
# JsonWrite value pretty level: pretty $false = compact (for logs), else JSON.stringify(v, null, 2) style.
function JsonWrite($v, [bool]$pretty, [int]$lvl = 0) {
  if ($null -eq $v) { return 'null' }
  if ($v -is [bool]) { if ($v) { return 'true' }; return 'false' }
  if (IsNum $v) { return $v.V }
  $pad = if ($pretty) { '  ' * ($lvl + 1) } else { '' }
  $end = if ($pretty) { "`n" + ('  ' * $lvl) } else { '' }
  $sep = if ($pretty) { ",`n" } else { ',' }
  $open = if ($pretty) { "`n" } else { '' }
  if (IsObj $v) {
    if ($v.K.Count -eq 0) { return '{}' }
    $colon = if ($pretty) { ': ' } else { ':' }
    $parts = foreach ($k in $v.K) { $pad + (JsonStr $k) + $colon + (JsonWrite $v.M[$k] $pretty ($lvl + 1)) }
    return '{' + $open + ($parts -join $sep) + $end + '}'
  }
  if (IsArr $v) {
    if ($v.Count -eq 0) { return '[]' }
    $parts = foreach ($x in $v) { $pad + (JsonWrite $x $pretty ($lvl + 1)) }
    return '[' + $open + ($parts -join $sep) + $end + ']'
  }
  return JsonStr ([string]$v)
}
function JCompact($v) { return JsonWrite $v $false 0 }
function JSame($a, $b) { return (JCompact $a) -ceq (JCompact $b) }
function JCopy($v) { return , (JsonRead (JCompact $v)) }

# ===========================================================================
# Notes: line endings, byte-order mark, front matter
# ===========================================================================
function SplitNote([string]$text) {
  $n = [pscustomobject]@{ Bom = $false; Eol = "`n"; EndNl = $false; Fe = -1; Lines = $null }
  if ($text.StartsWith($script:BOM, [StringComparison]::Ordinal)) { $n.Bom = $true; $text = $text.Substring(1) }
  if ($text.Contains("`r`n")) { $n.Eol = "`r`n" }
  if ($text.EndsWith("`n", [StringComparison]::Ordinal)) { $n.EndNl = $true }
  $lines = New-Object 'System.Collections.Generic.List[string]'
  if ($text.Length -gt 0) {
    $raw = $text.Split("`n")
    $last = $raw.Count; if ($n.EndNl) { $last-- }
    for ($i = 0; $i -lt $last; $i++) { $l = $raw[$i]; if ($l.EndsWith("`r", [StringComparison]::Ordinal)) { $l = $l.Substring(0, $l.Length - 1) }; $lines.Add($l) }
  }
  $n.Lines = $lines
  if ($lines.Count -gt 0 -and $lines[0] -ceq '---') {
    for ($i = 1; $i -lt $lines.Count; $i++) { if ($lines[$i] -ceq '---') { $n.Fe = $i; break } }
  }
  return $n
}
function Unquote([string]$s) {
  $s = Trim2 $s
  if ($s.Length -ge 2 -and (($s.StartsWith('"', [StringComparison]::Ordinal) -and $s.EndsWith('"', [StringComparison]::Ordinal)) -or ($s.StartsWith("'", [StringComparison]::Ordinal) -and $s.EndsWith("'", [StringComparison]::Ordinal)))) { $s = $s.Substring(1, $s.Length - 2) }
  return $s
}
function FmEntries($n) {
  $e = NewList; $pre = NewList
  if ($n.Fe -ge 0) {
    for ($i = 1; $i -lt $n.Fe; $i++) {
      $l = $n.Lines[$i]
      $m = [regex]::Match($l, '^([A-Za-z_][A-Za-z0-9_-]*):(.*)$')
      if ($m.Success) { $ls = New-Object 'System.Collections.Generic.List[string]'; $ls.Add($l); $e.Add([pscustomobject]@{ Key = $m.Groups[1].Value; Val = (Trim2 $m.Groups[2].Value); Lines = $ls }) }
      elseif ($e.Count -gt 0) { $e[$e.Count - 1].Lines.Add($l) }
      else { $pre.Add($l) }
    }
  }
  return [pscustomobject]@{ Entries = $e; Pre = $pre }
}
function FmFind($e, [string]$k) { foreach ($x in $e) { if ($x.Key -ceq $k) { return $x } }; return $null }
function FmItems($en) {
  $out = NewList
  if ($null -eq $en) { return , $out }
  $v = $en.Val
  $m = [regex]::Match($v, '^\[(.*)\]$')
  if ($m.Success) { foreach ($x in $m.Groups[1].Value.Split(',')) { $u = Unquote $x; if ($u -ne '') { $out.Add($u) } }; return , $out }
  if ($v -ne '') { $out.Add((Unquote $v)); return , $out }
  for ($i = 1; $i -lt $en.Lines.Count; $i++) {
    $mm = [regex]::Match($en.Lines[$i], '^\s*-\s*(.*)$')
    if ($mm.Success) { $u = Unquote $mm.Groups[1].Value; if ($u -ne '') { $out.Add($u) } }
  }
  return , $out
}
function FmValue($e, [string]$k) { $i = FmItems (FmFind $e $k); if ($i.Count -gt 0) { return [string]$i[0] }; return '' }

# ===========================================================================
# Reports and logs: sections of tab-separated rows (SPEC.md §17.1)
# ===========================================================================
function NewReport { return [pscustomobject]@{ Order = (New-Object 'System.Collections.Generic.List[string]'); S = (NewDict); Head = (NewDict) } }
function Sec($r, [string]$name, [string[]]$head) { $r.Order.Add($name); $r.S[$name] = (New-Object 'System.Collections.Generic.List[string]'); $r.Head[$name] = ($head -join "`t") }
function Row($r, [string]$name, [object[]]$cells) {
  $c = foreach ($x in $cells) { if ($null -ne $x -and [string]$x -ne '') { [string]$x } else { '-' } }
  $r.S[$name].Add((@($c) -join "`t"))
}
function Render($r, [string]$title) {
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.Append("# $title`n")
  foreach ($name in $r.Order) {
    [void]$sb.Append("`n## $name`n" + $r.Head[$name] + "`n")
    foreach ($l in $r.S[$name]) { [void]$sb.Append("$l`n") }
  }
  return $sb.ToString()
}
function ReadLog([string]$f) {
  $t = ReadText $f
  if ($null -eq $t) { return $null }
  $s = NewDict; $cur = $null; $head = $false
  foreach ($l in ($t -split "`r?`n")) {
    if ($l.StartsWith('## ', [StringComparison]::Ordinal)) { $cur = $l.Substring(3); $s[$cur] = (NewList); $head = $true; continue }
    if ($null -eq $cur -or $l -eq '') { continue }
    if ($head) { $head = $false; continue }
    $cells = @($l.Split("`t") | ForEach-Object { if ($_ -ceq '-') { '' } else { $_ } })
    $s[$cur].Add($cells)
  }
  return $s
}

function RepoVersion([string]$repo) {
  $v = ''
  try { $v = (& git -C $repo describe --tags --always --dirty 2>$null | Out-String).Trim() } catch { $v = '' }
  if ($v -eq '') { return 'unknown' }
  return $v
}

# A file's creation and last-modified times (epoch seconds; creation 0 if unknown).
function FileTimes([string]$f) {
  $fi = New-Object System.IO.FileInfo($f)
  $m = ([DateTimeOffset]$fi.LastWriteTimeUtc).ToUnixTimeSeconds()
  $b = [long]0
  if ($IsLinux) {
    $o = (& stat -c '%W' $f 2>$null | Out-String).Trim()
    if ($o -match '^\d+$') { $b = [long]$o }
  } else {
    $b = ([DateTimeOffset]$fi.CreationTimeUtc).ToUnixTimeSeconds()
  }
  return @($b, $m)
}
function SetMtime([string]$f, [DateTime]$utc) { [System.IO.File]::SetLastWriteTimeUtc($f, $utc) }

# Copy a whole folder, keeping modified (and, on Windows, creation) times. Throws on failure.
function CopyTree([string]$from, [string]$to) {
  if ([System.IO.Directory]::Exists($to) -or [System.IO.File]::Exists($to)) { throw "$to already exists" }
  [System.IO.Directory]::CreateDirectory($to) | Out-Null
  $e = Entries $from
  foreach ($n in $e) {
    $s = "$from/$n"; $d = "$to/$n"
    if (IsLink $s) {
      # Recreate the link (as the .sh version does). On Windows this may need Developer Mode or admin; if it fails, the copy fails and nothing is changed.
      $target = (Get-Item -LiteralPath $s -Force).Target
      New-Item -ItemType SymbolicLink -Path $d -Target $target | Out-Null
      continue
    }
    if ([System.IO.Directory]::Exists($s)) { CopyTree $s $d }
    else {
      [System.IO.File]::Copy($s, $d)
      [System.IO.File]::SetLastWriteTimeUtc($d, [System.IO.File]::GetLastWriteTimeUtc($s))
      if (-not $IsLinux -and -not $IsMacOS) { [System.IO.File]::SetCreationTimeUtc($d, [System.IO.File]::GetCreationTimeUtc($s)) }
    }
  }
}

function LogsDir([string]$v) { return "$v-almanac-logs" }
# Earlier applies of a tool in the logs folder, outside rolled-back/ (relative paths).
function EarlierApplies([string]$v, [string]$tool) {
  $root = LogsDir $v
  $found = NewList
  $stack = New-Object 'System.Collections.Generic.Queue[string]'
  $stack.Enqueue('')
  while ($stack.Count -gt 0) {
    $rel = $stack.Dequeue()
    $e = Entries $(if ($rel -eq '') { $root } else { "$root/$rel" })
    if ($null -eq $e) { continue }
    foreach ($n in $e) {
      $r = JoinRel $rel $n
      if ([System.IO.Directory]::Exists("$root/$r")) { if (-not ($rel -eq '' -and $n -ceq 'rolled-back')) { $stack.Enqueue($r) } }
      elseif ($n.StartsWith("$tool-apply-", [StringComparison]::Ordinal) -and $n.EndsWith('.log', [StringComparison]::Ordinal)) { $found.Add($r) }
    }
  }
  return , $found
}

function Say([string]$text) { [Console]::Out.Write($text) }
function SayErr([string]$text) { [Console]::Error.WriteLine($text) }
