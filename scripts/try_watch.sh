#!/bin/bash
# Takes a screenshot of every Watch screen, then lets both apps train together in a pair of simulators.
#
# Usage: scripts/try_watch.sh products.tgz folder-for-screenshots
set -euo pipefail

products=$1
screens=$2
app=com.krieger2501.encore
mkdir -p "$screens" && work=$(mktemp -d) && tar -C "$work" -xzf "$products"
bundle=$(ls -d "$work"/*/Encore.app)

sudo xcode-select -s "$(ls -d /Applications/Xcode_27*.app | grep -vi beta | sort -V | tail -1)"
device() { xcrun simctl list devices available -j | python3 -c "
import json, sys
found = [d['udid'] for system, all in json.load(sys.stdin)['devices'].items() if '$1' in system for d in all if '$2' in d['name']]
print(found[-1] if found else '')"; }
phone=$(device iOS "iPhone 17")
watch=$(device watchOS 46mm)
echo "iPhone $phone, Watch $watch"
[ -n "$watch" ] || { xcrun simctl list runtimes; xcrun simctl list devices available; exit 1; }
xcrun simctl pair "$watch" "$phone" || xcrun simctl list pairs

# Coding agents can read logs but not the artifact storage.
shot() {
  xcrun simctl io "$1" screenshot "$screens/$2.png" > /dev/null 2>&1
  sips -Z 700 -s format jpeg -s formatOptions 60 "$screens/$2.png" --out "$work/small.jpg" > /dev/null
  echo "SCREEN $2 $(base64 -i "$work/small.jpg" | tr -d '\n')"
}

xcrun simctl boot "$phone"
xcrun simctl boot "$watch"
xcrun simctl bootstatus "$phone" -b > /dev/null
xcrun simctl bootstatus "$watch" -b > /dev/null
xcrun simctl install "$phone" "$bundle"
xcrun simctl install "$watch" "$bundle/Watch/EncoreWatch.app"

for example in start set rest done cardio intervals feeling machine offline; do
  xcrun simctl launch --terminate-running-process "$watch" $app.watchkitapp -example "$example" > /dev/null
  sleep 6
  shot "$watch" "watch-$example"
done

xcrun simctl launch "$phone" $app -inMemory -ready -AppleLanguages "(de)" > /dev/null
sleep 15
xcrun simctl launch --terminate-running-process "$watch" $app.watchkitapp -tour > /dev/null
sleep 40
shot "$watch" watch-tour
shot "$phone" phone-tour
for each in "$phone" "$watch"; do
  echo "== log $each"
  xcrun simctl spawn "$each" log show --last 3m --style compact --predicate "subsystem == '$app' AND category == 'Watch'" | cut -c1-160 | tail -30
done
