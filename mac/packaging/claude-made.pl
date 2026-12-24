#!/usr/bin/perl
# What Claude made on this computer, for Gimbal's Cargo. Runs on a Mac and on Linux.
# It looks in Claude Code's own chats for the names of files that Claude wrote, and keeps the ones that still exist.
# It never prints what a file or a chat says, stays inside your home folder, never follows a link, and changes nothing.
#   perl claude-made.pl [app ids]        lists, in lines with tabs:
#     project  folder  files  bytes  last change  how to make it again  what the README calls it
#     file     path  bytes  last change  project or -
#     app      id  project
#   perl claude-made.pl --pack [--keys]  reads folders and files (one a line, from ~) and writes them as one tar.
#     Names of files that look like keys go to the error output as "left <path>", and only come along with --keys.
use strict; use warnings; use File::Find qw(find);
binmode STDOUT, ':raw'; binmode STDIN, ':raw';
my $home = $ENV{HOME} or exit 1;
$home =~ s{/+\z}{};

# What comes back by itself, or only means something on this computer.
my %junk = map { $_ => 1 } qw(node_modules .build DerivedData .venv venv __pycache__ .next .cache .gradle Pods .DS_Store .Trash);
# Keys and passwords never go along by accident.
sub secret { my $n = lc shift; return $n =~ /^\.env(\.|\z)|(credential|secret|token|password|passwd|cookie)s?([._-][^.]*)?(\.(json|txt|ya?ml|toml|ini|conf|cfg|db|sqlite|dat|env|bak))?\z|\.(pem|p12|pfx|key|keychain|keychain-db)\z|^id_(rsa|ed25519|ecdsa)|\.netrc/ ? 1 : 0 }

if (@ARGV && $ARGV[0] eq '--pack') {
  my @want;
  while (my $p = <STDIN>) { chomp $p; next if $p eq '' || $p =~ m{(^|/)\.\.(/|\z)} || $p =~ m{^/}; push @want, $p }
  chdir $home or exit 1;
  my $keys = @ARGV > 1 && $ARGV[1] eq '--keys';
  my $gnu = `tar --version 2>/dev/null` =~ /GNU/;
  open my $tar, '|-', 'tar', '-cf', '-', '--null', $gnu ? '--no-recursion' : '-n', '-T', '-' or exit 1;
  binmode $tar, ':raw';
  for my $p (@want) {
    next unless lstat $p; next if -l _;
    if (!-d _) { if (!$keys && secret((split m{/}, $p)[-1])) { print STDERR "left\t$p\n" } else { print $tar "$p\0" } next }
    find({ no_chdir => 1, follow => 0, wanted => sub {
      my $n = (split m{/}, $File::Find::name)[-1];
      if ($junk{$n}) { $File::Find::prune = 1; return }
      my @s = lstat $File::Find::name or return;
      # Only files: a folder about tokens or passwords can be a normal part of a project.
      if (!$keys && -f _ && secret($n)) { print STDERR "left\t$File::Find::name\n"; return }
      # Another disk that hangs in this folder is not part of it.
      if (-d _) { my @top = lstat $p; if ($s[0] != $top[0]) { $File::Find::prune = 1; return } }
      print $tar "$File::Find::name\0" if -f _ || -d _ || -l _;
    } }, $p);
  }
  close $tar; exit($? >> 8);
}

