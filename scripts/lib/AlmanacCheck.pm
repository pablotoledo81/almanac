package AlmanacCheck;
# check-2.2 (SPEC.md §17.5), called by check-2.2.sh. The PowerShell twin is check-2.2.ps1.
# Read-only: it never writes inside any vault. Its own log goes to "<vault>-almanac-logs/".

use strict;
use warnings;
use AlmanacAdoption qw();

my @NAMES = (
  [a => 'Nothing lost'], [b => 'Front matter reads'], [c => 'Kinds and states as planned'],
  [d => 'Odd notes would be empty'], [e => 'Filed by kind'], [f => 'Every related link resolves'],
  [g => "The tools' own Seeds link only to things that exist"], [h => 'The 2.2 install is intact'], [i => 'Settings hold'],
);
my %FOLDER = (tree => 'Trees', shoot => 'Shoots', leaf => 'Leaves', reference => 'Reference');

# ---------------------------------------------------------------------------
# Reading the vault
# ---------------------------------------------------------------------------
sub load {
  my ($V) = @_;
  my ($notes, $files) = AlmanacAdoption::walk($V);
  my %n;
  for my $r (@$notes) {
    my $t = AlmanacAdoption::read_bytes("$V/$r");
    my $s = AlmanacAdoption::split_note($t);
    my ($e) = AlmanacAdoption::fm_entries($s);
    $n{$r} = { text => $t, split => $s, entries => $e, type => AlmanacAdoption::fm_value($e, 'type'), state => AlmanacAdoption::fm_value($e, 'state') };
  }
  # Everything a link can point at: every file outside hidden folders, by path and by name.
  my (%path, %name);
  for my $f (grep { !m{(^|/)\.} } @{ AlmanacAdoption::all_files($V) }) {
    $path{ AlmanacAdoption::lci($f) } = 1;
    my $b = AlmanacAdoption::base_of($f);
    $name{ AlmanacAdoption::lci($b) } = 1;
    $name{ AlmanacAdoption::lci($1) } = 1 if $b =~ /^(.*)\.md\z/;
  }
  return { notes => $notes, n => \%n, path => \%path, name => \%name };
}
sub resolves {
  my ($vx, $target) = @_;
  my $l = AlmanacAdoption::lci($target);
  return $vx->{path}{$l} || $vx->{path}{"$l.md"} if $target =~ m{/};
  return $vx->{name}{$l};
}
sub link_targets { my $t = shift; my @x; while ($t =~ /$AlmanacAdoption::LINK/g) { push @x, $2 } return @x }

# The Odd notes rules, read from the checkout's vault/Bases/Odd.base (SPEC.md §8).
sub odd_rules {
  my ($NEW) = @_;
  my $t = AlmanacAdoption::read_bytes("$NEW/Bases/Odd.base") // '';
  my %f;
  for my $k (qw(known health work anyState)) {
    my ($line) = $t =~ /^\s*\Q$k\E:\s*'(.*)'\s*$/m;
    $f{$k} = [ defined $line ? ($line =~ /"([^"]+)"/g) : () ];
  }
  my %any = map { ($_ => 1) } @{ $f{health} }, @{ $f{work} }, @{ $f{anyState} };
  return { known => { map { ($_ => 1) } @{ $f{known} } }, health => { map { ($_ => 1) } @{ $f{health} } },
           work => { map { ($_ => 1) } @{ $f{work} } }, any => \%any };
}
sub odd_problem {
  my ($R, $x) = @_;
  my ($type, $state) = ($x->{type}, $x->{state});
  return 'Unknown type' unless $R->{known}{$type};
  if ($type eq 'reference') { return $state ne '' ? 'Reference with a state' : '' }
  return 'No state' if $state eq '';
  return 'Unknown state' unless $R->{any}{$state};
  return 'Tree in a work state' if $type eq 'tree' && $R->{work}{$state};
  return "Health state on a $type" if $type ne 'tree' && $R->{health}{$state};
  my @cls = AlmanacAdoption::fm_items(AlmanacAdoption::fm_find($x->{entries}, 'cssclasses'));
  return 'No look class: apply its template again' unless grep { $_ eq "alm-$type" } @cls;
  return '';
}

