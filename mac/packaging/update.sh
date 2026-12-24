#!/bin/bash
# Looks for a newer Gimbal and puts it in place. There are two places it can come from:
#   github:<owner>/<repo>   the finished app from the newest release on GitHub
#   <user@host>             the source on your own server, which this Mac then builds itself
#   update.sh check   <user@host> <version now> <path of Gimbal.app>
#   update.sh install <user@host> <version now> <path of Gimbal.app> [again]
#   update.sh report  <user@host> <file>          sends a test report
#
# The new version is checked against its SHA-256, and if it does not stay open the old one comes back.
# Nothing about you or this Mac is sent.
# Everything is inside functions, so replacing the app cannot change this script while it runs.
set -uo pipefail

DATA="$HOME/Library/Application Support/Gimbal"
WORK="${GIMBAL_WORK:-$HOME/Library/Caches/local.gimbal.update}"
AGENT_ID=local.gimbal.agent

say() { # phase, version, notes: read by the settings app
  mkdir -p "$DATA"
  printf 'state=%s\nversion=%s\ntime=%s\nnotes=%s\n' "$1" "${2:-}" "$(date +%s)" "${3:-}" > "$DATA/update-state.new"
  mv -f "$DATA/update-state.new" "$DATA/update-state"
}

web() { curl -fsSL --proto '=https' --connect-timeout 10 --max-time 600 "$@"; }
remote() { ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST" "$1"; }

newer() { # is version $1 newer than version $2?
  local a b i
  IFS=. read -r -a a <<< "$1"
  IFS=. read -r -a b <<< "$2"
  for i in 0 1 2; do
    [ "${a[$i]:-0}" -gt "${b[$i]:-0}" ] && return 0
    [ "${a[$i]:-0}" -lt "${b[$i]:-0}" ] && return 1
  done
  return 1
}

# How macOS recognizes an app. Permissions stay as long as this stays the same.
who_is() { codesign -d -r- "$1" 2>/dev/null | sed -n 's/^#* *designated => //p' | grep -v cdhash; }

wait_gone() {
  local i
  for i in $(seq 1 40); do
    pgrep -x "$1" >/dev/null || return 0
    sleep 0.25
  done
  pkill -9 -x "$1"
  sleep 0.5
}

look() {
  local list code
  if [ -n "$REPO" ]; then list=$(web "https://github.com/$REPO/releases/latest/download/update-mac.txt")
  else list=$(remote 'cat gimbal-updates/latest 2>/dev/null || echo none'); fi
  code=$?
  if [ "$code" -ne 0 ]; then say offline; return 1; fi
  NEW=$(sed -n 's/^version=\([0-9]\{1,4\}\.[0-9]\{1,4\}\.[0-9]\{1,4\}\)$/\1/p' <<< "$list" | head -1)
  SUM=$(sed -n 's/^sha256=\([0-9a-f]\{64\}\)$/\1/p' <<< "$list" | head -1)
  NOTES=$(sed -n 's/^notes=//p' <<< "$list" | head -1 | cut -c1-300)
  if [ -z "$NEW" ] || [ -z "$SUM" ] || ! newer "$NEW" "$HAVE"; then say current "$HAVE"; return 1; fi
  return 0
}

fetch_app() { # the finished app from GitHub
  rm -rf "$WORK/source" "$WORK/app.zip"
  mkdir -p "$WORK/source"
  web -o "$WORK/app.zip" "https://github.com/$REPO/releases/download/v$NEW/Gimbal-$NEW-Mac.zip" || return 1
  [ "$(shasum -a 256 "$WORK/app.zip" | cut -d' ' -f1)" = "$SUM" ] || { echo "The download is damaged."; return 1; }
  ditto -xk "$WORK/app.zip" "$WORK/source" || return 1
  FRESH="$WORK/source/Gimbal.app"
  [ -d "$FRESH" ] || { echo "The download has no Gimbal in it."; return 1; }
}

fetch() {
  rm -rf "$WORK/source" "$WORK/source.tar.gz"
  mkdir -p "$WORK/source"
  remote "cat gimbal-updates/Gimbal-$NEW.tar.gz" > "$WORK/source.tar.gz" || return 1
  [ "$(shasum -a 256 "$WORK/source.tar.gz" | cut -d' ' -f1)" = "$SUM" ] || { echo "The download is damaged."; return 1; }
  tar -xzf "$WORK/source.tar.gz" -C "$WORK/source" || return 1
  [ "$(cat "$WORK/source/VERSION")" = "$NEW" ] || { echo "The download is not version $NEW."; return 1; }
}

build_here() {
  FRESH="$WORK/source/build/root/Applications/Gimbal.app"
  fetch && (cd "$WORK/source" && nice -n 15 ./build.sh --quiet --report "$HOST")
}

# Cargo may be in the middle of a pack. An update can always wait.
cargo_open() { pgrep -x "Gimbal Cargo" >/dev/null; }

swap() {
  local fresh="$FRESH"
  local place old next before
  place=$(dirname "$APP"); old="$place/.Gimbal-old.app"; next="$place/.Gimbal-new.app"
  codesign --verify --deep --strict "$fresh" || return 1
  if cargo_open; then return 3; fi
  before=$(who_is "$APP")
  rm -rf "$old" "$next"
  ditto "$fresh" "$next" || return 2
  pkill -x "Gimbal Settings"; wait_gone "Gimbal Settings"
  pkill -x Gimbal; wait_gone Gimbal
  wait_gone "Gimbal Parts" # ends by itself together with Gimbal
  if ! mv "$APP" "$old"; then rm -rf "$next"; open "$APP"; return 2; fi
  if ! mv "$next" "$APP"; then mv "$old" "$APP"; open "$APP"; return 2; fi
  # Without the same signature, the old permission is a switch that is on but does nothing.
  if [ -z "$before" ] || [ "$before" != "$(who_is "$APP")" ]; then
    tccutil reset Accessibility "$AGENT_ID" >/dev/null 2>&1
  fi
  open "$APP"
  sleep "${GIMBAL_SETTLE:-8}"
  if ! pgrep -x Gimbal >/dev/null; then
    echo "Version $NEW did not stay open. The old version is back."
    rm -rf "$next"
    mv "$APP" "$next" && mv "$old" "$APP" && rm -rf "$next"
    open "$APP"
    return 1
  fi
  rm -rf "$old"
}

install() {
  look || return 0
  if cargo_open; then say waiting "$NEW" "$NOTES"; return 0; fi
  # A version that failed once is only tried again when you ask for it.
  if [ "$AGAIN" != again ] && [ "$(cat "$DATA/update-failed" 2>/dev/null)" = "$NEW" ]; then
    say failed "$NEW" "$NOTES"
    return 0
  fi
  local lock="$WORK/lock"
  mkdir -p "$WORK"
  [ -n "$(find "$lock" -maxdepth 0 -mmin +60 2>/dev/null)" ] && rmdir "$lock"
  mkdir "$lock" 2>/dev/null || return 0
  trap 'rmdir "$WORK/lock" 2>/dev/null' EXIT
  say building "$NEW" "$NOTES"
  local result=1
  local get=build_here; [ -n "$REPO" ] && get=fetch_app
  if $get; then
    say installing "$NEW" "$NOTES"
    swap
    result=$?
    if [ "$result" -eq 3 ]; then say waiting "$NEW" "$NOTES"; return 0; fi
    if [ "$result" -eq 2 ]; then
      # Gimbal may not write in Applications here. The normal installer can, after one click.
      local pkg="$WORK/source/dist/Gimbal-$NEW-Intel.pkg"
      if [ -n "$REPO" ]; then
        pkg="$WORK/Gimbal-$NEW-Mac.pkg"
        web -o "$pkg" "https://github.com/$REPO/releases/download/v$NEW/Gimbal-$NEW-Mac.pkg" || { say failed "$NEW" "$NOTES"; return 1; }
      fi
      open "$pkg"
      say waiting "$NEW" "$NOTES"
      return 0
    fi
  fi
  if [ "$result" -ne 0 ]; then
    echo "$NEW" > "$DATA/update-failed"
    say failed "$NEW" "$NOTES"
    return 1
  fi
  rm -f "$DATA/update-failed"
  rm -rf "$WORK/source" "$WORK/source.tar.gz" "$WORK/app.zip"
  say updated "$NEW" "$NOTES"
}

main() {
  local job="${1:-}"
  HOST="${2:-}"
  REPO=""; FRESH=""
  if [[ "$HOST" =~ ^github:([A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9_][A-Za-z0-9._-]*)$ ]]; then REPO="${BASH_REMATCH[1]}"
  elif [[ ! "$HOST" =~ ^[A-Za-z0-9._]+@[A-Za-z0-9][A-Za-z0-9.-]*$ ]]; then echo "No update address."; exit 2; fi
  if [ "$job" = report ]; then
    [ -z "$REPO" ] || exit 2
    remote 'cat > gimbal/from-mac/test-report.txt' < "$3"
    exit $?
  fi
  HAVE="${3:-0}"; APP="${4:-/Applications/Gimbal.app}"; AGAIN="${5:-}"
  NEW=""; SUM=""; NOTES=""
  # Files are only ever replaced beside a Gimbal.app and inside this one work folder.
  [[ "$APP" == /?*/Gimbal.app && "$WORK" == /?*/?* ]] || { echo "Unexpected place: $APP"; exit 2; }
  mkdir -p "$WORK"
  exec > "$WORK/update.log" 2>&1
  case "$job" in
    check) if look; then say waiting "$NEW" "$NOTES"; fi ;;
    install) install ;;
    *) exit 2 ;;
  esac
}

main "$@"; exit
