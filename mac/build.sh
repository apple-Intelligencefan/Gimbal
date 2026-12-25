#!/bin/bash
# Builds Gimbal and its installer. Run this on a Mac.
#   ./build.sh                       build for Intel
#   ./build.sh --report user@host    also copy the installer and the build log to that computer,
#                                    and let the app look there for newer versions
#   ./build.sh --quiet ...           do not open the installer (used by updates)
#   ./build.sh --public owner/repo   for Intel and Apple Macs, with updates from that repo on GitHub
set -uo pipefail
cd "$(dirname "$0")" || exit 1

REPORT=""; QUIET=""; NUMBER=""; PUBLIC=""
while [ $# -gt 0 ]; do
  case "$1" in
    --report) REPORT="${2:-}"; shift ;;
    --quiet) QUIET=1 ;;
    --number) NUMBER="${2:-}"; shift ;;
    --public) PUBLIC="${2:-}"; QUIET=1; shift ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
  shift
done
VERSION="$(cat VERSION)"
[ "$(uname)" = "Darwin" ] || { echo "This has to run on a Mac."; exit 1; }

# Apple's installer puts the tools in place in steps, so "there" means the compiler and a complete SDK.
tools_there() {
  xcode-select -p >/dev/null 2>&1 && xcrun --find swiftc >/dev/null 2>&1 || return 1
  local sdk
  for sdk in "$(xcode-select -p)"/SDKs/MacOSX*.sdk "$(xcode-select -p)"/Platforms/MacOSX.platform/Developer/SDKs/MacOSX*.sdk; do
    [ -e "$sdk/System/Library/Frameworks/CoreServices.framework/Frameworks/CarbonCore.framework/Headers/MacErrors.h" ] && return 0
  done
  return 1
}
installer_open() { pgrep -f "Install Command Line Developer Tools" >/dev/null 2>&1; }
tell_server() {
  [ -n "$REPORT" ] || return 0
  echo "BUILD NUMBER ${NUMBER:-none}: $1" | ssh ${GIMBAL_SSH:-} "$REPORT" 'cat > gimbal/from-mac/build.log' 2>/dev/null || true
}

if ! xcode-select -p >/dev/null 2>&1 || { installer_open && ! tools_there; }; then
  if ! installer_open; then
    echo "Apple's free Command Line Tools are needed first. A window opens now: click Install."
    xcode-select --install 2>/dev/null
  fi
  echo "Waiting until Apple's tools are installed. This goes on by itself, so leave the window open."
  tell_server "WAITING FOR APPLE TOOLS"
  READY=0; WAITED=0
  while [ "$READY" -lt 2 ]; do # twice in a row, so a half finished copy does not count
    sleep "${WAIT_STEP:-15}"
    WAITED=$((WAITED + 1))
    if tools_there; then READY=$((READY + 1)); else READY=0; fi
    if [ "$WAITED" -ge 960 ]; then
      echo "Apple's tools are still not there after 4 hours. Run this again when they are installed."
      tell_server "WAITED TOO LONG FOR APPLE TOOLS"
      exit 1
    fi
  done
  echo "Apple's tools are installed. Going on."
fi

# A quick look at where Gimbal is installed, before anything is built or cleared.
if [ -n "$NUMBER" ] && [ -n "$REPORT" ] && [ "$(cat tools/ask-where 2>/dev/null)" = "$NUMBER" ]; then
  bash tools/where.sh "$NUMBER" 2>&1 | ssh ${GIMBAL_SSH:-} "$REPORT" 'cat > gimbal/from-mac/where.log'
  exit 0
fi

[ -z "$PUBLIC" ] || [ -z "$REPORT" ] || { echo "A public build never knows a private server."; exit 1; }
if [ -n "$PUBLIC" ]; then
  ARCHS="x86_64 arm64"; ARCH="$(uname -m)"; ADDRESS="github:$PUBLIC"; KIND=Mac
else
  # Both chips, so a new Mac can use the same Gimbal. One chip is enough to see if it compiles.
  ARCH="$(uname -m)"; ARCHS="x86_64 arm64"; ADDRESS="$REPORT"; KIND=Intel
  if [ -n "$NUMBER" ] && [ "$(cat tools/quick 2>/dev/null)" = "$NUMBER" ]; then ARCHS="$ARCH"; fi
