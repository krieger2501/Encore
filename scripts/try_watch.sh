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
# Every runner has pairs already, and a Watch belongs to one iPhone only.
read -r phone watch < <(xcrun simctl list pairs -j | python3 -c "
import json, sys
pairs = json.load(sys.stdin)['pairs'].values()
print(next(p['phone']['udid'] + ' ' + p['watch']['udid'] for p in pairs if '46mm' in p['watch']['name']))")
echo "iPhone $phone, Watch $watch"

# Coding agents can read logs but not the artifact storage.
shot() {
  xcrun simctl io "$1" screenshot "$screens/$2.png" > /dev/null 2>&1
  sips -Z 700 -s format jpeg -s formatOptions 60 "$screens/$2.png" --out "$work/small.jpg" > /dev/null
  echo "SCREEN $2 $(base64 -i "$work/small.jpg" | tr -d '\n')"
}

# The iPhone installs the Watch app as well, and for a moment nothing starts then.
launch() {
  for _ in 1 2 3 4 5 6; do
    xcrun simctl launch --terminate-running-process "$@" > /dev/null && return
    sleep 10
  done
  return 1
}

xcrun simctl boot "$phone"
xcrun simctl boot "$watch"
xcrun simctl bootstatus "$phone" -b > /dev/null
xcrun simctl bootstatus "$watch" -b > /dev/null
xcrun simctl install "$phone" "$bundle"
xcrun simctl install "$watch" "$bundle/Watch/EncoreWatch.app"

for example in start set rest done cardio intervals feeling machine offline; do
  launch "$watch" $app.watchkitapp -example "$example"
  sleep 6
  shot "$watch" "watch-$example"
done

launch "$phone" $app -inMemory -ready -AppleLanguages "(de)"
sleep 15
launch "$watch" $app.watchkitapp -tour
sleep 75
xcrun simctl list pairs
shot "$watch" watch-tour
shot "$phone" phone-tour
for each in "$phone" "$watch"; do
  echo "== log $each"
  xcrun simctl spawn "$each" log show --last 5m --style compact --predicate "subsystem == '$app' AND category == 'Watch'" | cut -c1-160 | tail -30
done
