#!/bin/zsh
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
rm -rf ios/build/dd/Build/Products/Debug-iphonesimulator/Gym.app
xcodebuild -project ios/Gym.xcodeproj -scheme Gym -sdk iphonesimulator -configuration Debug -derivedDataPath ios/build/dd CODE_SIGNING_ALLOWED=NO build
app="ios/build/dd/Build/Products/Debug-iphonesimulator/Gym.app"
test -f "$app/movement-atlas-v1.png"
test -f "$app/press-atlas-v1.png"
test ! -e "$app/web"
if grep -rq 'recovered-20' "$app"; then
  echo 'Personal history was staged in the iOS app' >&2
  exit 1
fi
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")" = 'dev.parth.gymjournal'
test "$(/usr/libexec/PlistBuddy -c 'Print :UIDeviceFamily:0' "$app/Info.plist")" = '1'
test "$(/usr/libexec/PlistBuddy -c 'Print :UISupportedInterfaceOrientations:0' "$app/Info.plist")" = 'UIInterfaceOrientationPortrait'
test "$(/usr/libexec/PlistBuddy -c 'Print :UILaunchStoryboardName' "$app/Info.plist")" = 'LaunchScreen'
test "$(/usr/libexec/PlistBuddy -c 'Print :ITSAppUsesNonExemptEncryption' "$app/Info.plist")" = 'false'
test -f "$app/PrivacyInfo.xcprivacy"
tests/native-core-check.sh
echo 'iOS build and native app checks passed'