fi
TARGET="$ARCH-apple-macos13.0" # for the checks, which run right here
OUT=build
# dist stays: an installer from there can still be open on the screen.
rm -rf "$OUT"
mkdir -p "$OUT" dist
LOG="$PWD/$OUT/build.log"
PKG="dist/Gimbal-$VERSION-$KIND.pkg"

# A check of the installed Gimbal instead of a build. The server asks for it by number.
if [ -n "$NUMBER" ] && [ "$(cat tools/ask-doctor 2>/dev/null)" = "$NUMBER" ]; then
  {
    echo "DOCTOR NUMBER $NUMBER"; date
    ps -axo pid,etime,rss,comm | grep -i "[G]imbal" | grep -v gimbal-build
    codesign -d -r- /Applications/Gimbal.app 2>&1 | sed 's/^/  /'
    defaults read /Applications/Gimbal.app/Contents/Info CFBundleShortVersionString | sed 's/^/  version /'
    if [ ! -x "$OUT/doctor" ] || [ tools/doctor/main.swift -nt "$OUT/doctor" ]; then
      xcrun swiftc -swift-version 5 -target "$TARGET" -module-cache-path "$PWD/$OUT/cache" -module-name GimbalDoctor \
        Shared/*.swift tools/doctor/main.swift -o "$OUT/doctor"
    fi
    "$OUT/doctor"
    agent=$(pgrep -f 'Gimbal.app/Contents/MacOS/Gimbal$' | head -1)
    echo "  agent $agent:"; ps -o pid,stat,time,%cpu,etime -p "$agent"
    sample "$agent" 1 -file "$OUT/sample.txt" >/dev/null 2>&1
    sed -n '/Call graph/,/Total number/p' "$OUT/sample.txt" | head -90 | cut -c1-190
    echo "  permission decisions:"
    /usr/bin/log show --last 12m --style compact --predicate 'process == "tccd" AND eventMessage CONTAINS "AUTHREQ_RESULT"' 2>/dev/null | tail -8 | cut -c1-200
    ls -la ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i gimbal
    echo "DOCTOR DONE"
  } 2>&1 | tee "$LOG"
  [ -n "$REPORT" ] && scp -q ${GIMBAL_SSH:-} "$LOG" "$REPORT:gimbal/from-mac/doctor.log"
  exit 0
fi

# Apple's tools can hold several SDKs, and one of them can be damaged. Try each with a tiny program.
find_sdk() {
  cat > "$OUT/probe.swift" <<'PROBE'
import AppKit
import AudioToolbox
import IOKit.ps
import ServiceManagement
import SwiftUI
PROBE
  local seen=" " sdk real
  for sdk in "$(xcrun --show-sdk-path 2>/dev/null)" \
    "$(xcode-select -p)"/SDKs/MacOSX*.sdk \
    "$(xcode-select -p)"/Platforms/MacOSX.platform/Developer/SDKs/MacOSX*.sdk \
    /Library/Developer/CommandLineTools/SDKs/MacOSX*.sdk; do
    [ -d "$sdk" ] || continue
    real="$(cd "$sdk" && pwd -P)"
    case "$seen" in *" $real "*) continue ;; esac
    seen="$seen$real "
    # These files went missing on one Mac before. Looking for them takes no time, compiling takes minutes.
    local frameworks="$real/System/Library/Frameworks" file missing=""
    for file in CoreServices.framework/Frameworks/CarbonCore.framework/Headers/MacErrors.h \
      CoreGraphics.framework/Headers/CGDisplayConfiguration.h IOKit.framework/Headers/graphics/IOFramebufferShared.h; do
      [ -e "$frameworks/$file" ] || missing="$missing ${file##*/}"
    done
    if [ -n "$missing" ]; then echo "  damaged: $real"; echo "           misses$missing"; continue; fi
    if xcrun swiftc -typecheck -swift-version 5 -target "$TARGET" -sdk "$real" \
      -module-cache-path "$PWD/$OUT/cache" "$OUT/probe.swift" >"$OUT/probe.log" 2>&1; then
      echo "  works:   $real"
      SDK="$real"
      return 0
    fi
    echo "  damaged: $real"
    grep -oE "error: .*not found" "$OUT/probe.log" | sort -u | sed 's/^/           /' || true
  done
  return 1
}

