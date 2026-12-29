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

# What's wrong with the capital letters in a note's properties, or ''. Obsidian's lists look for the exact names.
# Another app's `Type: meeting` is fine, so without a kind of ours only `type` is looked at.
function Get-WrongCapitals([string[]]$Lines, [string[]]$Names) {
  if ($Lines[0] -cne '---') { return '' }
  for ($i = 1; $i -lt $Lines.Count -and $Lines[$i] -cne '---'; $i++) {
    if ($Lines[$i] -match '^(type)\s*:\s*["'']?(tree|shoot|leaf|reference)["'']?\s*$') {
      $kind = $Matches[2].ToLowerInvariant()
      if ($Matches[1] -cne 'type' -or $Matches[2] -cne $kind) { return "$($Lines[$i].Trim()) should be type: $kind" }
    } elseif ($Lines[$i] -cmatch '^([^\s:]+)\s*:') {
      $name = $Matches[1]
      if ($Names -contains $name -and $Names -cnotcontains $name) { return "$name should be $($name.ToLowerInvariant())" }
    }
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

# Is this body on the new layout already?
function Test-NewBody([string[]]$Lines) {
  $roles = Get-Roles $Lines
  return @($roles -ceq 'header').Count -eq 1 -and @($roles -ceq 'new list').Count -eq 1 -and $roles -cnotcontains 'list'
}

# ---------------------------------------------------------------------------
# Properties
# ---------------------------------------------------------------------------
$Quoted = '"(?:[^"\\]|\\(?:[0abtnvfre "/\\N_LP]|x[0-9A-Fa-f]{2}|u[0-9A-Fa-f]{4}|U[0-9A-Fa-f]{8}))*"|''(?:[^'']|'''')*'''

# Can one value be read? It needn't be sensible, but Obsidian can't read any of a note's properties if one is broken.
function Test-Value([string]$Value) {
  if ($Value -cmatch '^["'']') { return $Value -cmatch "^(?:$Quoted)(?:\s+#.*)?$" }
  if ($Value -cmatch '^[\[{]') {
    $rest = ($Value -creplace $Quoted, '') -creplace '\s#.*$', ''
    while ($rest -cmatch '\[[^\[\]{}"]*\]|\{[^\[\]{}"]*\}') { $rest = $rest.Replace($Matches[0], '') }
    return $rest.Trim() -eq ''
  }
  if ($Value -cmatch '^[@`%&*!|>,\]}]|^[?:-](\s|$)') { return $false }
  return ($Value -creplace '\s#.*$', '') -cnotmatch ':(\s|$)'
}

# Can a property be read? More is the lines under it that belong to its value.
function Test-Property([string]$Value, [string[]]$More) {
  if ($Value -cmatch '^[|>]') { return $Value -cmatch '^[|>][-+1-9]*(\s+#.*)?$' }   # text over several lines
  if ($Value -ne '' -and $Value[0] -ne '#') {
    return -not ($More -cmatch '^-') -and (Test-Value ((@($Value) + @($More | ForEach-Object { $_.Trim() })) -join ' '))
  }
  foreach ($l in $More) {
    $item = $l.Trim() -creplace '^(-( +|$))+', ''
    if ($item -cmatch '^[^\s"''\[\]{}#][^:]*:(?:\s+(.*))?$') { $item = "$($Matches[1])" }   # `name: value`, further in
    if ($item -ne '' -and $item[0] -ne '#' -and -not (Test-Value $item)) { return $false }
  }
  return $true
}

# The lines of `cssclasses`, with the old classes as one alm-note, or with it added. $null if they can't be read.
function Get-NewClasses([string]$Value, [string[]]$Lines) {
  $ours = '^(["'']?)alm-(tree|shoot|leaf|note)\1$'
  if ($Lines.Count -gt 1 -or $Value -eq '' -or $Value[0] -eq '#') {   # a list, one to a line
    if ($Value -ne '' -and $Value[0] -ne '#') { return $null }
    $new = @($Lines[0]); $start = '  - '; $last = 0; $has = $false
    foreach ($l in $Lines | Select-Object -Skip 1) {
      if ($l -cmatch '^\s*(#|$)') { $new += $l; continue }
      if ($l -cnotmatch '^(\s*- +)(["'']?[^\s"''\[\]{},#]+["'']?)\s*$') { return $null }
      $start = $Matches[1]; $class = $Matches[2]
      if ($class -cmatch $ours) {
        if ($has) { continue }
        $has = $true
        if ($Matches[2] -cne 'note') { $l = $start + 'alm-note' }
      }
      $new += $l; $last = $new.Count - 1
    }
    if (-not $has) { $new = @($new[0..$last]) + ($start + 'alm-note') + @($new | Select-Object -Skip ($last + 1)) }
    return $new
  }

  [void]($Value -cmatch '^(.*?)(\s+#.*)?$')
  $inner = $Matches[1]; $comment = $Matches[2]
  $brackets = $inner -cmatch '^\[(.*)\]$'
  $classes = @(if ($brackets) { $Matches[1].Split(',') } elseif ($inner -cmatch '^(["''])(.*)\1$') { $Matches[2] -split '[,\s]+' } else { $inner -split '[,\s]+' })
  $classes = @($classes | ForEach-Object { $_.Trim() } | Where-Object { $_ -and ($brackets -or $_ -cnotmatch '^(~|null|Null|NULL)$') })
  if ($classes -cnotmatch '^(["'']?)[^\s"''\[\]{},#]+\1$') { return $null }
  $found = @($classes -cmatch $ours)
  if ($found.Count -eq 1 -and $found[0].Trim('"', "'") -ceq 'alm-note') { return $Lines }
  $new = @(); $has = $false
  foreach ($c in $classes) {
    if ($c -cnotmatch $ours) { $new += $c } elseif (-not $has) { $new += 'alm-note'; $has = $true }
  }
  if (-not $has) { $new += 'alm-note' }
  $text = $new -join ', '
  if ($brackets -or $new.Count -gt 1) { $text = "[$text]" }
  return "cssclasses: $text$comment"
}

# Values that can be read but don't make sense. They move as they are, and the log lists them.
$TreeStates = @('Healthy', 'Thirsty', 'Drowning', 'Dormant', 'Pruned')
$WorkStates = @('Active', 'Waiting', 'Dormant', 'Done', 'Pruned')
function Get-OddValues($Properties, [string]$Type) {
  $plain = { param($p)   # a value without its quotes or a comment, and with '' for null
    $v = "$(@($p.Value) + $p.More)".Trim() -creplace '(^|\s+)#.*$', ''
    if ($v -cmatch '^(["''])(.*)\1$') { $v = $Matches[2].Trim() }
    if ($v -cmatch '^(~|null|Null|NULL)$') { '' } else { $v } }
  if ($Type -and -not $OldNotes.ContainsKey($Type)) { "unknown type: $Type" }
  if (@('tree', 'shoot', 'leaf') -ccontains $Type) {
    $state = if ($Properties['state']) { & $plain $Properties['state'] } else { '' }
    $states = if ($Type -ceq 'tree') { $TreeStates } else { $WorkStates }
    if ($state -eq '') { 'no state' } elseif ($states -cnotcontains $state) { "$state isn't a state for this kind" }
  }
  foreach ($key in 'visit_due', 'created', 'done') {
    if (-not $Properties[$key]) { continue }
    $v = & $plain $Properties[$key]; $date = [datetime]::MinValue
    if ($v -ne '' -and -not ($v -cmatch '^\d{4}-\d\d-\d\d([T ]\d\d:\d\d(:\d\d)?)?$' -and
        [datetime]::TryParse($v, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$date))) { "$key isn't a date: $v" }
  }
  $related = $Properties['related']
  foreach ($l in @(if ($related) { @($related.Value) + $related.More })) {
    $rest = $l -creplace '"\[\[[^"]+\]\]"|''\[\[(?:[^'']|)+\]\]|""|', '' -creplace '(^|\s)#.*$', '' -creplace '^[\s-]+', ''
    if ($rest -creplace '[\s,\[\]]', '' -cnotmatch '^(~|null|Null|NULL)?$') { "related has something that isn't a link in quotes: $($rest.Trim())" }
  }
}

# A note's properties with the new class, what's missing, and a date in a blank `created`. Every other line stays as it is.
# Why says why they can't be read safely, or is ''. Odd is the values to check.
function Get-NewProperties([string[]]$Lines, [string]$Path, [string]$Type) {
  $stop = { param($why) [pscustomobject]@{ Lines = @(); Why = $why } }
  # Always $all.psbase.Keys and .Values: without psbase, a property called Keys or Values would come back instead.
  $all = New-Object System.Collections.Specialized.OrderedDictionary ([StringComparer]::Ordinal)
  $p = $null
  foreach ($l in $Lines) {
    if ($l -cmatch '^([^\s:#"''\[\]{}-][^:]*):(?:\s+(.*))?$') {
      $key = $Matches[1].TrimEnd(); $value = "$($Matches[2])".Trim()
      if ($all.Contains($key)) { return & $stop "it has $key twice" }
      $p = [pscustomobject]@{ Value = $value; Lines = @($l); More = @() }
      $all.Add($key, $p)
    } elseif ($p -and $l -cmatch '^\s*(#|$)') { $p.Lines += $l }
    elseif ($p -and $l -cmatch '^( +\S|-( |$))') { $p.Lines += $l; $p.More += $l }
    else { return & $stop "this line isn't a property: $l" }
  }
  foreach ($key in $all.psbase.Keys) {
    if (-not (Test-Property $all[$key].Value $all[$key].More)) { return & $stop "the value of $key is broken" }
  }

  $created = $all['created']
  if ($created -and -not $created.More.Count -and $created.Value -cmatch '^(?:~|null|Null|NULL|"\s*"|''\s*'')?\s*(#.*)?$') {
    $created.Lines[0] = "created: $(Get-FileDate $Path) $($Matches[1])".TrimEnd()
  }
  $classes = $all['cssclasses']
  if ($classes) {
    $classes.Lines = @(Get-NewClasses $classes.Value $classes.Lines)
    if ($null -eq $classes.Lines[0]) { return & $stop "it isn't clear what its classes are" }
  }
  $new = @(foreach ($p in $all.psbase.Values) { $p.Lines })
  foreach ($key in 'related', 'visit_due') { if (-not $all.Contains($key)) { $new += "${key}:" } }
  if (-not $created) { $new += "created: $(Get-FileDate $Path)" }
  if (-not $classes) { $new += $NoteClass }
  return [pscustomobject]@{ Lines = $new; Why = ''; Odd = @(Get-OddValues $all $Type) }
}

# What should happen to one note: New is its new text, or $null to leave it alone, and Why says why.
# Fine means that's as it should be, and the note doesn't need anyone to look at it.
function Get-Plan([string]$Path, [string]$Rel) {
  $leave = { param($why, [switch]$Fine) [pscustomobject]@{ Rel = $Rel; Path = $Path; Old = $null; New = $null; Why = $why; Fine = [bool]$Fine } }
  try { $text = $Utf8.GetString([System.IO.File]::ReadAllBytes($Path)) }
  catch [System.ArgumentException] { return & $leave "isn't UTF-8 text, so it can't be read safely" }
  catch { return & $leave "can't be read: $($_.Exception.Message)" }

  if ($text.IndexOf([char]0) -ge 0) { return & $leave "isn't UTF-8 text, so it can't be read safely" }

  # A byte-order mark and the kind of line ending are put back at the end.
  $mark = if ($text.StartsWith([string][char]0xFEFF, [StringComparison]::Ordinal)) { [string][char]0xFEFF } else { '' }
  $ending = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
  $lines = $text.Substring($mark.Length).Replace("`r`n", "`n").Replace("`r", "`n").Split("`n")
  if ($lines[0] -cmatch '^[\s\uFEFF]*---\s*$' -and $lines[0].Length -ne 3) {
    return & $leave "its first line is --- with something invisible beside it, so its properties can't be read safely"
  }
  $type = Get-NoteType $lines
  $inSeeds = $Rel -like 'Seeds/*'
  $names = if ($inSeeds -or $OldNotes.ContainsKey($type)) { @('type', 'related', 'state', 'visit_due', 'created', 'done', 'cssclasses') } else { @() }
  $wrong = Get-WrongCapitals $lines $names
  if ($wrong) { return & $leave "check the capital letters: $wrong" }
  if ($type -eq '' -and -not $inSeeds) { return & $leave "no type, and not in Seeds" -Fine }
  if ($type -ne '' -and -not $inSeeds -and -not $OldNotes.ContainsKey($type)) { return & $leave "unknown type: $type" -Fine }
  if ($text.Replace($ending, '') -cmatch '[\r\n]') {
    return & $leave "its line endings are a mix, or from an old Mac, so they can't be kept as they are"
  }

  $old = @(); $body = $lines
  if ($lines[0] -ceq '---') {
    $end = [array]::IndexOf($lines, '---', 1)
    if ($end -lt 0) { return & $leave "its properties have no closing ---, so they can't be read safely" }
    $old = @($lines | Select-Object -Skip 1 -First ($end - 1))
    $body = @($lines | Select-Object -Skip ($end + 1))
  }
  $properties = Get-NewProperties $old $Path $type
  if ($properties.Why) { return & $leave "its properties can't be read safely: $($properties.Why)" }
  if (($properties.Lines -join "`n") -ceq ($old -join "`n") -and (Test-NewBody $body)) { return & $leave 'already on the new layout' -Fine }
  $open = (Get-Blocks $body).Open
  if ($open) { return & $leave "ends in an unclosed $open, so the new Related list would land inside it" }
  $kept = Get-Writing $body
  $new = @('---') + $properties.Lines + @('---') + (Get-NewBody $kept.Writing)
  $newText = $mark + ($new -join $ending) + $ending
  if ([string]::Equals($newText, $text, [StringComparison]::Ordinal)) { return & $leave 'already on the new layout' -Fine }
  # A last check on this script itself: the only lines that may go are the ones it knows.
  foreach ($l in Get-Missing $text $newText) {
    if (@($OldLists) + $OldHeadings + $Header + $NewRelated -ccontains $l.TrimEnd()) { continue }
    if ($l -cmatch '^(cssclasses|created)\s*:|^\s*- +["'']?alm-(tree|shoot|leaf|note)["'']?\s*$') { continue }
    return & $leave "moving it would have lost this line, which is a fault in this script: $l"
  }
  $kind = switch -CaseSensitive ($type) { 'tree' { 'Trees' } 'shoot' { 'Shoots' } 'leaf' { 'Leaves' } 'reference' { 'References' } default { 'Seeds' } }
  return [pscustomobject]@{ Rel = $Rel; Path = $Path; Old = $text; New = $newText; Notes = $kept.Notes; Why = ''; Kind = $kind; Odd = $properties.Odd }
}

# The lines in $From that aren't in $To, leaving out blank ones.
function Get-Missing([string]$From, [string]$To) {
  $From = $From.Replace("`r", '').TrimStart([char]0xFEFF); $To = $To.Replace("`r", '').TrimStart([char]0xFEFF)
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
  if (-not [string]::Equals($Utf8.GetString([System.IO.File]::ReadAllBytes($Plan.Path)), $Plan.Old, [StringComparison]::Ordinal)) { throw 'it changed while the script was running' }
  $made = [System.IO.File]::GetCreationTimeUtc($Plan.Path)
  $new = [System.IO.Path]::Combine($Vault, '.almanac', 'one-off-move.tmp')
  try {
    [System.IO.File]::WriteAllBytes($new, $Utf8.GetBytes($Plan.New))
    [System.IO.File]::Replace($new, $Plan.Path, [NullString]::Value)
  } finally { [System.IO.File]::Delete($new) }
  if ([System.IO.File]::GetCreationTimeUtc($Plan.Path) -ne $made) { [System.IO.File]::SetCreationTimeUtc($Plan.Path, $made) }
  # Read it back.
  if (-not [string]::Equals($Utf8.GetString([System.IO.File]::ReadAllBytes($Plan.Path)), $Plan.New, [StringComparison]::Ordinal)) { throw "it was written, but isn't right. Copy it back from the backup" }
  if ($env:OS -eq 'Windows_NT' -and [System.IO.File]::GetCreationTimeUtc($Plan.Path) -ne $made) { throw 'it moved, but its creation date changed. The backup has the right one' }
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
$passed = 0   # notes in the folders it passes over
$plans = @(foreach ($f in $everything) {
    if ($f.Kind -ne 'file' -or [System.IO.Path]::GetExtension($f.Rel) -ne '.md') { continue }
    $folders = @($f.Rel.Split('/') | Select-Object -SkipLast 1)
    if ($folders.Count -and $Skip -contains $folders[0]) { $passed++; continue }
    if ($folders | Where-Object { $SkipAnywhere -contains $_ }) { $passed++; continue }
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

# Each note, with every line that goes or comes.
$failures = @(); $moved = @()
foreach ($p in $changes) {
  if ($Apply) {
    try { Write-Note $p } catch { $failures += "FAILED $($p.Rel): $($_.Exception.Message)"; continue }
    Say "CHANGED $($p.Rel)"
  } else {
    Say "WOULD CHANGE $($p.Rel)"
  }
  $moved += $p
  foreach ($l in $p.Notes) { Say "    $l" }
  foreach ($l in Get-Missing $p.Old $p.New) { Say "    - $l" }
  foreach ($l in Get-Missing $p.New $p.Old) { Say "    + $l" }
}
Say ''
$fine = @($left | Where-Object { $_.Fine })
$skipped = @($left | Where-Object { -not $_.Fine })
foreach ($p in $fine) { Say "LEFT $($p.Rel): $($p.Why)" }

# Then everything that needs a look, together.
Say ''
foreach ($l in $failures) { Say $l }
foreach ($p in $skipped) { Say "SKIPPED $($p.Rel): $($p.Why)" }
$odd = @(foreach ($p in $moved) { foreach ($l in $p.Odd) { "CHECK $($p.Rel): $l" } })
foreach ($l in $odd) { Say $l }
foreach ($l in $links) { Say "LINK $($l.Rel): it leads somewhere else, so it wasn't followed or backed up" }

Say ''
Say 'SUMMARY'
Say "$($plans.Count + $passed) notes in the vault:"
$kinds = @(foreach ($k in 'Trees', 'Shoots', 'Leaves', 'References', 'Seeds') {
    $n = @($moved | Where-Object { $_.Kind -ceq $k }).Count
    if ($n) { "$k $n" }
  }) -join ', '
Say "  $($moved.Count) $(if ($Apply) { 'changed' } else { 'would change' })$(if ($kinds) { " ($kinds)" })"
Say "  $($failures.Count) failed"
Say "  $($skipped.Count) skipped, so still to move"
Say "  $($fine.Count) left alone, with nothing to do"
foreach ($g in $fine | Group-Object Why -CaseSensitive | Sort-Object @{ Expression = 'Count'; Descending = $true }, Name) { Say "      $($g.Count): $($g.Name)" }
Say "  $passed not looked at, in folders the script passes over"
Say "$($odd.Count) values to check"
Say "$($links.Count) links not followed"

$look = $skipped.Count + $odd.Count + $links.Count
$with = if ($look) { ", WITH $look THING$(if ($look -ne 1) { 'S' }) TO LOOK AT" } else { '' }
$where = if ($look) { ' See the SKIPPED, CHECK and LINK lines above the summary.' } else { '' }
if ($failures.Count) { Say "RESULT: DIDN'T FULLY WORK. $($failures.Count) note$(if ($failures.Count -ne 1) { 's' }) failed. See the FAILED lines above the summary.$where" }
elseif (-not $changes.Count -and $look) { Say "RESULT: NOTHING CHANGED$with.$where" }
elseif (-not $changes.Count) { Say 'RESULT: NOTHING TO DO. No notes are waiting to move.' }
elseif ($Apply) { Say "RESULT: WORKED$with. Every changed note was read back and is right.$where" }
else { Say "RESULT: READY$with. Nothing was changed. Run again with -Apply to change the notes.$where" }
Write-Output "Log: $Log"
if ($failures.Count) { exit 1 }
