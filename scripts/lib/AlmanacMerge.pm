package AlmanacMerge;
# merge-2.2 (SPEC.md §17.4), called by merge-2.2.sh. The PowerShell twin is merge-2.2.ps1.
# Copies every note of a source 2.2 vault into an adopted vault. Never moves, never overwrites.

use strict;
use warnings;
use AlmanacAdoption qw();

my %FOLDER = (tree => 'Trees', shoot => 'Shoots', leaf => 'Leaves', reference => 'Reference');
sub stop { my ($p, $why) = @_; push @{ $p->{stops} }, $why }
sub kind_word { my $t = shift; return $t eq '' ? 'a Seed' : "a $t" }

# Is the vault on 2.2? Every Templates, Bases and Views file of the checkout is there, byte for byte.
sub not_on_22 {
  my ($V, $NEW) = @_;
  for my $top (qw(Templates Bases Views)) {
    for my $f (@{ AlmanacAdoption::all_files("$NEW/$top") }) {
      next if AlmanacAdoption::base_of($f) eq '.gitkeep';
      my $p = "$top/$f";
      return "$p is missing" unless -f "$V/$p";
      return "$p differs from the Almanac's" if AlmanacAdoption::sha1_file("$V/$p") ne AlmanacAdoption::sha1_file("$NEW/$p");
    }
  }
  return '';
}

