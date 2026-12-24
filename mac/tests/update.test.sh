#!/bin/bash
# Tries packaging/update.sh with pretend tools, on any computer: bash tests/update.test.sh
# Works in a new folder and deletes nothing: the pretend `rm` moves things to a trash folder there.
set -uo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
export T; T="$(mktemp -d "${TMPDIR:-/tmp}/gimbal-update-test.XXXXXX")"
mkdir -p "$T"/{home,apps,bin,run,trash,server/gimbal/from-mac,server/gimbal-updates}
export AWAY=""
tool() { cat > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
tool ssh <<'E'
#!/bin/bash
[ -n "$AWAY" ] && exit 255
cd "$T/server" && eval "${@: -1}"
E
tool rm <<'E'
#!/bin/bash
for one in "$@"; do [[ "$one" == -* ]] || [ ! -e "$one" ] || mv "$one" "$(mktemp -d "$T/trash/XXXXXX")/"; done
E
tool pgrep <<'E'
#!/bin/bash
[ -f "$T/run/${@: -1}" ]
E
tool pkill <<'E'
#!/bin/bash
[ ! -f "$T/run/${@: -1}" ] || mv "$T/run/${@: -1}" "$(mktemp -d "$T/trash/XXXXXX")/"
E
tool open <<'E'
#!/bin/bash
echo "$1" >> "$T/opened"
[ -f "$1/crash" ] || [[ "$1" == *.pkg ]] || touch "$T/run/Gimbal"
E
tool codesign <<'E'
#!/bin/bash
[ "$1" != "-d" ] || cat "${@: -1}/who"
E
tool ditto <<'E'
#!/bin/bash
if [ "$1" = -xk ]; then tar -xzf "$2" -C "$3"; else cp -R "$1" "$2"; fi
E
tool curl <<'E'
#!/bin/bash
[ -n "$AWAY" ] && exit 6
to=/dev/stdout; while [ $# -gt 1 ]; do [ "$1" = -o ] && to="$2"; shift; done
[[ "$1" == https://github.com/* ]] && cat "$T/web/${1#https://github.com/}" > "$to" 2>/dev/null
E
tool tccutil <<'E'
#!/bin/bash
echo reset >> "$T/resets"
E
touch "$T/resets" "$T/builds" "$T/opened"

CERT='# designated => identifier "local.gimbal.agent" and certificate leaf = H"abc"'
APP="$T/apps/Gimbal.app"; TO=sam@test.host; bad=0
release() { # version, signature, broken or crash
  local src="$T/src-$1" shop="$T/server/gimbal-updates"
  mkdir -p "$src"; echo "$1" > "$src/VERSION"
  cat > "$src/build.sh" <<E
#!/bin/bash
echo "$1 \$*" >> "$T/builds"
[ "${3:-}" = broken ] && exit 1
a=build/root/Applications/Gimbal.app; mkdir -p \$a dist
echo $1 > \$a/version; echo '$2' > \$a/who; touch dist/Gimbal-$1-Intel.pkg
[ "${3:-}" != crash ] || touch \$a/crash
E
  chmod +x "$src/build.sh"
  tar -czf "$shop/Gimbal-$1.tar.gz" -C "$src" .
  printf 'version=%s\nsha256=%s\nnotes=New in %s\n' "$1" "$(shasum -a 256 "$shop/Gimbal-$1.tar.gz" | cut -d' ' -f1)" "$1" > "$shop/latest"
}
on_github() { # version, signature: a finished app instead of the source
  local new="$T/web/some-one/Gimbal/releases/download/v$1" last="$T/web/some-one/Gimbal/releases/latest/download" app="$T/app-$1/Gimbal.app"
  mkdir -p "$new" "$last" "$app"; echo "$1" > "$app/version"; echo "$2" > "$app/who"
  tar -czf "$new/Gimbal-$1-Mac.zip" -C "$T/app-$1" Gimbal.app; echo pkg > "$new/Gimbal-$1-Mac.pkg"
  printf 'version=%s\nsha256=%s\nnotes=New in %s\n' "$1" "$(shasum -a 256 "$new/Gimbal-$1-Mac.zip" | cut -d' ' -f1)" "$1" > "$last/update-mac.txt"
}
run() { HOME="$T/home" GIMBAL_WORK="$T/home/work" GIMBAL_SETTLE=0 PATH="$T/bin:$PATH" bash "$HERE/packaging/update.sh" "$@"; }
is() { # what, app version, phase, permission resets, builds so far
  local got
  got="$(cat "$APP/version") $(sed -n 's/^state=//p' "$T/home/Library/Application Support/Gimbal/update-state") $(wc -l < "$T/resets" | tr -d ' ') $(wc -l < "$T/builds" | tr -d ' ')"
  [ -f "$T/run/Gimbal" ] || got="$got STOPPED"
  [ -z "$(ls -A "$T/apps" | grep '^\.')" ] || got="$got LEFTOVERS"
  if [ "$got" = "$2 $3 $4 $5" ]; then echo "  ok      $1"; else echo "  FAILED  $1: got '$got', expected '$2 $3 $4 $5'"; bad=1; fi
}
mkdir -p "$APP"; echo 1.0.0 > "$APP/version"; echo "$CERT" > "$APP/who"; touch "$T/run/Gimbal"

run check $TO 1.0.0 "$APP";              is "nothing published yet" 1.0.0 current 0 0
release 1.0.1 "$CERT"
run check $TO 1.0.0 "$APP";              is "sees a new version and only says so" 1.0.0 waiting 0 0
touch "$T/run/Gimbal Settings"
run install $TO 1.0.0 "$APP" quiet;      is "installs it and keeps the permission" 1.0.1 updated 0 1
run install $TO 1.0.1 "$APP" quiet;      is "does nothing when it is the newest" 1.0.1 current 0 1
release 1.0.2 "$CERT" broken
run install $TO 1.0.1 "$APP" quiet;      is "a failed build changes nothing" 1.0.1 failed 0 2
run install $TO 1.0.1 "$APP" quiet;      is "and is not tried again by itself" 1.0.1 failed 0 2
run install $TO 1.0.1 "$APP" again;      is "but it is when you ask" 1.0.1 failed 0 3
release 1.0.3 "$CERT" crash
run install $TO 1.0.1 "$APP" quiet;      is "a version that crashes is taken back" 1.0.1 failed 0 4
release 1.0.4 '# designated => cdhash H"zzz"'
run install $TO 1.0.1 "$APP" quiet;      is "another signature asks permission again" 1.0.4 updated 1 5
release 1.0.5 "$CERT"; echo x >> "$T/server/gimbal-updates/Gimbal-1.0.5.tar.gz"
run install $TO 1.0.4 "$APP" quiet;      is "refuses a damaged download" 1.0.4 failed 1 5
release 1.0.6 "$CERT"; chmod 555 "$T/apps"
run install $TO 1.0.4 "$APP" quiet; chmod 755 "$T/apps"
is "may not write there: opens the installer" 1.0.4 waiting 1 6
[[ "$(tail -1 "$T/opened")" == *Gimbal-1.0.6-Intel.pkg ]] || { echo "  FAILED  the installer did not open"; bad=1; }
AWAY=1 run check $TO 1.0.4 "$APP";       is "says so when the server is away" 1.0.4 offline 1 6
release 1.0.10 "$CERT"
run install $TO 1.0.9 "$APP" quiet;      is "knows that 10 comes after 9" 1.0.10 updated 2 7
echo "all fine" > "$T/report.txt"; run report $TO "$T/report.txt"
cmp -s "$T/report.txt" "$T/server/gimbal/from-mac/test-report.txt" && echo "  ok      sends a test report" || { echo "  FAILED  report"; bad=1; }
HUB=github:some-one/Gimbal
run check $HUB 1.0.10 "$APP";            is "GitHub has no release yet" 1.0.10 offline 2 7
on_github 1.0.11 "$CERT"
run check $HUB 1.0.10 "$APP";            is "sees the release on GitHub" 1.0.10 waiting 2 7
run install $HUB 1.0.10 "$APP" quiet;    is "installs it without building" 1.0.11 updated 2 7
on_github 1.0.12 "$CERT"; echo x >> "$T/web/some-one/Gimbal/releases/download/v1.0.12/Gimbal-1.0.12-Mac.zip"
run install $HUB 1.0.11 "$APP" quiet;    is "refuses a damaged download from GitHub" 1.0.11 failed 2 7
on_github 1.0.13 "$CERT"; chmod 555 "$T/apps"
run install $HUB 1.0.11 "$APP" quiet; chmod 755 "$T/apps"
is "may not write there: opens the installer from GitHub" 1.0.11 waiting 2 7
[[ "$(tail -1 "$T/opened")" == *Gimbal-1.0.13-Mac.pkg ]] || { echo "  FAILED  the installer from GitHub did not open"; bad=1; }
AWAY=1 run check $HUB 1.0.11 "$APP";     is "says so when GitHub is away" 1.0.11 offline 2 7
touch "$T/run/Gimbal Cargo"
run install $HUB 1.0.11 "$APP" again;    is "waits while Cargo is open" 1.0.11 waiting 2 7
pkill_="$T/run/Gimbal Cargo"; mv "$pkill_" "$T/trash/"
run install $HUB 1.0.11 "$APP" again;    is "and goes on when it is closed" 1.0.13 updated 2 7
run report $HUB "$T/report.txt" && { echo "  FAILED  sent a report to GitHub"; bad=1; }
for odd in "github:a" "github:a/b/c" "github:../x" "github:a/b;ls" "github:-a/b" "-oProxyCommand=x@y" "a@b;ls" "" "a@-x" "a b@c"; do
  run check "$odd" 1 "$APP" >/dev/null && { echo "  FAILED  took the address '$odd'"; bad=1; }
done
run check $TO 1 "/Gimbal.app" >/dev/null && { echo "  FAILED  took a strange place"; bad=1; }
echo "  ok      refuses strange addresses and places"
echo "Test folder: $T"
exit $bad
