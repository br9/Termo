#!/bin/zsh
# Builds Termo.app into ./build with SwiftPM and signs it ad hoc.
#
#   Scripts/build.sh           build only
#   Scripts/build.sh install   also copy to /Applications and relaunch
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --arch arm64
bin=$(swift build -c release --arch arm64 --show-bin-path)

app=build/Termo.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/Info.plist "$app/Contents/"
cp -R Resources/AppIcon.icns Resources/en.lproj Resources/tr.lproj "$app/Contents/Resources/"
cp "$bin/Termo" "$app/Contents/MacOS/"
cp "$bin/termo-fan" "$app/Contents/Resources/"
codesign --force --sign - "$app/Contents/Resources/termo-fan"
codesign --force --sign - "$app"
echo "Built $app"

if [[ "${1:-}" == install ]]; then
  if pid=$(pgrep -x Termo); then
    osascript -e 'quit app "Termo"' || kill "$pid"
    while pgrep -x Termo >/dev/null; do sleep 0.2; done
  fi
  rm -rf /Applications/Termo.app
  cp -R "$app" /Applications/
  open /Applications/Termo.app
  echo "Installed /Applications/Termo.app"
fi