repair_help() {
  cat <<'HELP'

APPLE TOOLS DAMAGED
Gimbal itself is fine, but Apple's Command Line Tools on this Mac miss some files.
1. Set the damaged copy aside (nothing is deleted):
     sudo mv /Library/Developer/CommandLineTools /Library/Developer/CommandLineTools-damaged
2. Get a fresh copy, and click Install in the window that opens:
     xcode-select --install
3. Run the same Gimbal command again when that is finished.
HELP
}

# One certificate, made once and kept on this Mac, signs every build. macOS then sees a new version as
# the same app, so the Accessibility permission stays. It has its own keychain, signs only Gimbal, and
# nothing else on the Mac trusts it. If any of this fails, the build goes on without it.
KEYS="$HOME/Library/Application Support/Gimbal/signing"
CHAIN="$KEYS/gimbal.keychain-db"

make_identity() {
  local ssl=/usr/bin/openssl
  echo "  making a certificate for Gimbal, only this once"
  mkdir -p "$KEYS" && chmod 700 "$KEYS" || return 1
  [ -e "$CHAIN" ] && security delete-keychain "$CHAIN"
  (umask 077; $ssl rand -hex 24 > "$KEYS/pass") || return 1
  printf '%s\n' '[req]' 'distinguished_name=name' 'x509_extensions=use' 'prompt=no' '[name]' \
    'CN=Gimbal On This Mac' '[use]' 'basicConstraints=critical,CA:false' \
    'keyUsage=critical,digitalSignature' 'extendedKeyUsage=critical,codeSigning' > "$KEYS/cert.conf"
  (umask 077
   $ssl req -x509 -newkey rsa:2048 -nodes -days 7300 -sha256 -config "$KEYS/cert.conf" \
     -keyout "$KEYS/key.pem" -out "$KEYS/cert.pem" &&
   $ssl pkcs12 -export -inkey "$KEYS/key.pem" -in "$KEYS/cert.pem" -name "Gimbal On This Mac" \
     -passout "file:$KEYS/pass" -out "$KEYS/id.p12") 2>/dev/null || return 1
  local pass; pass="$(cat "$KEYS/pass")"
  security create-keychain -p "$pass" "$CHAIN" &&
    security set-keychain-settings "$CHAIN" &&
    security unlock-keychain -p "$pass" "$CHAIN" &&
    security import "$KEYS/id.p12" -k "$CHAIN" -P "$pass" -T /usr/bin/codesign >/dev/null &&
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$pass" "$CHAIN" >/dev/null 2>&1 || return 1
  rm -f "$KEYS/key.pem" "$KEYS/id.p12" "$KEYS/cert.conf"
  $ssl x509 -in "$KEYS/cert.pem" -noout -fingerprint -sha1 | sed 's/.*=//; s/://g' > "$KEYS/ready"
}

try_sign() {
  cp "$OUT/checks" "$OUT/sign-test" &&
    codesign --force --timestamp=none "${SIGN[@]}" "$OUT/sign-test" >"$OUT/sign.log" 2>&1
}

