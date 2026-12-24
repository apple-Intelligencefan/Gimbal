#!/usr/bin/perl
# What Claude Code used on this computer, for Gimbal's AI Usage widget. Runs on a Mac and on Linux.
# It reads numbers, times and chat names from Claude Code's own files, never what was said, and sends nothing anywhere.
# The limits come from Claude Code's own /usage command, which costs no tokens.
# Answers in lines with tabs:
#   limit  five|week|week:<model>  percent  reset time      tokens  five|today|week|life  number
#   since  time                                              chat    busy|idle|off  tokens  last time  name
use strict; use warnings; use POSIX qw(mktime strftime tzset); use Time::Local qw(timegm);
binmode STDOUT, ':raw';
my $home = $ENV{HOME} or exit 1;
my $base = $ENV{CLAUDE_CONFIG_DIR} || "$home/.claude";
my $keep = ($^O eq 'darwin' ? "$home/Library/Caches/local.gimbal.ai" : ($ENV{XDG_CACHE_HOME} || "$home/.cache") . "/gimbal-ai");
umask 077;
my $now = time;
{ my $path = ''; for (split m{/}, $keep) { next if $_ eq ''; $path .= "/$_"; mkdir $path, 0700 unless -d $path; } }

# ---- What was counted before. Chats that Claude Code cleans up stay in the lifetime number.
my (%place, %name, %said);    # file => read up to here, chat => name, message => [time, tokens, chat]
if (open my $in, '<', "$keep/files.tsv") { while (<$in>) { chomp; my ($f, $at) = split /\t/; $place{$f} = $at if defined $at } }
if (open my $in, '<', "$keep/names.tsv") { while (<$in>) { chomp; my ($c, $n) = split /\t/, $_, 2; $name{$c} = $n if defined $n } }
if (open my $in, '<', "$keep/messages.tsv") {
  while (<$in>) { chomp; my ($id, $t, $n, $c) = split /\t/; $said{$id} = [$t, $n, $c] if defined $c && (!$said{$id} || $said{$id}[1] < $n) }
}

sub plain { # the text of a JSON string, on one line
  my $s = shift;
  $s =~ s/\\u([0-9a-fA-F]{4})/my $c = chr hex $1; utf8::encode($c); $c/ge;
  $s =~ s/\\[nrt]/ /g; $s =~ s/\\(.)/$1/g; $s =~ s/[\t\r\n]/ /g;
  return substr($s, 0, 200);
}

my @new;
sub count_file {
  my $file = shift;
  my $size = -s $file; return unless defined $size;
  my $from = $place{$file} // 0; $from = 0 if $from > $size;
  return if $from == $size;
  open my $in, '<:raw', $file or return;
  seek $in, $from, 0;
  while (my $line = <$in>) {
    last unless $line =~ /\n\z/;    # half a line: next time
    $from += length $line;
    if (index($line, '"custom-title"') >= 0 && $line =~ /^\{"type":"custom-title","customTitle":"((?:[^"\\]|\\.)*)"/) {
      my $title = plain($1); $name{$1} = $title if $line =~ /"sessionId":"([^"]+)"/; next;
    }
    next unless index($line, '"type":"assistant"') >= 0;
    my $u = index $line, '"usage":{'; next if $u < 0;
    my ($id) = $line =~ /"id":"(msg_[A-Za-z0-9_]+)"/ or next;
    my $use = substr $line, $u, 700;
    my $n = 0; for my $kind (qw(input_tokens cache_creation_input_tokens output_tokens)) { $n += $1 if $use =~ /"$kind":(\d+)/ }
    my $t = rindex $line, '"timestamp":"'; next if $t < 0;
    next unless substr($line, $t + 13, 19) =~ /^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d):(\d\d)/;
    my $when = eval { timegm($6, $5, $4, $3, $2 - 1, $1) } or next;
    my ($chat) = $line =~ /.*"sessionId":"([^"]+)"/s; $chat //= '-';
    my $old = $said{$id}; next if $old && $old->[1] >= $n;
    # A chat that was continued elsewhere repeats its messages: they count once, where they were first.
    $said{$id} = [$old ? $old->[0] : $when, $n, $old ? $old->[2] : $chat];
    push @new, join("\t", $id, @{$said{$id}}) . "\n";
  }
  $place{$file} = $from;
}
sub walk {
  my ($dir, $deep) = @_;
  opendir my $d, $dir or return;
  for (grep { !/^\./ } readdir $d) {
    my $p = "$dir/$_";
    if (/\.jsonl\z/) { count_file($p) } elsif ($deep < 5 && -d $p && !-l $p) { walk($p, $deep + 1) }
  }
}
walk("$base/projects", 0);
sub save { my ($file, $text) = @_; my $tmp = "$keep/$file.$$"; if (open my $o, '>', $tmp) { print $o $text; close $o and rename $tmp, "$keep/$file" } }
if (@new) { if (open my $o, '>>', "$keep/messages.tsv") { print $o @new; close $o } }
save('names.tsv', join '', map { "$_\t$name{$_}\n" } sort keys %name);
save('files.tsv', join '', map { "$_\t$place{$_}\n" } sort keys %place);