sub plan {
  my (%o) = @_;
  my ($V, $S, $NEW, $today) = @o{qw(vault source new today)};
  my $p = { stops => [], warnings => [], notes => [], links => [], pairs => [], embeds => [], wrote => [], today => $today, vault => $V, source => $S };
  stop($p, "the source has no .obsidian folder: $S doesn't look like a vault") unless -d "$S/.obsidian";
  if (!-d "$V/.obsidian") { stop($p, "no .obsidian folder: $V doesn't look like a vault"); return $p }
  my $why = not_on_22($V, $NEW);
  stop($p, "the vault isn't on 2.2: $why (adopt it first, or migrate it)") if $why ne '';
  my ($tnotes) = AlmanacAdoption::walk($V);
  for my $r (@$tnotes) { stop($p, "already merged: $r is a run record") if AlmanacAdoption::base_of($r) =~ /^Merged - .*\.md\z/ }
  for my $l (AlmanacAdoption::earlier_applies($V, 'merge')) {
    stop($p, "already merged: the log $l in " . AlmanacAdoption::base_of(AlmanacAdoption::logs_dir($V)) . "/ is an earlier apply (after a restore, move it into rolled-back/)");
  }
  return $p unless -d "$S/.obsidian";
  my ($snotes) = AlmanacAdoption::walk($S);
  $p->{target_before} = scalar @$tnotes;
  my %taken;   # lower-cased name => where it is
  $taken{ AlmanacAdoption::lci(AlmanacAdoption::stem($_)) } //= $_ for @$tnotes;
  my %tkind;
  my %occupied = map { (AlmanacAdoption::lci($_) => 1) } @$tnotes;
  my $srcname = AlmanacAdoption::base_of($S);

  my (@copies, %rename);
  for my $rel (@$snotes) {
    my $text = AlmanacAdoption::read_bytes("$S/$rel");
    stop($p, "$rel in the source isn't UTF-8 text: save it as UTF-8 first") unless AlmanacAdoption::is_utf8($text);
    my ($e) = AlmanacAdoption::fm_entries(AlmanacAdoption::split_note($text));
    my $type = AlmanacAdoption::fm_value($e, 'type'); my $state = AlmanacAdoption::fm_value($e, 'state');
    my $name = AlmanacAdoption::stem($rel);
    my $folder = $FOLDER{$type} // 'Seeds';
    my $c = { old => $rel, name => $name, newname => $name, type => $type, state => $state, text => $text, renamed => 0 };
    my $l = AlmanacAdoption::lci($name);
    if (exists $taken{$l}) {
      my $mn = "$name (merged)";
      if (exists $taken{ AlmanacAdoption::lci($mn) }) { stop($p, "$mn is already a note ($taken{AlmanacAdoption::lci($mn)}): the merge may have run before") }
      my $seed = "Merge clash - $name";
      if (exists $taken{ AlmanacAdoption::lci($seed) }) { stop($p, "$seed is already a note ($taken{AlmanacAdoption::lci($seed)}): the merge may have run before") }
      $c->{newname} = $mn; $c->{renamed} = 1;
      $rename{$l} = $mn;
      push @{ $p->{pairs} }, { name => $name, there => $taken{$l}, merged => "$folder/$mn.md", seed => "Seeds/$seed.md",
                               there_kind => $tkind{ $taken{$l} }, merged_kind => $type };
      $taken{ AlmanacAdoption::lci($seed) } = "Seeds/$seed.md";
    }
    $c->{new} = "$folder/$c->{newname}.md";
    if ($occupied{ AlmanacAdoption::lci($c->{new}) }) { stop($p, "$c->{new} is already a note: the merge may have run before") }
    $occupied{ AlmanacAdoption::lci($c->{new}) } = 1;
    $taken{ AlmanacAdoption::lci($c->{newname}) } = $c->{new};
    $tkind{ $c->{new} } = $type;
    push @copies, $c;
  }
  # Kinds of the vault's own notes in pairs (read only when needed).
  for my $pr (@{ $p->{pairs} }) {
    next if defined $pr->{there_kind};
    my ($e) = AlmanacAdoption::fm_entries(AlmanacAdoption::split_note(AlmanacAdoption::read_bytes("$V/$pr->{there}") // ''));
    $pr->{there_kind} = AlmanacAdoption::fm_value($e, 'type');
    $pr->{there_mine} = 1;
  }

  # Everything an embed can point at in the vault after the merge.
  my %have;
  for my $f (grep { !m{(^|/)\.} } @{ AlmanacAdoption::all_files($V) }) { $have{ AlmanacAdoption::lci($f) } = 1; $have{ AlmanacAdoption::lci(AlmanacAdoption::base_of($f)) } = 1 }
  for my $c (@copies) {
    my $t = $c->{text};
    $t =~ s{$AlmanacAdoption::LINK}{
      my ($bang, $tgt, $head, $alias) = ($1, $2, $3, $4);
      my $whole = "$bang\[\[$tgt$head$alias\]\]";
      my $bare = $tgt; my $ext = ($bare =~ s/\.md\z//) ? '.md' : '';
      my $lt = AlmanacAdoption::lci($bare);
      my $res = $whole;
      if ($tgt !~ m{/} && exists $rename{$lt}) {
        $res = "$bang\[\[$rename{$lt}$ext$head$alias\]\]";
        push @{ $p->{links} }, [$c->{new}, $whole, $res];
      } elsif ($tgt =~ m{/} && exists $rename{ AlmanacAdoption::lci(AlmanacAdoption::base_of($bare)) }) {
        push @{ $p->{warnings} }, ['folder path', "$c->{new}: $whole points at a renamed note; not rewritten"];
      }
      if ($bang ne '' && AlmanacAdoption::base_of($tgt) =~ /\.([^.]+)\z/ && $1 ne 'md') {
        my $lf = AlmanacAdoption::lci($tgt);
        push @{ $p->{embeds} }, [$c->{new}, $whole] unless $have{$lf} || $have{ AlmanacAdoption::lci(AlmanacAdoption::base_of($tgt)) };
      }
      $res;
    }ge;
    $c->{out} = $t;
  }
  $p->{copies} = \@copies;
  for my $pr (@{ $p->{pairs} }) {
    my $there_from = $pr->{there_mine} ? 'was already in this vault' : "also came from $srcname";
    my $t = "Two notes now share the name $pr->{name}.\n\n"
          . "- [[$pr->{name}]] $there_from: " . kind_word($pr->{there_kind}) . ".\n"
          . "- [[$pr->{name} (merged)]] came from $srcname: " . kind_word($pr->{merged_kind}) . ".\n\n"
          . "To do: join the two on a Visit. Move across what's worth keeping, point links at the one you keep, then Prune or delete the spare. Then delete this note.\n";
    push @{ $p->{wrote} }, [$pr->{seed}, 'seed', $t];
  }
  return $p;
}

sub add_record {
  my ($p, $o) = @_;
  my $n = scalar @{ $p->{copies} || [] };
  my $in = ($p->{target_before} || 0) + $n;
  my $out = $in + @{ $p->{pairs} } + 1;
  my $t = "Notes from another vault were merged into this one on $p->{today}.\n\n"
        . "- Script: merge-2.2, from the Almanac repo at version $o->{version}\n"
        . "- Source vault: " . AlmanacAdoption::base_of($p->{source}) . "\n"
        . "- Notes in: $in ($p->{target_before} here, $n from the source)\n- Notes out: $out\n"
        . "- Log: $o->{logname}, in the folder " . AlmanacAdoption::base_of(AlmanacAdoption::logs_dir($o->{logvault})) . " next to this vault\n\n"
        . "Keep this note: it stops merge-2.2 running on this vault a second time.\n";
  push @{ $p->{wrote} }, ["Seeds/Merged - $p->{today}.md", 'seed', $t];
}

sub report {
  my ($p, $o) = @_;
  my $r = AlmanacAdoption::new_report();
  AlmanacAdoption::sec($r, 'run', 'key', 'value');
  AlmanacAdoption::row($r, 'run', @$_) for (['tool', 'merge-2.2'], ['mode', $o->{apply} ? 'apply' : 'dry run'],
    ['where', $o->{rehearsal} ? 'rehearsal copy' : 'in place'], ['vault', $p->{vault}], ['source', $p->{source}],
    ['changed', $o->{target}], ['backup', $o->{backup}], ['version', $o->{version}], ['date', $p->{today}], ['log', $o->{log}]);
  AlmanacAdoption::sec($r, 'stops', 'reason');
  AlmanacAdoption::row($r, 'stops', $_) for @{ $p->{stops} };
  if (@{ $p->{stops} }) {
    AlmanacAdoption::sec($r, 'result', 'message');
    AlmanacAdoption::row($r, 'result', 'Stopped before changing anything. Fix the vault by hand, then run the tool again.');
    return $r;
  }
  AlmanacAdoption::sec($r, 'warnings', 'kind', 'detail');
  AlmanacAdoption::row($r, 'warnings', @$_) for @{ $p->{warnings} };
  AlmanacAdoption::sec($r, 'notes', qw(old new kind state renamed));
  AlmanacAdoption::row($r, 'notes', $_->{old}, $_->{new}, $_->{type} eq '' ? 'seed' : $_->{type}, $_->{state}, $_->{renamed} ? 'yes' : 'no') for @{ $p->{copies} };
  AlmanacAdoption::sec($r, 'links', qw(note old new));
  AlmanacAdoption::row($r, 'links', @$_) for @{ $p->{links} };
  AlmanacAdoption::sec($r, 'pairs', 'name', 'vault note', 'merged note', 'seed');
  AlmanacAdoption::row($r, 'pairs', @$_{qw(name there merged seed)}) for @{ $p->{pairs} };
  AlmanacAdoption::sec($r, 'embeds', qw(note embed));
  AlmanacAdoption::row($r, 'embeds', @$_) for @{ $p->{embeds} };
  AlmanacAdoption::sec($r, 'wrote', qw(note kind));
  AlmanacAdoption::row($r, 'wrote', $_->[0], $_->[1]) for @{ $p->{wrote} };
  my $n = scalar @{ $p->{copies} };
  my $in = $p->{target_before} + $n;
  my %after = map { ($_ => 1) } @{ (AlmanacAdoption::walk($p->{vault}))[0] };
  $after{ $_->{new} } = 1 for @{ $p->{copies} };
  $after{ $_->[0] } = 1 for @{ $p->{wrote} };
  my $outn = $o->{apply} ? scalar @{ (AlmanacAdoption::walk($o->{target}))[0] } : scalar keys %after;
  AlmanacAdoption::sec($r, 'counts', qw(count value));
  AlmanacAdoption::row($r, 'counts', @$_) for (['vault notes before', $p->{target_before}], ['source notes', $n],
    ['pairs', scalar @{ $p->{pairs} }], ['run record', 1], ['notes in', $in], ['notes out', $outn],
    ['counts match', $outn == $in + @{ $p->{pairs} } + 1 ? 'yes' : 'no']);
  AlmanacAdoption::sec($r, 'result', 'message');
  AlmanacAdoption::row($r, 'result', $o->{apply} ? 'Merged. Next: check-2.2 with this log, then the quick look (SPEC.md §17.6).'
                                                 : 'Dry run: nothing was changed. Read the report; run again with --apply (or -Apply) to carry it out.');
  return $r;
}

sub apply {
  my ($p, $W) = @_;
  my @errors;
  for my $c (@{ $p->{copies} }) {
    eval {
      my $dst = "$W/$c->{new}";
      die "$c->{new} exists\n" if -e $dst;
      AlmanacAdoption::write_bytes($dst, $c->{out});
      AlmanacAdoption::set_mtime($dst, (stat "$p->{source}/$c->{old}")[9]);
      1;
    } or push @errors, "copy $c->{old}: " . ($@ =~ s/\s+\z//r);
  }
  for my $w (@{ $p->{wrote} }) {
    eval { die "$w->[0] exists\n" if -e "$W/$w->[0]"; AlmanacAdoption::write_bytes("$W/$w->[0]", $w->[2]); 1 } or push @errors, "write $w->[0]: " . ($@ =~ s/\s+\z//r);
  }
  return \@errors;
}

sub main {
  my ($script_dir, @args) = @_;
  my ($vault, $source, $apply, $rehearsal) = ('', '', 0, 0);
  while (@args) {
    my $a = shift @args;
    if ($a eq '--apply') { $apply = 1 } elsif ($a eq '--rehearsal') { $rehearsal = 1 } elsif ($a eq '--source') { $source = shift(@args) // '' }
    elsif ($a =~ /^-/) { print STDERR "Unknown option: $a (only --source, --rehearsal and --apply are allowed)\n"; return 1 }
    elsif ($vault eq '') { $vault = $a } else { print STDERR "Give one vault folder, and the source with --source.\n"; return 1 }
  }
  if ($vault eq '' || !-d $vault || $source eq '' || !-d $source) { print STDERR "Usage: merge-2.2.sh \"/path/to/adopted vault\" --source \"/path/to/source vault\" [--rehearsal] [--apply]\n"; return 1 }
  require Cwd;
  my $NEW = Cwd::abs_path("$script_dir/../vault");
  if (!-f "$NEW/Templates/Tree.md") { print STDERR "Stopping: can't find the Almanac's files in $NEW. Run this from the repo's scripts folder.\n"; return 1 }
  $vault = Cwd::abs_path($vault); $source = Cwd::abs_path($source);
  if ($vault eq $source) { print STDERR "Stopping: the source and the vault are the same folder.\n"; return 1 }
  my $today = AlmanacAdoption::today(); my $ts = AlmanacAdoption::stamp();
  my $o = { version => AlmanacAdoption::repo_version(Cwd::abs_path("$script_dir/..")), apply => 0, rehearsal => $rehearsal, target => '', backup => '' };
  my $p = plan(vault => $vault, source => $source, new => $NEW, today => $today);
  my $copy = $rehearsal ? "$vault-rehearsal-$today" : '';
  if ($rehearsal && -f "$vault/.obsidian/core-plugins.json") {
    my $j = eval { AlmanacAdoption::json_read(AlmanacAdoption::read_bytes("$vault/.obsidian/core-plugins.json")) };
    stop($p, "can't read .obsidian/core-plugins.json, so a rehearsal couldn't turn Sync off in the copy") unless ref $j eq 'ARRAY' || AlmanacAdoption::isobj($j);
  }
  stop($p, "$copy already exists: merge into it in place, or delete it") if $rehearsal && -e $copy;

  if (!$apply || @{ $p->{stops} }) {
    $o->{target} = $rehearsal ? $copy : $vault;
    $o->{logname} = "merge-dryrun-$ts.log"; $o->{logvault} = $vault;
    $o->{log} = AlmanacAdoption::logs_dir($vault) . "/$o->{logname}";
    add_record($p, $o) unless @{ $p->{stops} };
    my $text = AlmanacAdoption::render(report($p, $o), 'merge-2.2 ' . ($apply ? 'apply (stopped)' : 'dry run'));
    print $text;
    eval { AlmanacAdoption::write_bytes($o->{log}, $text) } or print STDERR "Couldn't write the log $o->{log}: $@";
    return @{ $p->{stops} } ? 2 : 0;
  }
  my $W = $vault;
  if ($rehearsal) {
    print "Copying the vault to $copy (the rehearsal works only on the copy).\n";
    eval { AlmanacAdoption::copy_tree($vault, $copy); 1 } or do { print STDERR "Copy failed: $@Nothing in the vault was changed.\n"; return 3 };
    my $cp = "$copy/.obsidian/core-plugins.json";
    my $j = -f $cp ? eval { AlmanacAdoption::json_read(AlmanacAdoption::read_bytes($cp)) } : undef;
    if (ref $j eq 'ARRAY') { AlmanacAdoption::write_bytes($cp, AlmanacAdoption::json_write([grep { ref $_ || $_ ne 'sync' } @$j], 1)) }
    elsif ($j && AlmanacAdoption::isobj($j)) { AlmanacAdoption::oset($j, 'sync', AlmanacAdoption::jbool(0)); AlmanacAdoption::write_bytes($cp, AlmanacAdoption::json_write($j, 1)) }
    $W = $copy;
  } else {
    print "This merges $source into $vault IN PLACE, after a full backup of the vault next to it.\nObsidian must be closed, and any folder sync paused.\nType y to go ahead: ";
    my $ans = <STDIN>; $ans = '' unless defined $ans; $ans =~ s/\s+\z//;
    if ($ans ne 'y' && $ans ne 'Y') { print "Stopped. Nothing was changed.\n"; return 1 }
    my $bk = "$vault-backup-merge-$ts";
    if (-e $bk) { print STDERR "Stopping: $bk already exists.\n"; return 1 }
    print "Backing up the vault to $bk\n";
    eval { AlmanacAdoption::copy_tree($vault, $bk); 1 } or do { print STDERR "Backup failed: $@Nothing in the vault was changed.\n"; return 3 };
    $o->{backup} = $bk;
  }
  $o->{apply} = 1; $o->{target} = $W; $o->{logvault} = $W;
  $o->{logname} = "merge-apply-$ts.log";
  $o->{log} = AlmanacAdoption::logs_dir($W) . "/$o->{logname}";
  add_record($p, $o);
  my $errors = apply($p, $W);
  my $r = report($p, $o);
  if (@$errors) {
    AlmanacAdoption::sec($r, 'errors', 'error');
    AlmanacAdoption::row($r, 'errors', $_) for @$errors;
    AlmanacAdoption::row($r, 'result', 'Something failed part-way. Restore from the backup (SPEC.md §17.6); never fix by hand.');
  }
  my $text = AlmanacAdoption::render($r, 'merge-2.2 apply');
  print $text;
  eval { AlmanacAdoption::write_bytes($o->{log}, $text) } or print STDERR "Couldn't write the log $o->{log}: $@";
  return @$errors ? 3 : 0;
}

1;