choose_signature() {
  SIGN=(--sign -)
  # A certificate made on GitHub's computer would be another one every time, so there it is no use.
  if [ -n "$PUBLIC" ]; then echo "  signed without a certificate"; return 0; fi
  if [ ! -s "$KEYS/ready" ] && ! make_identity; then
    echo "  could not make a certificate, so macOS will ask for Accessibility again after each update"
    return 0
  fi
  security unlock-keychain -p "$(cat "$KEYS/pass")" "$CHAIN" 2>/dev/null || true
  SIGN=(--sign "$(cat "$KEYS/ready")" --keychain "$CHAIN")
  if try_sign; then echo "  signed with Gimbal's own certificate"; return 0; fi
  # Some macOS versions only find a key in a keychain on the search list. Add it for a moment.
  local line; OLD_LIST=()
  while IFS= read -r line; do
    [ -n "$line" ] && [ "$line" != "$CHAIN" ] && OLD_LIST+=("$line")
  done < <(security list-keychains -d user | sed 's/^ *"//; s/"$//')
  if [ "${#OLD_LIST[@]}" -gt 0 ]; then
    trap 'security list-keychains -d user -s "${OLD_LIST[@]}"' EXIT
    security list-keychains -d user -s "${OLD_LIST[@]}" "$CHAIN"
    if try_sign; then echo "  signed with Gimbal's own certificate"; return 0; fi
  fi
  sed 's/^/  /' "$OUT/sign.log"
  echo "  the certificate does not work here, so macOS will ask for Accessibility again after each update"
  SIGN=(--sign -)
}