# Values a setting must hold: from the log's settings rows, or (without a log) the Almanac's own.
sub default_settings {
  return (
    ['app.json', 'newFileLocation', '"folder"'], ['app.json', 'newFileFolderPath', '"Seeds"'],
    ['app.json', 'propertiesInDocument', '"hidden"'], ['app.json', 'alwaysUpdateLinks', 'true'],
    ['core-plugins.json', 'templates', 'true'], ['core-plugins.json', 'bases', 'true'],
    ['templates.json', 'folder', '"Templates"'], ['templates.json', 'dateFormat', '"YYYY-MM-DD"'],
    map { ['types.json', "types/$_->[0]", "\"$_->[1]\""] } @AlmanacAdoption::TYPES,
  );
}
sub setting_holds {
  my ($V, $file, $key, $want) = @_;
  my $t = AlmanacAdoption::read_bytes("$V/.obsidian/$file");
  my $j = defined $t ? eval { AlmanacAdoption::json_read($t) } : undef;
  return "$file can't be read" unless defined $j;
  if (ref $j eq 'ARRAY') {
    my $on = grep { !ref $_ && $_ eq $key } @$j;
    return '' if ($want eq 'true' && $on) || ($want eq '(none)' && !$on);
    return "$file: $key is " . ($on ? 'on' : 'off');
  }
  my @path = split m{/}, $key, -1;
  @path = ($key) if $file ne 'types.json';
  my $cur = $j;
  for my $p (@path) {
    if (!AlmanacAdoption::isobj($cur) || !AlmanacAdoption::ohas($cur, $p)) { return $want eq '(none)' ? '' : "$file: $key is missing (should be $want)" }
    $cur = AlmanacAdoption::oget($cur, $p);
  }
  my $have = AlmanacAdoption::jcompact($cur);
  return '' if $have eq $want;
  return "$file: $key is $have (should be $want)";
}

