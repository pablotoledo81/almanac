package AlmanacAdoption;
# Almanac 2.2: the shared code behind adopt-2.2.sh, merge-2.2.sh and check-2.2.sh (SPEC.md §17).
# almanac-adoption.ps1 is the PowerShell twin: the two follow the same rules, line for line where
# they can, and must print the same reports and write the same files.
#
# Files are handled as bytes (UTF-8 on disk). JSON is read and written by the small reader and
# writer below, not a library, so that both shells write the same bytes: objects keep their key
# order, numbers keep their exact text, and output is indented like Obsidian's (2 spaces).

use strict;
use warnings;
use Encode ();
use Digest::SHA ();
use POSIX ();

our $BOM = "\xEF\xBB\xBF";
our $HEADER = '![[Header.base#Header|no-toolbar alm-header]]';
our @KIND_FOLDERS = qw(Seeds Trees Shoots Leaves Reference);
our @SNIPPETS_ON = qw(hide-templates hide-bases almanac-ledger almanac-icons-plants);
our @VIEWS = map { "Views/$_.md" } qw(Home Trees Shoots Leaves Dormant Shed);
our @TYPES = ([type => 'text'], [related => 'multitext'], [state => 'text'],
              [visit_due => 'date'], [created => 'date'], [done => 'date']);