work() {
  set -euo pipefail
  [ -n "$NUMBER" ] && echo "BUILD NUMBER $NUMBER"
  sw_vers; uname -m; sysctl -n hw.model; xcrun swiftc --version

  echo "== Checking Apple's tools (the first time takes a little while)"
  SDK=""
  if ! find_sdk; then
    repair_help
    echo "BUILD STOPPED: TOOLS"
    exit 3
  fi
  export SDKROOT="$SDK"
  local cache=(-sdk "$SDK" -module-cache-path "$PWD/$OUT/cache")
  local flags=(-swift-version 5 -Osize -wmo "${cache[@]}")

  echo "== Building Gimbal, its settings, its apps, its files, its cargo and the checks, all at the same time"
  local jobs=() one failed=""
  compile() { # name, module, files
    local name="$1" module="$2"; shift 2
    local arch parts=()
    for arch in $ARCHS; do
      mkdir -p "$OUT/$arch"
      xcrun swiftc "${flags[@]}" -target "$arch-apple-macos13.0" -module-name "$module" "$@" -o "$OUT/$arch/$name" >>"$OUT/$module.log" 2>&1 || return 1
      parts+=("$OUT/$arch/$name")
    done
    lipo -create "${parts[@]}" -output "$OUT/$name"
  }
  compile "Gimbal" Gimbal Shared/*.swift Agent/*.swift & jobs+=("$!:Gimbal")
  compile "Gimbal Settings" GimbalSettings Shared/*.swift Look/*.swift Settings/*.swift & jobs+=("$!:GimbalSettings")
  compile "Gimbal Parts" GimbalParts Shared/*.swift Look/*.swift Agent/Actions.swift Agent/Media.swift Parts/*.swift & jobs+=("$!:GimbalParts")
  compile "Gimbal Files" GimbalFiles Shared/*.swift Look/*.swift Files/*.swift & jobs+=("$!:GimbalFiles")
  compile "Gimbal Cargo" GimbalCargo Shared/*.swift Look/*.swift Files/{FileItem,Walker,FileJobs}.swift Cargo/*.swift & jobs+=("$!:GimbalCargo")
  compile "Gimbal Colors" GimbalColors Shared/*.swift Look/*.swift Colors/*.swift & jobs+=("$!:GimbalColors")
  compile "Cargo Door" CargoDoor CargoDoor/main.swift & jobs+=("$!:CargoDoor")
  xcrun swiftc -O -swift-version 5 -target "$TARGET" "${cache[@]}" -module-name GimbalChecks \
    Shared/*.swift Agent/Actions.swift Agent/Media.swift Settings/{Templates,Guides,GuideData}.swift Files/{FileItem,Walker,FileJobs,NamePlan,GitMarks}.swift \
    Cargo/{Atlas,Sweep,Crate,CargoStore,Scan}.swift tests/main.swift \
    -o "$OUT/checks" >"$OUT/GimbalChecks.log" 2>&1 & jobs+=("$!:GimbalChecks")
  for one in "${jobs[@]}"; do
    if wait "${one%%:*}"; then echo "  ${one#*:} is built"; else echo "  ${one#*:} FAILED"; failed=1; fi
    # The compiler shows every error with the lines around it. One line each says enough.
    grep -E "(error|warning): " "$OUT/${one#*:}.log" | sort -u | grep -v "is deprecated" | head -120 || true
  done
  if [ -n "$failed" ]; then
    for one in "${jobs[@]}"; do grep -qE "error: " "$OUT/${one#*:}.log" || { echo "-- ${one#*:}"; tail -n 6 "$OUT/${one#*:}.log"; }; done
    exit 1
  fi
  echo "== Checking the logic"
  "$OUT/checks"
  strip -x "$OUT/Gimbal" "$OUT/Gimbal Settings" "$OUT/Gimbal Parts" "$OUT/Gimbal Files" "$OUT/Gimbal Cargo" "$OUT/Gimbal Colors" "$OUT/Cargo Door"

  echo "== Checking that the pad moves with your finger"
  # Nor does anything appear on the screen at night.
  [ -e tools/night ] || "$OUT/Gimbal" --check-pad || echo "  The pad did not keep up. On a sleeping screen that is normal."
  # Once more when it fails: somebody may be turning the volume right now. GitHub's computers have no screen and no speaker.
  # With tools/night there, somebody sleeps next to this Mac: the sound and the brightness stay alone.
  [ -e tools/night ] || "$OUT/Gimbal" --check-edges || { sleep 2; "$OUT/Gimbal" --check-edges; } || [ -n "${CI:-}" ] || { echo "An edge of the trackpad turns the wrong thing."; exit 1; }

  if [ -n "$NUMBER$PUBLIC" ] && [ -e tools/pictures ]; then
    echo "== Drawing pictures of every screen"
    mkdir -p "$OUT/pictures"
    for one in Settings Parts Files Cargo Colors; do "$OUT/Gimbal $one" --pictures "$PWD/$OUT/pictures" || echo "  no pictures of $one"; done
  fi

  if [ -n "$NUMBER" ] && [ -e tools/trial ] && [ ! -e tools/night ]; then
    echo "== A short trial of the visible apps"
    "$OUT/Gimbal Parts" --trial
  fi

  echo "== Making the icons"
  local pair set
  for pair in icon:Gimbal files:Files cargo:Cargo colors:Colors; do
    set="$OUT/${pair#*:}.iconset"; mkdir -p "$set"
    for size in 16 32 128 256 512; do
      sips -z $size $size "art/${pair%%:*}.png" --out "$set/icon_${size}x${size}.png" >/dev/null
      sips -z $((size * 2)) $((size * 2)) "art/${pair%%:*}.png" --out "$set/icon_${size}x${size}@2x.png" >/dev/null
    done
    iconutil -c icns "$set" -o "$OUT/${pair#*:}.icns"
  done

  echo "== Choosing a signature"
  choose_signature

  echo "== Putting the app together"
  local app="$OUT/root/Applications/Gimbal.app"
  local inner door
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  cp "$OUT/Gimbal" "$app/Contents/MacOS/Gimbal"
  cp packaging/Agent-Info.plist "$app/Contents/Info.plist"
  cp "$OUT/Gimbal.icns" "$app/Contents/Resources/"
  cp packaging/update.sh "$app/Contents/Resources/"
  local plists=("$app/Contents/Info.plist") inners=()
  for one in Settings Parts Files Cargo Colors; do
    inner="$app/Contents/Helpers/Gimbal $one.app"
    mkdir -p "$inner/Contents/MacOS" "$inner/Contents/Resources"
    cp "$OUT/Gimbal $one" "$inner/Contents/MacOS/Gimbal $one"
    cp "packaging/$one-Info.plist" "$inner/Contents/Info.plist"
    if [ -e "$OUT/$one.icns" ]; then cp "$OUT/$one.icns" "$inner/Contents/Resources/Gimbal.icns"; else cp "$OUT/Gimbal.icns" "$inner/Contents/Resources/"; fi
    if [ "$one" = Cargo ]; then cp packaging/claude-made.pl "$inner/Contents/Resources/"; fi
    if [ "$one" = Parts ]; then
      cp packaging/ai-usage.pl "$inner/Contents/Resources/"
      # The small app that Cargo puts in Applications when you want that.
      door="$inner/Contents/Resources/Gimbal Cargo.app"
      mkdir -p "$door/Contents/MacOS" "$door/Contents/Resources"
      cp "$OUT/Cargo Door" "$door/Contents/MacOS/Gimbal Cargo"
      cp packaging/Door-Info.plist "$door/Contents/Info.plist"
      cp "$OUT/Cargo.icns" "$door/Contents/Resources/Gimbal.icns"
      plists+=("$door/Contents/Info.plist")
    fi
    plists+=("$inner/Contents/Info.plist"); inners+=("$inner")
  done
  local plist
  for plist in "${plists[@]}"; do
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" -c "Set :CFBundleVersion $VERSION" "$plist"
    if [ -n "$ADDRESS" ]; then /usr/libexec/PlistBuddy -c "Add :GimbalUpdateHost string $ADDRESS" "$plist"; fi
  done
  plutil -lint "${plists[@]}"
  xattr -cr "$app"
  codesign --force --timestamp=none "${SIGN[@]}" "$door"
  for inner in "${inners[@]}"; do codesign --force --timestamp=none "${SIGN[@]}" "$inner"; done
  codesign --force --timestamp=none "${SIGN[@]}" "$app"
  codesign --verify --deep --strict "$app"

  echo "== Making the installer"
  chmod +x packaging/scripts/*
  pkgbuild --analyze --root "$OUT/root" "$OUT/parts.plist" >/dev/null
  # Always install in Applications, also when another copy of the app exists somewhere.
  local row=0
  while /usr/libexec/PlistBuddy -c "Print :$row" "$OUT/parts.plist" >/dev/null 2>&1; do
    /usr/libexec/PlistBuddy -c "Set :$row:BundleIsRelocatable false" "$OUT/parts.plist" 2>/dev/null || true
    row=$((row + 1))
  done
  pkgbuild --root "$OUT/root" --component-plist "$OUT/parts.plist" --scripts packaging/scripts \
    --identifier local.gimbal.pkg --version "$VERSION" --install-location / --ownership recommended \
    "$OUT/Gimbal-component.pkg"
  sed "s/@VERSION@/$VERSION/; s/@ARCHS@/${ARCHS/ /,}/" packaging/distribution.xml > "$OUT/distribution.xml"
  productbuild --distribution "$OUT/distribution.xml" --resources packaging/resources \
    --package-path "$OUT" "$OUT/new.pkg"
  mv -f "$OUT/new.pkg" "$PKG"
  if [ -n "$PUBLIC" ]; then # what auto update fetches
    ditto -ck --keepParent "$app" "dist/Gimbal-$VERSION-Mac.zip"
    printf 'version=%s\nsha256=%s\nnotes=%s\n' "$VERSION" "$(shasum -a 256 "dist/Gimbal-$VERSION-Mac.zip" | cut -d' ' -f1)" "${NOTES:-}" > dist/update-mac.txt
  fi
  lipo -archs "$app/Contents/MacOS/Gimbal"
  du -sh "$app" "$PKG"
  echo "BUILD OK"
}

( work ) 2>&1 | tee "$LOG"
RESULT=${PIPESTATUS[0]}

if [ -n "$REPORT" ]; then
  if [ -d "$OUT/pictures" ]; then scp -qr ${GIMBAL_SSH:-} "$OUT/pictures" "$REPORT:gimbal/from-mac/"; fi
  if [ "$RESULT" -eq 0 ]; then scp -q ${GIMBAL_SSH:-} "$PKG" "$REPORT:gimbal/from-mac/"; fi
  # The log goes last: when it is there, everything is there.
  scp -q ${GIMBAL_SSH:-} "$LOG" "$REPORT:gimbal/from-mac/build.log" && echo "Sent the build log to $REPORT."
fi

if [ "$RESULT" -ne 0 ]; then
  echo; echo "The build stopped. The reason is above, and in $LOG"
  exit "$RESULT"
fi
[ -n "$QUIET" ] && exit 0
echo; echo "Done. Opening the installer: $PWD/$PKG"
open "$PKG"
