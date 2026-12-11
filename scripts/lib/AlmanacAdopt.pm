package AlmanacAdopt;
# adopt-2.2 (SPEC.md §17.3), called by adopt-2.2.sh. The PowerShell twin is adopt-2.2.ps1.
#
# One plan does everything: the dry run reports it, and -Apply carries out exactly that plan.

use strict;
use warnings;
use AlmanacAdoption qw();

my $LEFTOVER = 'Files left over from adoption';

sub stop { my ($p, $why) = @_; push @{ $p->{stops} }, $why }
sub warn_ { my ($p, $kind, $detail) = @_; push @{ $p->{warnings} }, [$kind, $detail] }

# ---------------------------------------------------------------------------
# The rules file (§17.2)
# ---------------------------------------------------------------------------
sub read_rules {
  my ($p, $V) = @_;
  my $f = "$V/.almanac/adopt-rules.txt";
  my $text = AlmanacAdoption::read_bytes($f);
  if (!defined $text) { stop($p, 'no rules file: write .almanac/adopt-rules.txt (see SPEC.md §17.2)'); return undef }
  $text =~ s/^\Q$AlmanacAdoption::BOM\E//;
  my (@folders, @prefixes, %seen);
  my $n = 0;
  for my $raw (split /\n/, $text, -1) {
    $n++;
    my $t = AlmanacAdoption::trim($raw =~ s/\r\z//r);
    next if $t eq '' || $t =~ /^#/;
    if ($t !~ /^(seeds|reference|projects|done-shoots|tree-prefix)[ \t]+(.+)\z/) { stop($p, "rules line $n isn't a rule: $t"); next }
    my ($word, $val) = ($1, AlmanacAdoption::trim($2));
    if ($word eq 'tree-prefix') { push @prefixes, { n => $n, prefix => $val }; next }
    my $folder = $val;
    $folder =~ s{/+\z}{}; $folder =~ s{^/+}{};
    my @segs = split m{/}, $folder;
    if (grep { $_ eq '' || /^\./ } @segs or (@segs && ($segs[0] eq 'Templates' || $segs[0] eq 'Bases' || $segs[0] eq 'Views'))) {
      stop($p, "rules line $n: the folder $val can't be used (hidden, or one of the Almanac's own folders)"); next;
    }
    if ($folder ne '' && !AlmanacAdoption::dir_exact($V, $folder)) { stop($p, "rules line $n: the folder $folder doesn't exist"); next }
    my $root_seeds = ($folder eq '' && $word eq 'seeds');
    my $key = $root_seeds ? "\0seeds-root" : $folder;
    if (exists $seen{$key}) { stop($p, "rules line $n: " . AlmanacAdoption::show_dir($folder) . " already has a rule on line $seen{$key}"); next }
    $seen{$key} = $n;
    # Depth decides which rule is most specific; `seeds /` covers the root only, so it beats any other root rule.
    my $depth = $folder eq '' ? ($root_seeds ? 0.5 : 0) : scalar(@segs);
    push @folders, { n => $n, word => $word, folder => $folder, depth => $depth, root_only => $root_seeds };
  }
  return { folders => \@folders, prefixes => \@prefixes };
}

# The most specific folder rule covering a folder ('' = root), or undef.
sub rule_for {
  my ($rules, $dir) = @_;
  my $best;
  for my $r (@{ $rules->{folders} }) {
    my $f = $r->{folder};
    my $cov = $r->{root_only} ? $dir eq '' : ($f eq '' || $dir eq $f || index($dir, "$f/") == 0);
    next unless $cov;
    $best = $r if !$best || $r->{depth} > $best->{depth};
  }
  return $best;
}

# The longest tree-prefix a root note's name starts with (case ignored), or undef.
sub prefix_for {
  my ($rules, $name) = @_;
  my $best;
  my $ln = AlmanacAdoption::lci($name);
  for my $x (@{ $rules->{prefixes} }) {
    my $lp = AlmanacAdoption::lci($x->{prefix});
    next unless index($ln, $lp) == 0;
    $best = $x if !$best || length($x->{prefix}) > length($best->{prefix});
  }
  return $best;
}

# ---------------------------------------------------------------------------
# Settings (§17.3 step 2): each returns a list of [key, old, new] rows and changes the object.
# ---------------------------------------------------------------------------
sub setk {
  my ($o, $k, $v, $rows, $label) = @_;
  my $old = AlmanacAdoption::ohas($o, $k) ? AlmanacAdoption::oget($o, $k) : undef;
  my $had = AlmanacAdoption::ohas($o, $k);
  return if $had && AlmanacAdoption::jsame($old, $v);
  AlmanacAdoption::oset($o, $k, $v);
  push @$rows, [defined $label ? $label : $k, $had ? AlmanacAdoption::jcompact($old) : '(none)', AlmanacAdoption::jcompact($v)];
}

sub plan_settings {
  my ($p, $V, $NEW, $rehearsal, $moves) = @_;
  my %cur;
  for my $f (qw(app core-plugins templates hotkeys types bookmarks appearance)) {
    my $path = "$V/.obsidian/$f.json";
    next unless -e $path;
    my $t = AlmanacAdoption::read_bytes($path);
    my $v = eval { AlmanacAdoption::json_read($t) };
    if (!defined $t || $@ || (!AlmanacAdoption::isobj($v) && !($f eq 'core-plugins' && ref $v eq 'ARRAY'))) { stop($p, "can't read .obsidian/$f.json: it isn't valid JSON"); next }
    $cur{$f} = $v;
  }
  my $T = AlmanacAdoption::jbool(1); my $F = AlmanacAdoption::jbool(0);
  my @files;
  my $add = sub { my ($name, $obj, $rows) = @_; push @files, { file => "$name.json", obj => $obj, rows => $rows } if @$rows };

  # app.json
  { my $o = $cur{app} || AlmanacAdoption::jobj(); my @r;
    setk($o, 'newFileLocation', 'folder', \@r); setk($o, 'newFileFolderPath', 'Seeds', \@r);
    setk($o, 'attachmentFolderPath', './', \@r); setk($o, 'propertiesInDocument', 'hidden', \@r);
    setk($o, 'defaultViewMode', 'preview', \@r); setk($o, 'alwaysUpdateLinks', $T, \@r);
    $add->('app', $o, \@r) }

  # core-plugins.json: an object of id: true/false, or an older array of ids (kept an array).
  { my @r; my $o = $cur{'core-plugins'};
    if (ref $o eq 'ARRAY') {
      my @ids = map { ref $_ ? AlmanacAdoption::jcompact($_) : $_ } @$o;
      my $on = sub { my $id = shift; return if grep { $_ eq $id } @ids; push @ids, $id; push @r, [$id, '(none)', 'true'] };
      my $off = sub { my $id = shift; return unless grep { $_ eq $id } @ids; @ids = grep { $_ ne $id } @ids; push @r, [$id, 'true', '(none)'] };
      $off->('sync') if $rehearsal;
      $on->('templates'); $on->('bases'); $off->('daily-notes');
      $add->('core-plugins', [@ids], \@r);
    } else {
      if (!$o) {
        # No file: start from the Almanac's full list, as a fresh vault has it.
        $o = AlmanacAdoption::jobj();
        my $src = AlmanacAdoption::json_read(AlmanacAdoption::read_bytes("$NEW/.obsidian/core-plugins.json"));
        setk($o, $_, AlmanacAdoption::oget($src, $_), \@r) for AlmanacAdoption::okeys($src);
      }
      setk($o, 'sync', $F, \@r) if $rehearsal;
      setk($o, 'templates', $T, \@r); setk($o, 'bases', $T, \@r); setk($o, 'daily-notes', $F, \@r);
      $add->('core-plugins', $o, \@r);
    } }

  # templates.json
  { my $o = $cur{templates} || AlmanacAdoption::jobj(); my @r;
    my $fv = AlmanacAdoption::ohas($o, 'folder') ? AlmanacAdoption::oget($o, 'folder') : undef;
    if (defined $fv && (ref $fv || $fv ne '') && !(!ref $fv && $fv eq 'Templates')) {
      stop($p, 'templates.json puts templates in ' . (ref $fv ? AlmanacAdoption::jcompact($fv) : $fv) . '; the Almanac needs Templates (change it by hand, or move your templates)');
    }
    setk($o, 'folder', 'Templates', \@r); setk($o, 'dateFormat', 'YYYY-MM-DD', \@r);
    $add->('templates', $o, \@r) }

  # hotkeys.json: Mod+T inserts a template.
  { my $o = $cur{hotkeys} || AlmanacAdoption::jobj(); my @r;
    my $id = 'templates:insert-template';
    my $want = AlmanacAdoption::json_read('{"modifiers":["Mod"],"key":"T"}');
    my $list = AlmanacAdoption::ohas($o, $id) ? AlmanacAdoption::oget($o, $id) : undef;
    my $has = ref $list eq 'ARRAY' && grep { AlmanacAdoption::jsame($_, $want) } @$list;
    if (!$has) {
      my $new = [ (ref $list eq 'ARRAY' ? @$list : ()), $want ];
      setk($o, $id, $new, \@r);
    }
    $add->('hotkeys', $o, \@r) }

  # types.json: the Almanac's property types; a clash (same name ignoring case, other type) stops.
  { my $o = $cur{types} || AlmanacAdoption::jobj(); my @r;
    my $types = AlmanacAdoption::ohas($o, 'types') && AlmanacAdoption::isobj(AlmanacAdoption::oget($o, 'types')) ? AlmanacAdoption::oget($o, 'types') : undef;
    if (!$types) { $types = AlmanacAdoption::jobj(); }
    my $before = AlmanacAdoption::jcompact($types);
    for my $t (@AlmanacAdoption::TYPES) {
      my ($name, $type) = @$t;
      my ($hit) = grep { AlmanacAdoption::lci($_) eq $name } AlmanacAdoption::okeys($types);
      if (defined $hit) {
        my $have = AlmanacAdoption::oget($types, $hit);
        if (ref $have || $have ne $type) { stop($p, "types.json gives $hit the type " . (ref $have ? AlmanacAdoption::jcompact($have) : $have) . "; the Almanac needs $name as $type") }
        next;
      }
      AlmanacAdoption::oset($types, $name, $type);
      push @r, ["types/$name", '(none)', AlmanacAdoption::jcompact($type)];
    }
    AlmanacAdoption::oset($o, 'types', $types) if @r;
    $add->('types', $o, \@r) }

  # bookmarks.json: the six views pages first, then the existing bookmarks (paths of notes that move follow them).
  { my $o = $cur{bookmarks} || AlmanacAdoption::jobj(); my @r;
    my $old = AlmanacAdoption::ohas($o, 'items') && ref AlmanacAdoption::oget($o, 'items') eq 'ARRAY' ? AlmanacAdoption::oget($o, 'items') : undef;
    my @items = $old ? @{ AlmanacAdoption::jcopy($old) } : ();
    my $src = AlmanacAdoption::json_read(AlmanacAdoption::read_bytes("$NEW/.obsidian/bookmarks.json"));
    my %src = map { (AlmanacAdoption::oget($_, 'path') => $_) } @{ AlmanacAdoption::oget($src, 'items') };
    my $path_of = sub { my $i = shift; return (AlmanacAdoption::isobj($i) && AlmanacAdoption::ohas($i, 'type') && !ref(AlmanacAdoption::oget($i, 'type')) && AlmanacAdoption::oget($i, 'type') eq 'file' && AlmanacAdoption::ohas($i, 'path') && !ref(AlmanacAdoption::oget($i, 'path'))) ? AlmanacAdoption::oget($i, 'path') : undef };
    my $follow; $follow = sub {
      for my $i (@{ $_[0] }) {
        my $pth = $path_of->($i);
        if (defined $pth && exists $moves->{$pth}) { AlmanacAdoption::oset($i, 'path', $moves->{$pth}) }
        if (AlmanacAdoption::isobj($i) && ref(AlmanacAdoption::oget($i, 'items') // '') eq 'ARRAY') { $follow->(AlmanacAdoption::oget($i, 'items')) }
      }
    };
    $follow->(\@items);
    my @front;
    for my $v (@AlmanacAdoption::VIEWS) {
      my ($mine) = grep { my $x = $path_of->($_); defined $x && $x eq $v } @items;
      push @front, $mine || AlmanacAdoption::jcopy($src{$v});
    }
    my @rest = grep { my $x = $path_of->($_); !(defined $x && grep { $_ eq $x } @AlmanacAdoption::VIEWS) } @items;
    my $new = [@front, @rest];
    if (!$old || !AlmanacAdoption::jsame($old, $new)) {
      AlmanacAdoption::oset($o, 'items', $new);
      push @r, ['items', $old ? AlmanacAdoption::jcompact($old) : '(none)', AlmanacAdoption::jcompact($new)];
    }
    $add->('bookmarks', $o, \@r) }

  # appearance.json: the four snippets on, as a set; the theme and everything else left alone.
  { my $o = $cur{appearance} || AlmanacAdoption::jobj(); my @r;
    my $old = AlmanacAdoption::ohas($o, 'enabledCssSnippets') && ref AlmanacAdoption::oget($o, 'enabledCssSnippets') eq 'ARRAY' ? AlmanacAdoption::oget($o, 'enabledCssSnippets') : undef;
    my @on = $old ? @$old : ();
    for my $s (@AlmanacAdoption::SNIPPETS_ON) { push @on, $s unless grep { !ref $_ && $_ eq $s } @on }
    setk($o, 'enabledCssSnippets', [@on], \@r);
    $add->('appearance', $o, \@r) }

  return \@files;
}

# ---------------------------------------------------------------------------
# A note's new text (§17.3 step 4)
# ---------------------------------------------------------------------------
sub kind_lines {
  my ($fate) = @_;
  my $k = $fate->{kind};
  return ([type => ['type: tree']], [related => ['related:']], [state => ['state: Healthy']], [visit_due => ['visit_due:']],
          [created => ["created: $fate->{created}"]], [cssclasses => ['cssclasses:', '  - alm-tree']]) if $k eq 'tree';
  return ([type => ['type: shoot']], [related => ['related:']], [state => ["state: $fate->{state}"]], [visit_due => ['visit_due:']],
          [created => ["created: $fate->{created}"]], [done => [$fate->{done} ne '' ? "done: $fate->{done}" : 'done:']],
          [cssclasses => ['cssclasses:', '  - alm-shoot']]) if $k eq 'shoot';
  return ([type => ['type: reference']]) if $k eq 'reference';
  return ([related => ['related:', "  - \"[[$fate->{related}]]\""]]) if $k eq 'seed' && $fate->{related} ne '';
  return ();
}
my @SECTIONS = (
  tree => [['## Open leaves', '![[Leaves.base#On this Tree|no-toolbar]]'], ['## Shoots', '![[Shoots.base#On this Tree|no-toolbar]]'], ['## Related trees', '![[Trees.base#Related Trees|no-toolbar]]']],
  shoot => [['## Leaves', '![[Leaves.base#On this Shoot|no-toolbar]]'], ['## Related', '![[Related.base#Named here|no-toolbar]]']],
);
my %SECTIONS = @SECTIONS;

# Returns the new bytes (or undef if unchanged). $text has had its links rewritten already.
sub transform {
  my ($text, $fate) = @_;
  my @add = kind_lines($fate);
  return undef unless @add;
  my $n = AlmanacAdoption::split_note($text);
  my ($entries, $pre) = AlmanacAdoption::fm_entries($n);
  my @fm = ('---');
  my %used;
  for my $a (@add) {
    my ($k, $lines) = @$a;
    my $have = AlmanacAdoption::fm_find($entries, $k);
    if ($have && $k eq 'cssclasses') {
      my @cls = grep { $_ ne $lines->[1] =~ s/^  - //r } AlmanacAdoption::fm_items($have);
      push @fm, @$lines, map { "  - $_" } @cls; $used{$k} = 1; next;
    }
    if ($have && ($k eq 'created' || $k eq 'done' || $k eq 'visit_due' || ($k eq 'related' && $fate->{kind} ne 'seed'))) {
      push @fm, @{ $have->{lines} }; $used{$k} = 1; next;
    }
    $used{$k} = 1 if $have;
    push @fm, @$lines;
  }
  push @fm, @$pre;
  for my $e (@$entries) { push @fm, @{ $e->{lines} } unless $used{ $e->{key} } }
  push @fm, '---';
  my @lines = @{ $n->{lines} };
  my @body = $n->{fe} >= 0 ? @lines[$n->{fe} + 1 .. $#lines] : @lines;
  my $endnl = $n->{endnl} || !@body;
  if ($SECTIONS{ $fate->{kind} }) {
    if (@body && $body[0] ne '') { unshift @body, '' }
    unshift @body, $AlmanacAdoption::HEADER;
    for my $s (@{ $SECTIONS{ $fate->{kind} } }) {
      pop @body while @body && $body[-1] eq '';
      push @body, '' if @body;
      push @body, @$s;
    }
    $endnl = 1;
  }
  my $out = join($n->{eol}, @fm, @body) . ($endnl ? $n->{eol} : '');
  return ($n->{bom} ? $AlmanacAdoption::BOM : '') . $out;
}

# ---------------------------------------------------------------------------
# The plan
# ---------------------------------------------------------------------------
sub plan {
  my (%o) = @_;
  my $V = $o{vault}; my $NEW = $o{new}; my $today = $o{today};
  my $p = { stops => [], warnings => [], notes => [], links => [], settings => [], leftover => [], folders => [],
            wrote => [], install => [], counts => [], vault => $V, today => $today, rehearsal => $o{rehearsal} };

  if (!-d "$V/.obsidian") { stop($p, "no .obsidian folder: this doesn't look like a vault"); return $p }
  for my $n (@{ AlmanacAdoption::entries($V) || [] }) {
    stop($p, "a second config folder, $n: only .obsidian may exist (Obsidian lets each device rename it, and the tool can't tell which is live)")
      if $n ne '.obsidian' && $n =~ /^\.obsidian/ && -d "$V/$n";
  }
  my $rules = read_rules($p, $V);
  my ($notes, $files, $dirs) = AlmanacAdoption::walk($V);

  # Run record and earlier applies (§17.1).
  for my $r (@$notes) { stop($p, "already adopted: $r is a run record") if AlmanacAdoption::base_of($r) =~ /^Adopted - .*\.md\z/ }
  for my $l (AlmanacAdoption::earlier_applies($V, 'adopt')) {
    stop($p, "already adopted: the log $l in " . AlmanacAdoption::base_of(AlmanacAdoption::logs_dir($V)) . "/ is an earlier apply (after a restore, move it into rolled-back/)");
  }

  # Files the install writes (§17.3 step 2): Templates (with Layouts), Bases, Views, snippets.
  my @inst;
  for my $top ('Templates', 'Bases', 'Views', '.obsidian/snippets') {
    for my $f (@{ AlmanacAdoption::all_files("$NEW/$top") }) { push @inst, "$top/$f" unless AlmanacAdoption::base_of($f) eq '.gitkeep' }
  }
  for my $f (@inst) {
    if (-e "$V/$f") {
      if (-f "$V/$f" && AlmanacAdoption::sha1_file("$V/$f") eq AlmanacAdoption::sha1_file("$NEW/$f")) { push @{ $p->{install} }, [$f, 'already there'] }
      else { stop($p, "$f already exists with different content from the Almanac's") }
    } else { push @{ $p->{install} }, [$f, 'write'] }
  }
  return finish_settings($p, $V, $NEW, {}) unless $rules;

  # Kinds (§17.2, §17.3 step 3).
  my %taken;   # lower-cased note names anywhere in the vault
  $taken{ AlmanacAdoption::lci(AlmanacAdoption::stem($_)) } = $_ for @$notes;
  my (@fates, %shoots);
  for my $r (@{ $rules->{folders} }) {
    next unless $r->{word} eq 'projects';
    my $pf = $r->{folder};
    for my $d (@$dirs) {
      next unless AlmanacAdoption::dir_of($d) eq $pf;
      my $own = rule_for($rules, $d);
      next unless $own && $own == $r;
      my $name = AlmanacAdoption::base_of($d);
      my $l = AlmanacAdoption::lci($name);
      if (exists $taken{$l}) { stop($p, "the Shoot $name (from $d/) would clash with $taken{$l}"); next }
      if (exists $shoots{$l}) { stop($p, "two project folders would both make the Shoot $name: $shoots{$l}{from}/ and $d/"); next }
      $shoots{$l} = { name => $name, from => $d, path => "Shoots/$name.md" };
    }
  }
  for my $rel (@$notes) {
    my $dir = AlmanacAdoption::dir_of($rel); my $name = AlmanacAdoption::stem($rel);
    my $f = { now => $rel, after => $rel, kind => 'none', state => '', related => '', created => '', done => '', flags => [], name => $name, base => $name };
    my $px = $dir eq '' ? prefix_for($rules, $name) : undef;
    my $r = rule_for($rules, $dir);
    if ($px) {
      $f->{kind} = 'tree'; $f->{state} = 'Healthy';
      $f->{name} = substr($name, length $px->{prefix});
      $f->{renamed} = 1;
    } elsif (!$r) {
      push @{ $f->{flags} }, 'left: no rule';
    } elsif ($r->{word} eq 'seeds') { $f->{kind} = 'seed' }
    elsif ($r->{word} eq 'reference') { $f->{kind} = 'reference' }
    elsif ($r->{word} eq 'done-shoots') { $f->{kind} = 'shoot'; $f->{state} = 'Done' }
    elsif ($dir eq $r->{folder}) { $f->{kind} = 'shoot'; $f->{state} = 'Active' }
    else {
      my $restp = $r->{folder} eq '' ? $dir : substr($dir, length($r->{folder}) + 1);
      $f->{kind} = 'seed'; $f->{related} = (split m{/}, $restp)[0];
    }
    push @fates, $f;
  }

  # Properties a plain note shouldn't have yet (the run would make it an Odd note).
  for my $f (@fates) {
    next if $f->{kind} eq 'none';
    my $t = AlmanacAdoption::read_bytes("$V/$f->{now}");
    $f->{text} = $t;
    my $n = AlmanacAdoption::split_note($t);
    my ($e) = AlmanacAdoption::fm_entries($n);
    $f->{entries} = $e;
    my $ty = AlmanacAdoption::fm_value($e, 'type');
    stop($p, "$f->{now} already has type: $ty; adoption is for plain notes (remove it by hand, or move the note out of the rules)") if $ty ne '';
    my $st = AlmanacAdoption::fm_value($e, 'state');
    stop($p, "$f->{now} already has state: $st") if $st ne '' && $f->{kind} ne 'seed';
    my @rel = AlmanacAdoption::fm_items(AlmanacAdoption::fm_find($e, 'related'));
    stop($p, "$f->{now} already has related: it would need the Shoot $f->{related}") if @rel && $f->{related} ne '';
  }

  # Dates (§17.3 step 4).
  for my $f (@fates) {
    next unless $f->{kind} eq 'tree' || $f->{kind} eq 'shoot';
    my ($b, $m) = AlmanacAdoption::file_times("$V/$f->{now}");
    if (!$b) { $f->{created} = AlmanacAdoption::day_of($m); push @{ $f->{flags} }, 'no creation date: used modified date' }
    elsif ($b > $m) { $f->{created} = AlmanacAdoption::day_of($m); push @{ $f->{flags} }, 'created after modified: used modified date' }
    else { $f->{created} = AlmanacAdoption::day_of($b) }
    $f->{done} = AlmanacAdoption::day_of($m) if $f->{state} eq 'Done';
    for my $k (qw(created done visit_due)) {
      if (AlmanacAdoption::fm_find($f->{entries}, $k) && ($k ne 'done' || $f->{kind} eq 'shoot')) {
        push @{ $f->{flags} }, "kept own $k";
        $f->{$k} = AlmanacAdoption::fm_value($f->{entries}, $k) if $k ne 'visit_due';
      }
    }
    warn_($p, 'date', "$f->{now}: created " . ($b ? 'after' : 'unknown, so') . " modified; uses $f->{created}") if grep { /used modified date/ } @{ $f->{flags} };
  }

  # Tree names (§17.3 step 5): a name already taken keeps the full original name.
  my %newname;
  $newname{$_} = 1 for keys %shoots;
  for my $f (grep { $_->{kind} eq 'tree' } @fates) {
    my $l = AlmanacAdoption::lci($f->{name});
    if ($f->{name} eq '' || exists $taken{$l} || exists $newname{$l}) {
      warn_($p, 'clash', "$f->{now} keeps its full name: " . ($f->{name} eq '' ? 'nothing follows the prefix' : "$f->{name} is taken"));
      push @{ $f->{flags} }, 'prefix name taken: kept full name';
      $f->{name} = $f->{base}; $f->{renamed} = 0;
    }
    $newname{ AlmanacAdoption::lci($f->{name}) } = 1;
  }

  # Filing (§17.3 step 5). Every file already in the vault holds its name, so nothing is ever overwritten.
  my %occupied;
  $occupied{ AlmanacAdoption::lci($_) } = 1 for @$notes, @$files;
  $occupied{ AlmanacAdoption::lci($_->{path}) } = 1 for values %shoots;
  my %FOLDER = (tree => 'Trees', shoot => 'Shoots', reference => 'Reference', seed => 'Seeds');
  for my $f (@fates) {
    next if $f->{kind} eq 'none';
    my $target = "$FOLDER{$f->{kind}}/$f->{name}.md";
    next if $target eq $f->{now};
    if ($occupied{ AlmanacAdoption::lci($target) }) {
      warn_($p, 'clash', "$f->{now} stays where it is: $target is taken");
      push @{ $f->{flags} }, "left: name taken in $FOLDER{$f->{kind}}/";
      $f->{name} = $f->{base}; $f->{renamed} = 0;
      next;
    }
    $occupied{ AlmanacAdoption::lci($target) } = 1;
    $f->{after} = $target;
  }
  for my $w ("Seeds/$LEFTOVER.md") { stop($p, "$w is already a note: rename it first") if grep { $_ eq $w } @$notes }

  # Links to renamed notes (§17.3 step 5): rewritten in every note; links with folder paths are warnings.
  my (%count, %rename, %moving);
  $count{ AlmanacAdoption::lci(AlmanacAdoption::stem($_)) }++ for @$notes;
  for my $f (@fates) {
    $moving{ AlmanacAdoption::lci($f->{now} =~ s/\.md\z//r) } = $f if $f->{after} ne $f->{now};
    next unless $f->{renamed} && $f->{after} ne $f->{now};
    my $l = AlmanacAdoption::lci($f->{base});
    if ($count{$l} > 1) { warn_($p, 'clash', "links to $f->{base} aren't rewritten: more than one note has that name"); next }
    $rename{$l} = $f->{name};
  }
  for my $f (@fates) {
    my $t = exists $f->{text} ? $f->{text} : AlmanacAdoption::read_bytes("$V/$f->{now}");
    $f->{text} = $t;
    my $changed = 0;
    $t =~ s{$AlmanacAdoption::LINK}{
      my ($bang, $tgt, $head, $alias) = ($1, $2, $3, $4);
      my $whole = "$bang\[\[$tgt$head$alias\]\]";
      my $bare = $tgt; my $ext = ($bare =~ s/\.md\z//) ? '.md' : '';
      my $lt = AlmanacAdoption::lci($bare);
      if ($tgt =~ m{/}) {
        if (my $m = $moving{$lt}) { warn_($p, 'folder path', "$f->{now}: $whole points at $m->{now}, which moves to $m->{after}; not rewritten") }
        $whole;
      } elsif (exists $rename{$lt}) {
        my $new = "$bang\[\[$rename{$lt}$ext$head$alias\]\]";
        push @{ $p->{links} }, [$f->{now}, $whole, $new]; $changed = 1; $new;
      } else { $whole }
    }ge;
    $f->{linked} = $t if $changed;
  }

  # New text for every note that changes.
  for my $f (@fates) {
    my $src = defined $f->{linked} ? $f->{linked} : $f->{text};
    my $new = $f->{kind} eq 'none' ? undef : transform($src, $f);
    $new = $f->{linked} if !defined $new && defined $f->{linked};
    $f->{new} = $new;
    stop($p, "$f->{now} isn't UTF-8 text: save it as UTF-8 first (the tool would have to change it)") if defined $new && !AlmanacAdoption::is_utf8($f->{text});
  }

  # Files left over (§17.3 step 6): non-note files in folders a rule covers.
  for my $file (@$files) { push @{ $p->{leftover} }, $file if rule_for($rules, AlmanacAdoption::dir_of($file)) }
  for my $file (@{ $p->{leftover} }) { warn_($p, 'file name', "$file can't be linked by name: rename it by hand") if AlmanacAdoption::base_of($file) =~ /[\[\]|#^]/ }

  # Folders left empty (§17.3 step 5): only folders that notes moved out of, and only if nothing else is left.
  my %out = map { ($_->{now} => 1) } grep { $_->{after} ne $_->{now} } @fates;
  my %into = map { (AlmanacAdoption::dir_of($_->{after}) => 1) } @fates;
  my %keep = map { ($_ => 1) } @AlmanacAdoption::KIND_FOLDERS;
  my %empty;
  for my $d (sort { ($b =~ tr{/}{}) <=> ($a =~ tr{/}{}) || $b cmp $a } @$dirs) {
    next if $keep{$d} || $into{$d};
    my $e = AlmanacAdoption::entries("$V/$d") or next;
    my ($moved, $other) = (0, 0);
    for my $x (@$e) {
      my $r = "$d/$x";
      if ($x eq '.DS_Store') { next }
      elsif ($out{$r}) { $moved = 1 }
      elsif (-d "$V/$r" && !-l "$V/$r" && $empty{$r}) { $moved = 1 }
      else { $other = 1 }
    }
    $empty{$d} = 1 if $moved && !$other;
  }
  push @{ $p->{folders} }, "$_/" for sort keys %empty;

  # Notes the tool writes.
  for my $s (sort { $a->{name} cmp $b->{name} } values %shoots) {
    my $fate = { kind => 'shoot', state => 'Active', created => $today, done => '', related => '' };
    push @{ $p->{wrote} }, [$s->{path}, 'shoot', transform('', $fate)];
  }
  $p->{fates} = \@fates;
  $p->{shoots} = [values %shoots];
  return finish_settings($p, $V, $NEW, { map { ($_->{now} => $_->{after}) } grep { $_->{after} ne $_->{now} } @fates });
}

sub finish_settings {
  my ($p, $V, $NEW, $moves) = @_;
  $p->{setfiles} = plan_settings($p, $V, $NEW, $p->{rehearsal}, $moves);
  for my $sf (@{ $p->{setfiles} }) { push @{ $p->{settings} }, [$sf->{file}, @$_] for @{ $sf->{rows} } }
  return $p;
}

# The leftover-files Seed and the run record, once the log's name is known.
sub tool_seeds {
  my ($p, $o) = @_;
  if (@{ $p->{leftover} }) {
    my $t = "Files that adoption left where they were. For each one: move it elsewhere, delete it, or keep it next to the note that uses it. When the list is done, delete this note.\n\n";
    $t .= "- [[$_]]\n" for @{ $p->{leftover} };
    push @{ $p->{wrote} }, ["Seeds/$LEFTOVER.md", 'seed', $t];
  }
  my $fates = $p->{fates} || [];
  my $in = scalar @$fates;
  my $out = $in + @{ $p->{wrote} } + 1;
  my $t = "This vault was adopted onto the Almanac on $p->{today}.\n\n"
        . "- Script: adopt-2.2, from the Almanac repo at version $o->{version}\n"
        . "- Notes in: $in\n- Notes out: $out\n"
        . "- Log: $o->{logname}, in the folder " . AlmanacAdoption::base_of(AlmanacAdoption::logs_dir($o->{vault})) . " next to this vault\n\n"
        . "Keep this note: it stops adoption running on this vault a second time.\n";
  push @{ $p->{wrote} }, ["Seeds/Adopted - $p->{today}.md", 'seed', $t];
}

# ---------------------------------------------------------------------------
# The report (§17.3: the dry run's report, in order)
# ---------------------------------------------------------------------------
sub report {
  my ($p, $o) = @_;
  my $r = AlmanacAdoption::new_report();
  AlmanacAdoption::sec($r, 'run', 'key', 'value');
  AlmanacAdoption::row($r, 'run', 'tool', 'adopt-2.2');
  AlmanacAdoption::row($r, 'run', 'mode', $o->{apply} ? 'apply' : 'dry run');
  AlmanacAdoption::row($r, 'run', 'where', $p->{rehearsal} ? 'rehearsal copy' : 'in place');
  AlmanacAdoption::row($r, 'run', 'vault', $o->{vault});
  AlmanacAdoption::row($r, 'run', 'changed', $o->{target});
  AlmanacAdoption::row($r, 'run', 'backup', $o->{backup});
  AlmanacAdoption::row($r, 'run', 'version', $o->{version});
  AlmanacAdoption::row($r, 'run', 'date', $p->{today});
  AlmanacAdoption::row($r, 'run', 'log', $o->{log});
  AlmanacAdoption::sec($r, 'stops', 'reason');
  AlmanacAdoption::row($r, 'stops', $_) for @{ $p->{stops} };
  if (@{ $p->{stops} }) {
    AlmanacAdoption::sec($r, 'result', 'message');
    AlmanacAdoption::row($r, 'result', 'Stopped before changing anything. Fix the vault by hand, then run the tool again.');
    return $r;
  }
  AlmanacAdoption::sec($r, 'warnings', 'kind', 'detail');
  my @order = ('no rule', 'date', 'clash', 'folder path', 'file name');
  my %no;
  for my $f (@{ $p->{fates} }) { $no{ AlmanacAdoption::show_dir(AlmanacAdoption::dir_of($f->{now})) } = 1 if $f->{kind} eq 'none' }
  AlmanacAdoption::row($r, 'warnings', 'no rule', $_) for sort keys %no;
  for my $k (@order[1 .. $#order]) { AlmanacAdoption::row($r, 'warnings', @$_) for grep { $_->[0] eq $k } @{ $p->{warnings} } }
  AlmanacAdoption::sec($r, 'notes', qw(now after kind state related created done flags));
  for my $f (@{ $p->{fates} }) {
    AlmanacAdoption::row($r, 'notes', $f->{now}, $f->{after}, $f->{kind}, $f->{state}, $f->{related} ne '' ? "[[$f->{related}]]" : '',
      $f->{created}, $f->{done}, join('; ', @{ $f->{flags} }));
  }
  AlmanacAdoption::sec($r, 'links', qw(note old new));
  AlmanacAdoption::row($r, 'links', @$_) for @{ $p->{links} };
  AlmanacAdoption::sec($r, 'settings', qw(file key old new));
  AlmanacAdoption::row($r, 'settings', @$_) for @{ $p->{settings} };
  AlmanacAdoption::sec($r, 'leftover', 'file');
  AlmanacAdoption::row($r, 'leftover', $_) for @{ $p->{leftover} };
  AlmanacAdoption::sec($r, 'folders', 'removed');
  AlmanacAdoption::row($r, 'folders', $_) for @{ $p->{folders} };
  AlmanacAdoption::sec($r, 'install', qw(file action));
  AlmanacAdoption::row($r, 'install', @$_) for @{ $p->{install} };
  AlmanacAdoption::sec($r, 'wrote', qw(note kind));
  AlmanacAdoption::row($r, 'wrote', $_->[0], $_->[1]) for @{ $p->{wrote} };
  my %k; $k{ $_->{kind} }++ for @{ $p->{fates} };
  my $in = scalar @{ $p->{fates} };
  my $nshoots = scalar @{ $p->{shoots} };
  my $nleft = (grep { $_->[0] eq "Seeds/$LEFTOVER.md" } @{ $p->{wrote} }) ? 1 : 0;
  my %after = map { ($_->{after} => 1) } @{ $p->{fates} };
  $after{ $_->[0] } = 1 for @{ $p->{wrote} };
  my $outn = scalar keys %after;
  AlmanacAdoption::sec($r, 'counts', qw(count value));
  AlmanacAdoption::row($r, 'counts', 'notes in', $in);
  AlmanacAdoption::row($r, 'counts', "${_}s", $k{$_} || 0) for qw(tree shoot reference seed);
  AlmanacAdoption::row($r, 'counts', 'left (no rule)', $k{none} || 0);
  AlmanacAdoption::row($r, 'counts', 'folder shoots', $nshoots);
  AlmanacAdoption::row($r, 'counts', 'leftover seed', $nleft);
  AlmanacAdoption::row($r, 'counts', 'run record', 1);
  AlmanacAdoption::row($r, 'counts', 'notes out', $outn);
  AlmanacAdoption::row($r, 'counts', 'counts match', $outn == $in + $nshoots + $nleft + 1 ? 'yes' : 'no');
  AlmanacAdoption::sec($r, 'result', 'message');
  if ($o->{apply}) { AlmanacAdoption::row($r, 'result', "Adopted. Next: check-2.2 with this log, then the quick look (SPEC.md §17.6).") }
  else { AlmanacAdoption::row($r, 'result', 'Dry run: nothing was changed. Read the report; run again with --apply (or -Apply) to carry it out.') }
  return $r;
}

# ---------------------------------------------------------------------------
# Applying the plan (§17.3 steps 2 to 7) to $W: the vault itself, or the rehearsal copy.
# ---------------------------------------------------------------------------
sub apply {
  my ($p, $W, $NEW) = @_;
  my @errors;
  my $try = sub { my ($what, $code) = @_; eval { $code->(); 1 } or push @errors, "$what: " . ($@ =~ s/\s+\z//r) };
  # Settings first: in a rehearsal this turns Sync off in the copy before anything else.
  for my $sf (sort { ($b->{file} eq 'core-plugins.json') <=> ($a->{file} eq 'core-plugins.json') } @{ $p->{setfiles} }) {
    $try->("settings $sf->{file}", sub { AlmanacAdoption::write_bytes("$W/.obsidian/$sf->{file}", AlmanacAdoption::json_write($sf->{obj}, 1)) });
  }
  for my $i (@{ $p->{install} }) {
    next unless $i->[1] eq 'write';
    $try->("install $i->[0]", sub { my $b = AlmanacAdoption::read_bytes("$NEW/$i->[0]"); AlmanacAdoption::write_bytes("$W/$i->[0]", $b) });
  }
  for my $d (@AlmanacAdoption::KIND_FOLDERS) { $try->("folder $d", sub { AlmanacAdoption::make_dirs("$W/$d") }) }
  for my $f (@{ $p->{fates} }) {
    my $src = "$W/$f->{now}";
    if (defined $f->{new}) {
      $try->("note $f->{now}", sub { my $m = (stat $src)[9]; AlmanacAdoption::write_bytes($src, $f->{new}); AlmanacAdoption::set_mtime($src, $m) });
    }
    if ($f->{after} ne $f->{now}) {
      $try->("move $f->{now}", sub {
        my $dst = "$W/$f->{after}";
        die "$f->{after} exists\n" if -e $dst;
        AlmanacAdoption::make_dirs(AlmanacAdoption::dir_of($dst));
        rename($src, $dst) or die "$!\n";
      });
    }
  }
  for my $w (@{ $p->{wrote} }) {
    $try->("write $w->[0]", sub { die "$w->[0] exists\n" if -e "$W/$w->[0]"; AlmanacAdoption::write_bytes("$W/$w->[0]", $w->[2]) });
  }
  for my $d (reverse @{ $p->{folders} }) {
    my $dir = "$W/$d"; $dir =~ s{/\z}{};
    $try->("folder $d", sub { unlink "$dir/.DS_Store" if -e "$dir/.DS_Store"; rmdir $dir or die "$!\n" });
  }
  return \@errors;
}

# ---------------------------------------------------------------------------
# The command line
# ---------------------------------------------------------------------------
sub main {
  my ($script_dir, @args) = @_;
  my ($vault, $apply, $rehearsal) = ('', 0, 0);
  for my $a (@args) {
    if ($a eq '--apply') { $apply = 1 } elsif ($a eq '--rehearsal') { $rehearsal = 1 }
    elsif ($a =~ /^-/) { print STDERR "Unknown option: $a (only --rehearsal and --apply are allowed)\n"; return 1 }
    elsif ($vault eq '') { $vault = $a } else { print STDERR "Give one vault folder.\n"; return 1 }
  }
  if ($vault eq '' || !-d $vault) { print STDERR "Usage: adopt-2.2.sh \"/path/to/vault\" [--rehearsal] [--apply]\n"; return 1 }
  my $NEW = "$script_dir/../vault";
  if (!-f "$NEW/Templates/Tree.md") { print STDERR "Stopping: can't find the Almanac's files in $NEW. Run this from the repo's scripts folder.\n"; return 1 }
  require Cwd;
  $vault = Cwd::abs_path($vault); $NEW = Cwd::abs_path($NEW);
  my $repo = Cwd::abs_path("$script_dir/..");
  my $today = AlmanacAdoption::today(); my $ts = AlmanacAdoption::stamp();
  my $o = { vault => $vault, version => AlmanacAdoption::repo_version($repo), apply => 0, target => '', backup => '' };

  my $p = plan(vault => $vault, new => $NEW, today => $today, rehearsal => $rehearsal);
  my $copy = $rehearsal ? "$vault-rehearsal-$today" : '';
  stop($p, "$copy already exists: delete it, or rehearse tomorrow") if $rehearsal && -e $copy;

  if (!$apply || @{ $p->{stops} }) {
    $o->{target} = $rehearsal ? $copy : $vault;
    $o->{logname} = "adopt-dryrun-$ts.log";
    $o->{log} = AlmanacAdoption::logs_dir($vault) . "/$o->{logname}";
    tool_seeds($p, $o) unless @{ $p->{stops} };
    my $text = AlmanacAdoption::render(report($p, $o), 'adopt-2.2 ' . ($apply ? 'apply (stopped)' : 'dry run'));
    print $text;
    eval { AlmanacAdoption::write_bytes($o->{log}, $text) } or print STDERR "Couldn't write the log $o->{log}: $@";
    return @{ $p->{stops} } ? 2 : 0;
  }

  my $W = $vault;
  if ($rehearsal) {
    print "Copying the vault to $copy (the rehearsal works only on the copy).\n";
    eval { AlmanacAdoption::copy_tree($vault, $copy); 1 } or do { print STDERR "Copy failed: $@Nothing in the vault was changed.\n"; return 3 };
    $W = $copy;
  } else {
    print "This adopts $vault IN PLACE, after a full backup next to it.\nObsidian must be closed, and any folder sync paused.\nType y to go ahead: ";
    my $ans = <STDIN>; $ans = '' unless defined $ans; $ans =~ s/\s+\z//;
    if ($ans ne 'y' && $ans ne 'Y') { print "Stopped. Nothing was changed.\n"; return 1 }
    my $bk = "$vault-backup-adopt-$ts";
    if (-e $bk) { print STDERR "Stopping: $bk already exists.\n"; return 1 }
    print "Backing up the vault to $bk\n";
    eval { AlmanacAdoption::copy_tree($vault, $bk); 1 } or do { print STDERR "Backup failed: $@Nothing in the vault was changed.\n"; return 3 };
    $o->{backup} = $bk;
  }
  $o->{apply} = 1; $o->{target} = $W;
  $o->{logname} = "adopt-apply-$ts.log";
  $o->{log} = AlmanacAdoption::logs_dir($W) . "/$o->{logname}";
  $o->{vault} = $W if $rehearsal;
  tool_seeds($p, $o);
  $o->{vault} = $vault;
  my $errors = apply($p, $W, $NEW);
  my $r = report($p, $o);
  if (@$errors) {
    AlmanacAdoption::sec($r, 'errors', 'error');
    AlmanacAdoption::row($r, 'errors', $_) for @$errors;
    AlmanacAdoption::row($r, 'result', 'Something failed part-way. Restore from the backup (SPEC.md §17.6); never fix by hand.');
  }
  my $text = AlmanacAdoption::render($r, 'adopt-2.2 apply');
  print $text;
  eval { AlmanacAdoption::write_bytes($o->{log}, $text) } or print STDERR "Couldn't write the log $o->{log}: $@";
  return @$errors ? 3 : 0;
}

1;