# ===========================================================================
# Small helpers
# ===========================================================================
sub trim { my $s = shift; $s =~ s/^[ \t]+//; $s =~ s/[ \t]+\z//; return $s }
# Lower case for comparing names regardless of case (Unicode-aware, like .NET's ToLowerInvariant).
sub lci { my $s = shift; my $u = Encode::decode('UTF-8', $s, Encode::FB_DEFAULT); return Encode::encode('UTF-8', lc $u) }
sub base_of { my $p = shift; $p =~ s{.*/}{}; return $p }
sub dir_of { my $p = shift; return $p =~ m{^(.*)/[^/]*\z} ? $1 : '' }
sub stem { my $p = base_of(shift); $p =~ s/\.md\z//; return $p }
sub join_rel { my ($d, $n) = @_; return $d eq '' ? $n : "$d/$n" }
sub show_dir { my $d = shift; return $d eq '' ? '/' : "$d/" }
sub read_bytes { my $f = shift; open(my $fh, '<:raw', $f) or return undef; local $/; my $s = <$fh>; close $fh; return defined $s ? $s : '' }
sub write_bytes {
  my ($f, $s) = @_;
  my $d = dir_of($f); make_dirs($d) if $d ne '';
  open(my $fh, '>:raw', $f) or die "can't write $f: $!\n"; print $fh $s; close $fh or die "can't write $f: $!\n";
}
sub make_dirs { my $d = shift; return if $d eq '' || -d $d; make_dirs(dir_of($d)); mkdir $d or -d $d or die "can't make $d: $!\n" }
sub is_utf8 { my $s = shift; return eval { Encode::decode('UTF-8', $s, Encode::FB_CROAK | Encode::LEAVE_SRC); 1 } ? 1 : 0 }
sub today { return POSIX::strftime('%Y-%m-%d', localtime) }
sub stamp { return POSIX::strftime('%Y%m%d-%H%M%S', localtime) }
sub day_of { my $t = shift; return POSIX::strftime('%Y-%m-%d', localtime $t) }
sub sha1_file { my $f = shift; my $d = Digest::SHA->new(1); $d->addfile($f, 'b'); return $d->hexdigest }

# Entries of a folder, sorted, without . and .. (undef if it can't be read).
sub entries { my $d = shift; opendir(my $dh, $d) or return undef; my @e = sort grep { $_ ne '.' && $_ ne '..' } readdir $dh; closedir $dh; return \@e }

# Does a folder exist with exactly this name, letter case included? (Mac and Windows ignore case.)
sub dir_exact {
  my ($root, $rel) = @_;
  my $cur = $root;
  for my $seg (split m{/}, $rel) {
    my $e = entries($cur) or return 0;
    return 0 unless grep { $_ eq $seg } @$e;
    $cur .= "/$seg";
    return 0 unless -d $cur && !-l $cur;
  }
  return 1;
}

# ===========================================================================
# Walking a vault
# ===========================================================================
# Notes are .md files outside hidden folders (Obsidian ignores those: .obsidian, .trash, .git ...)
# and outside the Almanac's own top-level Templates/, Bases/ and Views/. Other files are "files".
# Symbolic links are skipped. Returns (notes, files, folders), relative paths, sorted.
sub walk {
  my ($root) = @_;
  my (@notes, @files, @dirs);
  my @stack = ('');
  while (@stack) {
    my $rel = shift @stack;
    my $abs = $rel eq '' ? $root : "$root/$rel";
    my $e = entries($abs) or next;
    for my $n (@$e) {
      next if $n =~ /^\./;
      next if $rel eq '' && ($n eq 'Templates' || $n eq 'Bases' || $n eq 'Views');
      my $r = join_rel($rel, $n);
      next if -l "$abs/$n";
      if (-d _) { push @dirs, $r; push @stack, $r }
      elsif (-f _) { if ($n =~ /\.md\z/) { push @notes, $r } else { push @files, $r } }
    }
  }
  return ([sort @notes], [sort @files], [sort @dirs]);
}

# Every file in a folder, hidden ones included (for hashes and restore compares).
sub all_files {
  my ($root) = @_;
  my @out; my @stack = ('');
  while (@stack) {
    my $rel = shift @stack;
    my $abs = $rel eq '' ? $root : "$root/$rel";
    my $e = entries($abs) or next;
    for my $n (@$e) {
      my $r = join_rel($rel, $n);
      next if -l "$abs/$n";
      if (-d _) { push @stack, $r } elsif (-f _) { push @out, $r }
    }
  }
  return [sort @out];
}

# ===========================================================================
# JSON: an order-keeping reader and an Obsidian-style writer
# ===========================================================================
# Objects: AlmanacAdoption::Obj { k => [keys in order], m => {key => value} }.
# Numbers: AlmanacAdoption::Num (their exact text). true/false: AlmanacAdoption::Bool. null: undef.
sub jobj { return bless { k => [], m => {} }, 'AlmanacAdoption::Obj' }
sub jnum { my $t = shift; return bless \$t, 'AlmanacAdoption::Num' }
sub jbool { my $b = shift() ? 1 : 0; return bless \$b, 'AlmanacAdoption::Bool' }
sub isobj { return ref($_[0]) eq 'AlmanacAdoption::Obj' }
sub oget { return $_[0]{m}{$_[1]} }
sub ohas { return exists $_[0]{m}{$_[1]} }
sub okeys { return @{ $_[0]{k} } }
sub oset { my ($o, $k, $v) = @_; push @{ $o->{k} }, $k unless exists $o->{m}{$k}; $o->{m}{$k} = $v }
sub odel { my ($o, $k) = @_; return unless exists $o->{m}{$k}; delete $o->{m}{$k}; $o->{k} = [grep { $_ ne $k } @{ $o->{k} }] }

sub json_read {
  my ($text) = @_;
  local $_ = $text;
  s/^\Q$BOM\E//;
  pos($_) = 0;
  my $v = _jv();
  /\G[ \t\r\n]*/gc;
  die "bad json\n" unless (pos($_) // 0) == length($_);
  return $v;
}
sub _jv {
  /\G[ \t\r\n]*/gc;
  if (/\G\{/gc) {
    my $o = jobj();
    /\G[ \t\r\n]*/gc;
    return $o if /\G\}/gc;
    while (1) {
      /\G[ \t\r\n]*/gc;
      my $k = _js(); die "bad json\n" unless defined $k;
      /\G[ \t\r\n]*:/gc or die "bad json\n";
      oset($o, $k, _jv());
      /\G[ \t\r\n]*/gc;
      next if /\G,/gc;
      last if /\G\}/gc;
      die "bad json\n";
    }
    return $o;
  }
  if (/\G\[/gc) {
    my @a;
    /\G[ \t\r\n]*/gc;
    return \@a if /\G\]/gc;
    while (1) {
      push @a, _jv();
      /\G[ \t\r\n]*/gc;
      next if /\G,/gc;
      last if /\G\]/gc;
      die "bad json\n";
    }
    return \@a;
  }
  my $s = _js();
  return $s if defined $s;
  return jnum($1) if /\G(-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][-+]?[0-9]+)?)/gc;
  return jbool(1) if /\Gtrue/gc;
  return jbool(0) if /\Gfalse/gc;
  return undef if /\Gnull/gc;
  die "bad json\n";
}
my %ESC = ('"' => '"', '\\' => '\\', '/' => '/', b => "\b", f => "\f", n => "\n", r => "\r", t => "\t");
sub _js {
  return undef unless /\G"/gc;
  my $out = '';
  while (1) {
    if (/\G([^"\\\x00-\x1f]+)/gc) { $out .= $1 }
    elsif (/\G"/gc) { return $out }
    elsif (/\G\\(["\\\/bfnrt])/gc) { $out .= $ESC{$1} }
    elsif (/\G\\u([0-9a-fA-F]{4})/gc) {
      my $c = hex $1;
      if ($c >= 0xD800 && $c < 0xDC00 && /\G\\u([dD][c-fC-F][0-9a-fA-F]{2})/gc) { $c = 0x10000 + (($c - 0xD800) << 10) + (hex($1) - 0xDC00) }
      $out .= Encode::encode('UTF-8', chr $c);
    }
    else { die "bad json\n" }
  }
}

sub json_str {
  my $s = shift;
  $s =~ s/\\/\\\\/g; $s =~ s/"/\\"/g;
  $s =~ s/\x08/\\b/g; $s =~ s/\f/\\f/g; $s =~ s/\n/\\n/g; $s =~ s/\r/\\r/g; $s =~ s/\t/\\t/g;
  $s =~ s/([\x00-\x1f])/sprintf('\\u%04x', ord $1)/ge;
  return "\"$s\"";
}
# json_write(value, indent): indent undef = compact (for logs), else JSON.stringify(v, null, 2) style.
sub json_write {
  my ($v, $pretty, $lvl) = @_;
  $lvl ||= 0;
  return 'null' unless defined $v;
  my $r = ref $v;
  return ${$v} if $r eq 'AlmanacAdoption::Num';
  return ${$v} ? 'true' : 'false' if $r eq 'AlmanacAdoption::Bool';
  my $pad = $pretty ? '  ' x ($lvl + 1) : '';
  my $end = $pretty ? "\n" . ('  ' x $lvl) : '';
  my $sep = $pretty ? ",\n" : ',';
  if ($r eq 'AlmanacAdoption::Obj') {
    my @k = okeys($v);
    return '{}' unless @k;
    my $colon = $pretty ? ': ' : ':';
    return '{' . ($pretty ? "\n" : '') . join($sep, map { $pad . json_str($_) . $colon . json_write(oget($v, $_), $pretty, $lvl + 1) } @k) . $end . '}';
  }
  if ($r eq 'ARRAY') {
    return '[]' unless @$v;
    return '[' . ($pretty ? "\n" : '') . join($sep, map { $pad . json_write($_, $pretty, $lvl + 1) } @$v) . $end . ']';
  }
  return json_str($v);
}
sub jcompact { my $v = shift; return json_write($v, 0) }
sub jsame { return jcompact($_[0]) eq jcompact($_[1]) }
sub jcopy { return json_read(jcompact($_[0])) }

# ===========================================================================
# Notes: line endings, byte-order mark, front matter
# ===========================================================================
sub split_note {
  my ($bytes) = @_;
  my $n = { bom => 0, eol => "\n", endnl => 0, fe => -1 };
  $n->{bom} = 1 if $bytes =~ s/^\Q$BOM\E//;
  $n->{eol} = "\r\n" if $bytes =~ /\r\n/;
  $n->{endnl} = 1 if $bytes =~ /\n\z/;
  my @lines = split /\n/, $bytes, -1;
  pop @lines if $n->{endnl};
  s/\r\z// for @lines;
  $n->{lines} = \@lines;
  if (@lines && $lines[0] eq '---') {
    for my $i (1 .. $#lines) { if ($lines[$i] eq '---') { $n->{fe} = $i; last } }
  }
  return $n;
}
sub unquote { my $s = trim(shift); $s = $1 if $s =~ /^"(.*)"\z/ || $s =~ /^'(.*)'\z/; return $s }

# Front matter entries: [{ key, val (rest of the key line, trimmed), lines => [...] }], plus any
# lines before the first key.
sub fm_entries {
  my ($n) = @_;
  my (@e, @pre);
  return (\@e, \@pre) if $n->{fe} < 0;
  for my $i (1 .. $n->{fe} - 1) {
    my $l = $n->{lines}[$i];
    if ($l =~ /^([A-Za-z_][A-Za-z0-9_-]*):(.*)\z/) { push @e, { key => $1, val => trim($2), lines => [$l] } }
    elsif (@e) { push @{ $e[-1]{lines} }, $l }
    else { push @pre, $l }
  }
  return (\@e, \@pre);
}
sub fm_find { my ($e, $k) = @_; for (@$e) { return $_ if $_->{key} eq $k } return undef }
# The items of a property: inline list [a, b], a block list (- a), or one value.
sub fm_items {
  my ($en) = @_;
  return () unless $en;
  my $v = $en->{val};
  if ($v =~ /^\[(.*)\]\z/) { return grep { $_ ne '' } map { unquote($_) } split /,/, $1 }
  return (unquote($v)) if $v ne '';
  my @out;
  for my $l (@{ $en->{lines} }[1 .. $#{ $en->{lines} }]) { if ($l =~ /^\s*-\s*(.*)\z/) { my $x = unquote($1); push @out, $x if $x ne '' } }
  return @out;
}
sub fm_value { my ($e, $k) = @_; my @i = fm_items(fm_find($e, $k)); return @i ? $i[0] : '' }

# Wiki links in text: [[target#heading|alias]], with or without ! in front.
our $LINK = qr/(!?)\[\[([^\[\]|#\r\n]*)((?:#[^\[\]|\r\n]*)?)((?:\|[^\[\]\r\n]*)?)\]\]/;

# ===========================================================================
# Reports and logs: sections of tab-separated rows (SPEC.md §17.1)
# ===========================================================================
sub new_report { return { order => [], s => {}, head => {} } }
sub sec { my ($r, $name, @head) = @_; push @{ $r->{order} }, $name; $r->{s}{$name} = []; $r->{head}{$name} = join("\t", @head) }
sub row { my ($r, $name, @cells) = @_; push @{ $r->{s}{$name} }, join("\t", map { (defined $_ && $_ ne '') ? $_ : '-' } @cells) }
sub render {
  my ($r, $title) = @_;
  my $out = "# $title\n";
  for my $name (@{ $r->{order} }) {
    $out .= "\n## $name\n" . $r->{head}{$name} . "\n";
    $out .= "$_\n" for @{ $r->{s}{$name} };
  }
  return $out;
}
# read_log(file): { section => [ [cells], ... ] } (header rows dropped).
sub read_log {
  my ($f) = @_;
  my $t = read_bytes($f);
  return undef unless defined $t;
  my (%s, $cur, $head);
  for my $l (split /\r?\n/, $t) {
    if ($l =~ /^## (.+)\z/) { $cur = $1; $s{$cur} = []; $head = 1; next }
    next unless defined $cur && $l ne '';
    if ($head) { $head = 0; next }
    push @{ $s{$cur} }, [map { $_ eq '-' ? '' : $_ } split /\t/, $l, -1];
  }
  return \%s;
}

# The repo version the scripts run from: a tag or commit, where git can tell.
sub repo_version {
  my ($repo) = @_;
  my $v = '';
  if (open(my $fh, '-|', 'git', '-C', $repo, 'describe', '--tags', '--always', '--dirty')) {
    local $/; $v = <$fh> // ''; close $fh;
  }
  $v =~ s/\s+\z//;
  return $v eq '' ? 'unknown' : $v;
}

# A file's creation and last-modified times (epoch seconds; creation 0 if unknown).
sub file_times {
  my ($f) = @_;
  my $m = (stat $f)[9];
  my $b = 0;
  my @cmd = $^O eq 'darwin' ? ('stat', '-f', '%B', $f) : ('stat', '-c', '%W', $f);
  if (open(my $fh, '-|', @cmd)) { local $/; my $o = <$fh> // ''; close $fh; $b = $1 if $o =~ /^\s*(\d+)/ }
  return ($b, $m);
}
sub set_mtime { my ($f, $m) = @_; utime((stat $f)[8], $m, $f) }

# Copy a whole folder, keeping modified times. Dies on failure.
sub copy_tree {
  my ($from, $to) = @_;
  die "$to already exists\n" if -e $to;
  my @stack = ('');
  mkdir $to or die "can't make $to: $!\n";
  while (@stack) {
    my $rel = shift @stack;
    my $src = $rel eq '' ? $from : "$from/$rel";
    my $dst = $rel eq '' ? $to : "$to/$rel";
    my $e = entries($src) or die "can't read $src\n";
    for my $n (@$e) {
      my $s = "$src/$n"; my $d = "$dst/$n";
      if (-l $s) { symlink(readlink($s), $d) or die "can't copy $s\n" }
      elsif (-d _) { mkdir $d or die "can't make $d: $!\n"; push @stack, join_rel($rel, $n) }
      elsif (-f _) { my $b = read_bytes($s); die "can't read $s\n" unless defined $b; write_bytes($d, $b); set_mtime($d, (stat $s)[9]) }
    }
  }
}

sub logs_dir { my $v = shift; return "$v-almanac-logs" }
# Earlier applies of a tool in the logs folder, outside rolled-back/ (relative paths).
sub earlier_applies {
  my ($v, $tool) = @_;
  my $root = logs_dir($v);
  my @found; my @stack = ('');
  while (@stack) {
    my $rel = shift @stack;
    my $e = entries($rel eq '' ? $root : "$root/$rel") or next;
    for my $n (@$e) {
      my $r = join_rel($rel, $n);
      if (-d "$root/$r") { push @stack, $r unless $rel eq '' && $n eq 'rolled-back' }
      elsif ($n =~ /^\Q$tool\E-apply-.*\.log\z/) { push @found, $r }
    }
  }
  return @found;
}

1;
