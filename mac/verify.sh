#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
rm -rf "$root/build/dd/Build/Products/Release/Gym.app"
xcodebuild -project mac/Gym.xcodeproj -scheme Gym -configuration Release -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build

resources="$root/build/dd/Build/Products/Release/Gym.app/Contents/Resources"
info="$root/build/dd/Build/Products/Release/Gym.app/Contents/Info.plist"
test -f "$resources/movement-atlas-v1.png"
test -f "$resources/press-atlas-v1.png"
test ! -e "$resources/web"
test -f "$resources/Assets.car"
test -f "$resources/PrivacyInfo.xcprivacy"
[ "$(plutil -extract CFBundleIdentifier raw "$info")" = dev.parth.gymjournal ]
[ "$(plutil -extract LSMinimumSystemVersion raw "$info")" = 14.0 ]
[ "$(plutil -extract ITSAppUsesNonExemptEncryption raw "$info")" = false ]
[ "$(plutil -extract NSPrivacyTracking raw "$resources/PrivacyInfo.xcprivacy")" = false ]
if grep -rq 'recovered-20' "$root/build/dd/Build/Products/Release/Gym.app"; then
 echo 'Personal history marker found in built app' >&2
 exit 1
fi
tests/native-core-check.sh