# ---------------------------------------------------------------------------
# The checks
# ---------------------------------------------------------------------------
sub run_checks {
  my ($V, $NEW, $before, $logf, $out) = @_;
  my $vx = load($V);
  my $full = defined $before && defined $logf;
  my ($log, $tool, @rows, @wrote, %run);
  if ($full) {
    $log = AlmanacAdoption::read_log($logf);
    if (!$log || !$log->{notes}) { push @$out, "FAIL a: can't read the log $logf"; return 1 }
    %run = map { ($_->[0] => $_->[1]) } @{ $log->{run} || [] };
    $tool = $run{tool} // '';
    @rows = @{ $log->{notes} };
    @wrote = @{ $log->{wrote} || [] };
  }
  my $fails = 0;
  my %fail;
  my $F = sub { my ($c, $msg) = @_; push @{ $fail{$c} }, $msg };
  my @warn;

  if ($full) {
    # a. Nothing lost.
    my $bx = load($before);
    my %have = map { ($_ => 1) } @{ $vx->{notes} };
    my %want;
    if ($tool eq 'adopt-2.2') {
      my $nb = scalar @{ $bx->{notes} };
      $F->('a', "the before-vault has $nb notes, the log lists " . scalar(@rows)) if $nb != @rows;
    } else {
      for my $r (@{ $bx->{notes} }) {
        $want{$r} = 1;
        if (!$have{$r}) { $F->('a', "$r was in the vault before the merge and is gone") }
        elsif ($vx->{n}{$r}{text} ne $bx->{n}{$r}{text}) { $F->('a', "$r was changed: the merge never edits the vault's own notes") }
      }
      if (defined $run{source} && -d $run{source}) {
        my $sx = scalar @{ (AlmanacAdoption::walk($run{source}))[0] };
        $F->('a', "the source has $sx notes, the log lists " . scalar(@rows)) if $sx != @rows;
      }
    }
    for my $r (@rows) { $want{ $r->[1] } = 1; $F->('a', "$r->[1] is missing (it was $r->[0])") unless $have{ $r->[1] } }
    for my $w (@wrote) { $want{ $w->[0] } = 1; $F->('a', "$w->[0] is missing (the tool wrote it)") unless $have{ $w->[0] } }
    for my $r (@{ $vx->{notes} }) { $F->('a', "$r isn't in the log") unless $want{$r} }
  }

  # b. Front matter reads.
  for my $r (@{ $vx->{notes} }) {
    my $x = $vx->{n}{$r};
    if ($x->{text} =~ /^\Q$AlmanacAdoption::BOM$AlmanacAdoption::BOM\E/) { $F->('b', "$r starts with two byte-order marks"); next }
    my $s = $x->{split};
    next unless @{ $s->{lines} } && $s->{lines}[0] eq '---';
    if ($s->{fe} < 0) { $F->('b', "$r: the front matter never closes with ---"); next }
    my %seen;
    for my $i (1 .. $s->{fe} - 1) {
      my $l = $s->{lines}[$i];
      next if $l =~ /^\s*$/ || $l =~ /^\s*#/ || $l =~ /^[ \t]/ || $l =~ /^-(\s|\z)/;
      if ($l =~ /^([^\s#:][^:]*):(\s|\z)/) { $F->('b', "$r: the property $1 appears twice") if $seen{$1}++; next }
      $F->('b', "$r: front matter line " . ($i + 1) . " doesn't parse: $l");
    }
  }

  if ($full) {
    # c. Kinds and states as planned.
    for my $r (@rows) {
      my ($kind, $state) = ($r->[2], $r->[3]);
      next if $kind eq 'none' || !$vx->{n}{ $r->[1] };
      my $x = $vx->{n}{ $r->[1] };
      my $wt = $kind eq 'seed' ? '' : $kind;
      $F->('c', "$r->[1] has type " . ($x->{type} eq '' ? '(none)' : $x->{type}) . ", planned " . ($wt eq '' ? '(none)' : $wt)) if $x->{type} ne $wt;
      $F->('c', "$r->[1] has state " . ($x->{state} eq '' ? '(none)' : $x->{state}) . ", planned " . ($state eq '' ? '(none)' : $state)) if $x->{state} ne $state;
    }
  }

  # d. Odd notes would be empty.
  my $R = odd_rules($NEW);
  for my $r (@{ $vx->{notes} }) {
    my $x = $vx->{n}{$r};
    next if $x->{type} eq '';
    my $pr = odd_problem($R, $x);
    $F->('d', "$r: $pr") if $pr ne '';
  }

  if ($full) {
    # e. Filed by kind.
    my %left = map { ($_->[1] => 1) } grep { ($_->[7] // '') =~ /left:/ } @rows;
    my @check = $tool eq 'adopt-2.2' ? @{ $vx->{notes} } : ((map { $_->[1] } @rows), (map { $_->[0] } @wrote));
    for my $r (@check) {
      next if $left{$r} || !$vx->{n}{$r};
      my $t = $vx->{n}{$r}{type};
      my $want = $t eq '' ? 'Seeds' : $FOLDER{$t};
      next unless defined $want;
      $F->('e', "$r should be in $want/") if AlmanacAdoption::dir_of($r) ne $want;
    }
    for my $r (@rows) {
      my $fl = $r->[7] // '';
      push @warn, "left in place, no rule covered it: $r->[1]" if $fl =~ /left: no rule/;
      push @warn, "left in place by a name clash: $r->[1]" if $fl =~ /left: name taken/;
      push @warn, "(merged) pair: $r->[1]" if $tool eq 'merge-2.2' && ($r->[4] // '') eq 'yes';
    }
  }

  # f. Every related link resolves.
  for my $r (@{ $vx->{notes} }) {
    for my $item (AlmanacAdoption::fm_items(AlmanacAdoption::fm_find($vx->{n}{$r}{entries}, 'related'))) {
      for my $t (link_targets($item)) { $F->('f', "$r: related [[$t]] doesn't resolve") unless resolves($vx, $t) }
    }
  }

  if ($full) {
    # g. The tools' own Seeds link only to things that exist.
    for my $w (grep { $_->[1] eq 'seed' } @wrote) {
      my $x = $vx->{n}{ $w->[0] } or next;
      for my $t (link_targets($x->{text})) { $F->('g', "$w->[0]: [[$t]] doesn't exist") unless resolves($vx, $t) }
    }
  }

  # h. The 2.2 install is intact.
  for my $top (qw(Templates Bases Views)) {
    for my $f (@{ AlmanacAdoption::all_files("$NEW/$top") }) {
      next if AlmanacAdoption::base_of($f) eq '.gitkeep';
      my $p = "$top/$f";
      if (!-f "$V/$p") { $F->('h', "$p is missing") }
      elsif (AlmanacAdoption::sha1_file("$V/$p") ne AlmanacAdoption::sha1_file("$NEW/$p")) { $F->('h', "$p differs from the checkout's") }
    }
  }
  my $ap = eval { AlmanacAdoption::json_read(AlmanacAdoption::read_bytes("$V/.obsidian/appearance.json") // '') };
  my $on = ($ap && AlmanacAdoption::isobj($ap) && ref(AlmanacAdoption::oget($ap, 'enabledCssSnippets') // '') eq 'ARRAY') ? AlmanacAdoption::oget($ap, 'enabledCssSnippets') : [];
  for my $s (@AlmanacAdoption::SNIPPETS_ON) { $F->('h', "the snippet $s is off") unless grep { !ref $_ && $_ eq $s } @$on }
  my $bm = eval { AlmanacAdoption::json_read(AlmanacAdoption::read_bytes("$V/.obsidian/bookmarks.json") // '') };
  my $items = ($bm && AlmanacAdoption::isobj($bm) && ref(AlmanacAdoption::oget($bm, 'items') // '') eq 'ARRAY') ? AlmanacAdoption::oget($bm, 'items') : [];
  my $first = @$items && AlmanacAdoption::isobj($items->[0]) ? AlmanacAdoption::oget($items->[0], 'path') : undef;
  $F->('h', 'the bookmarks don\'t start with Home') unless defined $first && !ref $first && $first eq 'Views/Home.md';

  # i. Settings hold.
  my @set = $full && $tool eq 'adopt-2.2' ? map { [@$_[0, 1, 3]] } @{ $log->{settings} || [] } : default_settings();
  for my $s (@set) { my $why = setting_holds($V, @$s); $F->('i', $why) if $why ne '' }

  for my $nm (@NAMES) {
    my ($c, $title) = @$nm;
    my $needs = !$full && ($c eq 'a' || $c eq 'c' || $c eq 'e' || $c eq 'g');
    if ($needs) { push @$out, "-    $c. $title (needs --before and --log)"; next }
    my @f = @{ $fail{$c} || [] };
    push @$out, "FAIL $c: $_" for @f;
    push @$out, @f ? "FAIL $c. $title (" . scalar(@f) . ')' : "ok   $c. $title";
    $fails += @f;
  }
  push @$out, "WARN $_" for sort @warn;
  return $fails;
}

sub run_dry {
  my ($V, $which, $source, $script_dir, $out) = @_;
  my $before = { map { ($_ => AlmanacAdoption::sha1_file("$V/$_")) } @{ AlmanacAdoption::all_files($V) } };
  my $tool = $which eq 'adopt' ? 'adopt-2.2' : 'merge-2.2';
  my @cmd = ('bash', "$script_dir/$tool.sh", $V);
  push @cmd, '--source', $source if $which eq 'merge';
  my $text = '';
  if (open(my $fh, '-|', @cmd)) { local $/; $text = <$fh> // ''; close $fh }
  my $rc = $? >> 8;
  my $after = { map { ($_ => AlmanacAdoption::sha1_file("$V/$_")) } @{ AlmanacAdoption::all_files($V) } };
  my $fails = 0;
  my %all = (%$before, %$after);
  for my $f (sort keys %all) {
    my $why = !exists $after->{$f} ? 'was removed' : !exists $before->{$f} ? 'was added' : $before->{$f} ne $after->{$f} ? 'was changed' : '';
    if ($why ne '') { push @$out, "FAIL dry run: $f $why"; $fails++ }
  }
  my $record = $which eq 'adopt' ? 'Adopted - ' : 'Merged - ';
  my $applied = (grep { AlmanacAdoption::base_of($_) =~ /^\Q$record\E.*\.md\z/ } @{ (AlmanacAdoption::walk($V))[0] }) || AlmanacAdoption::earlier_applies($V, $which);
  my $word = $which eq 'adopt' ? 'already adopted' : 'already merged';
  if ($applied) {
    if ($rc == 2 && index($text, $word) >= 0) { push @$out, "ok   the rerun stops on the run record" }
    else { push @$out, "FAIL rerun: the $tool dry run doesn't stop on its run record"; $fails++ }
  } elsif ($rc != 0) {
    my @stops = grep { length } ($text =~ /## stops\nreason\n(.*?)\n\n/s ? split /\n/, $1 : ("$tool exited with $rc"));
    push @$out, "FAIL dry run: it stops: $_" for @stops;
    $fails += @stops || 1;
  } else { push @$out, "ok   the $tool dry run would go ahead" }
  push @$out, $fails ? "FAIL dry run ($fails)" : "ok   the dry run changed no file";
  return $fails;
}

sub run_restored {
  my ($V, $before, $out) = @_;
  my $a = AlmanacAdoption::all_files($V); my $b = AlmanacAdoption::all_files($before);
  my %a = map { ($_ => 1) } @$a; my %b = map { ($_ => 1) } @$b;
  my $fails = 0;
  for my $f (sort keys %{ { %a, %b } }) {
    my $why = !$a{$f} ? 'is missing' : !$b{$f} ? "isn't in the backup" : AlmanacAdoption::sha1_file("$V/$f") ne AlmanacAdoption::sha1_file("$before/$f") ? 'differs' : '';
    if ($why ne '') { push @$out, "FAIL restored: $f $why"; $fails++ }
  }
  push @$out, $fails ? "FAIL restored ($fails)" : 'ok   every file matches the backup byte for byte';
  return $fails;
}

sub main {
  my ($script_dir, @args) = @_;
  my ($V, $before, $log, $dry, $source, $restored) = ('', undef, undef, undef, undef, 0);
  while (@args) {
    my $a = shift @args;
    if ($a eq '--before') { $before = shift @args } elsif ($a eq '--log') { $log = shift @args }
    elsif ($a eq '--dry-run') { $dry = shift @args } elsif ($a eq '--source') { $source = shift @args }
    elsif ($a eq '--restored') { $restored = 1 }
    elsif ($a =~ /^-/) { print STDERR "Unknown option: $a\n"; return 2 }
    elsif ($V eq '') { $V = $a } else { print STDERR "Give one vault folder.\n"; return 2 }
  }
  my $usage = "Usage: check-2.2.sh \"/path/to/vault\" [--before <before-vault> --log <log>] | --dry-run adopt | --dry-run merge --source <vault> | --restored --before <backup>\n";
  if ($V eq '' || !-d $V) { print STDERR $usage; return 2 }
  if ((defined $before) != (defined $log) && !$restored) { print STDERR "Give --before and --log together.\n$usage"; return 2 }
  if (defined $dry && $dry ne 'adopt' && !($dry eq 'merge' && defined $source)) { print STDERR $usage; return 2 }
  if ($restored && !defined $before) { print STDERR $usage; return 2 }
  for my $x ($before, $log, $source) { if (defined $x && !-e $x) { print STDERR "No such file or folder: $x\n"; return 2 } }
  require Cwd;
  $V = Cwd::abs_path($V);
  $before = Cwd::abs_path($before) if defined $before;
  $source = Cwd::abs_path($source) if defined $source;
  my $NEW = Cwd::abs_path("$script_dir/../vault");
  my @out = ('# check-2.2', "vault: $V", 'before: ' . ($before // '-'), 'log: ' . ($log // '-'),
             'mode: ' . (defined $dry ? "dry run $dry" : $restored ? 'restored' : defined $log ? 'full' : 'basic'), '');
  my $fails;
  if (!-d "$V/.obsidian") { push @out, "FAIL vault: $V has no .obsidian folder"; $fails = 1 }
  elsif (defined $dry) { $fails = run_dry($V, $dry, $source, $script_dir, \@out) }
  elsif ($restored) { $fails = run_restored($V, $before, \@out) }
  else { $fails = run_checks($V, $NEW, $before, $log, \@out) }
  push @out, '', $fails ? "FAIL ($fails)" : 'PASS';
  my $text = join("\n", @out) . "\n";
  print $text;
  my $lf = AlmanacAdoption::logs_dir($V) . '/check-' . AlmanacAdoption::stamp() . '.log';
  eval { AlmanacAdoption::write_bytes($lf, $text) } or print STDERR "Couldn't write the log $lf: $@";
  return $fails ? 1 : 0;
}

1;