# ---- The limits, asked at most once in 4 minutes.
sub moment { # "Dec 24, 11:30pm" in a zone => seconds, always the next time it comes
  my ($text, $zone) = @_;
  return 0 unless defined $text && $text =~ /(?:([A-Z][a-z]{2}) (\d+)(?:, \d{4})?(?:,| at) )?(\d+)(?::(\d\d))?\s*([ap]m)/;
  my ($mon, $day, $h, $m, $half) = ($1, $2, $3 % 12 + ($5 eq 'pm' ? 12 : 0), $4 || 0, $5);
  local $ENV{TZ} = $zone if $zone; tzset();
  my @n = localtime $now; my $t;
  if ($mon) {
    my $k = index('JanFebMarAprMayJunJulAugSepOctNovDec', $mon) / 3;
    $t = mktime(0, $m, $h, $day, $k, $n[5], 0, 0, -1); $t = mktime(0, $m, $h, $day, $k, $n[5] + 1, 0, 0, -1) if $t < $now - 86400 * 30;
  } else { $t = mktime(0, $m, $h, $n[3], $n[4], $n[5], 0, 0, -1); $t = mktime(0, $m, $h, $n[3] + 1, $n[4], $n[5], 0, 0, -1) if $t < $now }
  delete $ENV{TZ}; tzset();
  return $t || 0;
}
sub claude { # the newest Claude Code on this computer
  for (split(/:/, $ENV{PATH} || ''), "$home/.local/bin", "$home/.claude/local", '/opt/homebrew/bin', '/usr/local/bin') { return "$_/claude" if -f "$_/claude" && -x _ }
  my @own = grep { -f && -x } glob("'$home/.claude/remote/ccd-cli/'*"), glob("'$home/Library/Application Support/Claude/claude-code/'*/claude.app/Contents/MacOS/claude"), glob("'$home/Library/Application Support/Claude/claude-code/'*/claude");
  return (sort { (stat $b)[9] <=> (stat $a)[9] } @own)[0];
}
my @limits;
if (open my $in, '<', "$keep/limits.tsv") { chomp(@limits = <$in>) }
my $asked = @limits && $limits[0] =~ /^asked\t(\d+)/ ? $1 : 0;
if ($now - $asked > 240 && !$ENV{GIMBAL_NO_CLAUDE} and my $tool = claude()) {
  my $text = '';
  if (defined(my $pid = open my $out, '-|')) {
    if (!$pid) {
      chdir $keep; open STDERR, '>', '/dev/null'; open STDIN, '<', '/dev/null'; alarm 45;
      exec $tool, '-p', '/usage', '--output-format', 'json', '--no-session-persistence', '--strict-mcp-config', '--setting-sources', '' or exit 1;
    }
    local $/; $text = <$out> // ''; close $out;
  }
  my @got;
  $text =~ s/\\n/\n/g;
  while ($text =~ /Current (session|week)(?: \(([^)]*)\))?: (\d+)% used([^\n]*)/g) {
    my ($what, $which, $percent, $rest) = ($1, $2 // '', $3, $4);
    my $key = $what eq 'session' ? 'five' : $which =~ /^(?:all models)?$/ ? 'week' : "week:$which";
    push @got, join "\t", 'limit', $key, $percent, $rest =~ /resets ([^(]+?) \(([^)]+)\)/ ? moment($1, $2) : 0;
  }
  # No answer keeps the last one, and tries again next time.
  if (@got) { @limits = ("asked\t$now", @got); save('limits.tsv', join '', map { "$_\n" } @limits) }
}
my %reset;
for (@limits) { my @l = split /\t/; next unless $l[0] eq 'limit'; $reset{$l[1]} = $l[3]; $l[2] = 0 if $l[3] && $l[3] <= $now; print join("\t", @l), "\n" }

# ---- Adding up
my $five = ($reset{five} && $reset{five} > $now ? $reset{five} - 18000 : $now - 18000);
my $week = ($reset{week} && $reset{week} > $now ? $reset{week} - 604800 : $now - 604800);
my @l = localtime $now; my $today = mktime(0, 0, 0, $l[3], $l[4], $l[5], 0, 0, -1);
my %sum = (five => 0, today => 0, week => 0, life => 0); my (%chat, %last); my $since = $now;
for (values %said) {
  my ($t, $n, $c) = @$_;
  $sum{life} += $n; $sum{five} += $n if $t >= $five; $sum{today} += $n if $t >= $today; $sum{week} += $n if $t >= $week;
  $chat{$c} += $n; $last{$c} = $t if $t > ($last{$c} // 0); $since = $t if $t < $since;
}
print "tokens\t$_\t$sum{$_}\n" for qw(five today week life);
print "since\t$since\n";

my %state;
for my $file (glob("'$base/sessions/'*.json")) {
  open my $in, '<:raw', $file or next; local $/; my $s = <$in>;
  my ($pid) = $s =~ /"pid":\s*(\d+)/ or next; my ($id) = $s =~ /"sessionId":\s*"([^"]+)"/ or next;
  next unless kill 0, $pid;
  $state{$id} = $s =~ /"status":\s*"busy"/ ? 'busy' : 'idle';
  $name{$id} = plain($1) if $s =~ /"name":\s*"((?:[^"\\]|\\.)*)"/;
}
my %rank = (busy => 0, idle => 1, off => 2);
my @show = sort { $rank{$state{$a} // 'off'} <=> $rank{$state{$b} // 'off'} || ($last{$b} // 0) <=> ($last{$a} // 0) } keys %{{ %chat, map { $_ => 1 } keys %state }};
for (splice @show, 0, 20) { print join("\t", 'chat', $state{$_} // 'off', $chat{$_} && $last{$_} ? $chat{$_} : 0, $last{$_} // 0, $name{$_} // 'Chat'), "\n" }