# ---- Names from the chats
my (%seen, %made);
sub plain { my $s = shift; $s =~ s/\\u([0-9a-fA-F]{4})/my $c = chr hex $1; utf8::encode($c); $c/ge; $s =~ s/\\n/\n/g; $s =~ s/\\t/\t/g; $s =~ s/\\(.)/$1/g; return $s }
sub note {
  my ($p, $how) = @_;
  $p =~ s{^(?:~|\$HOME|\$\{HOME\})(?=/|\z)}{$home}; $p =~ s{/+}{/}g; $p =~ s{/\.(?=/|\z)}{}g; $p =~ s{/\z}{};
  return if $p !~ m{^\Q$home\E/.} || $p =~ m{(^|/)\.\.(/|\z)} || $p =~ /[\$\*\?\{\}`<>|;&\t\n]/;
  $made{$p} = $how if !defined $made{$p} || $how > $made{$p};
}
for my $chat (glob("'$home/.claude/projects'/*/*.jsonl"), glob("'$home/.claude/projects'/*/*/subagents/*.jsonl")) {
  open my $in, '<:raw', $chat or next;
  while (my $line = <$in>) {
    next unless index($line, '"tool_use"') >= 0;
    while ($line =~ /"name":"(?:Write|Edit|MultiEdit|NotebookEdit)","input":\{.*?(?<!\\)"(?:file_path|notebook_path)":"((?:[^"\\]|\\.)*)"/g) { note(plain($1), 2) }
    next unless index($line, '"name":"Bash"') >= 0;
    my ($cwd) = $line =~ /"cwd":"((?:[^"\\]|\\.)*)"/; $cwd = defined $cwd ? plain($cwd) : $home;
    while ($line =~ /"name":"Bash","input":\{.*?(?<!\\)"command":"((?:[^"\\]|\\.)*)"/g) {
      my $here = $cwd; my $end;
      for my $row (split /\n/, plain($1)) {
        if (defined $end) { undef $end if $row =~ /^\s*\Q$end\E\s*\z/; next }    # the text of a file, not a command
        while ($row =~ /(?:^|[;&|(]\s*|\bthen\s+|\bdo\s+)(cd|mkdir(?:\s+-\w+)*)\s+("[^"]+"|'[^']+'|[^\s;&|)]+)|(?:>>?\s*|\btee\s+(?:-a\s+)?)("[^"]+"|'[^']+'|[^\s;&|)<>]+)/g) {
          my ($verb, $where, $out) = ($1, $2, $3);
          my $p = defined $verb ? $where : $out; $p =~ s/^["']|["']\z//g; next if $p eq '' || $p =~ /^&|^\/dev\//;
          $p = "$here/$p" unless $p =~ m{^[/~\$]};
          if (defined $verb && $verb eq 'cd') { $p =~ s{^(?:~|\$HOME)(?=/|\z)}{$home}; $here = $p } else { note($p, defined $verb ? 1 : 2) }
        }
        $end = $1 if $row =~ /<<-?\s*["'\\]?(\w+)["']?/;
      }
    }
  }
}

# ---- Which project a file belongs to: the folder right in your home folder, or one deeper in a folder full of projects.
my %shelf = map { $_ => 1 } qw(Documents Desktop Downloads Projects projects Developer dev code Code src repos GitHub github Sites work);
sub home_of {
  my @p = split m{/}, substr($_[0], length($home) + 1);
  return undef if $p[0] =~ /^\./ || $p[0] eq 'Library' || $p[0] eq 'snap';    # Claude's own files and app settings have their own place
  my $n = $shelf{$p[0]} ? 2 : 1;
  return @p > $n ? "$home/" . join('/', @p[0 .. $n - 1]) : undef;
}
my (%project, @loose);
for my $p (sort keys %made) {
  my @s = lstat $p or next; next if -l _;
  my $dir = -d _;
  my $in = home_of($dir ? "$p/x" : $p);
  if (defined $in) { my @t = lstat $in; next if !@t || -l _; $project{$in}{files}{$p} = [$s[7], $s[9]] unless $dir; $project{$in}{top} = 1 if $dir; next }
  push @loose, [$p, $s[7], $s[9]] unless $dir || secret((split m{/}, $p)[-1]) || $p =~ /_history\z/ || $p =~ m{^\Q$home\E/\.(?:cache|local/share|npm)/};
}

sub clean { my $s = shift; $s =~ s/[\t\r\n]+/ /g; return $s }
my %app; my @ids = grep { /^[A-Za-z0-9.-]{3,120}\z/ } @ARGV;
for my $dir (sort keys %project) {
  my ($files, $bytes, $last) = (0, 0, 0);
  my @top = lstat $dir;
  my @look;
  find({ no_chdir => 1, follow => 0, wanted => sub {
    my $n = (split m{/}, $File::Find::name)[-1];
    my @s = lstat $File::Find::name or return;
    if ($junk{$n} || $s[0] != $top[0] || $files > 60000) { $File::Find::prune = 1 if -d _; return }
    return unless -f _ && !secret($n);
    $files++; $bytes += $s[7]; $last = $s[9] if $s[9] > $last;
    push @look, $File::Find::name if @ids && $s[7] < 200_000 && $n =~ /\.(sh|plist|swift|pl|py|js|ts|json|m|md|yml|xml)\z/ && @look < 3000;
  } }, $dir);
  next unless $files;
  # The first of these that is there can make it again on another chip.
  my ($make) = grep { -f "$dir/$_" } qw(install.sh build.sh Makefile Package.swift setup.py package.json requirements.txt Cargo.toml);
  if (!$make && opendir my $d, $dir) { ($make) = grep { /\.xcodeproj\z/ } sort readdir $d; closedir $d }
  my $says = '';
  for my $n (qw(README.md readme.md CLAUDE.md)) { if (open my $in, '<:raw', "$dir/$n") { while (<$in>) { if (/^#\s+(.+)/) { $says = substr($1, 0, 90); last } last if $. > 20 } last if $says } }
  print join("\t", 'project', clean($dir), $files, $bytes, $last, $make // '-', clean($says)), "\n";
  my $mine = $project{$dir}{files} || {};
  print join("\t", 'file', clean($_), @{$mine->{$_}}, clean($dir)), "\n" for grep { !secret((split m{/}, $_)[-1]) } sort keys %$mine;
  for my $id (@ids) {
    next if $app{$id};
    for my $f (@look) { open my $in, '<:raw', $f or next; local $/; my $t = <$in>; if (index($t, $id) >= 0) { $app{$id} = $dir; print join("\t", 'app', $id, clean($dir)), "\n"; last } }
  }
}
print join("\t", 'file', clean($_->[0]), $_->[1], $_->[2], '-'), "\n" for @loose;
