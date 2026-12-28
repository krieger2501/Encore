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

# Simulators hang now and then. Without a limit the whole run would, and its log would be lost.
sim() { perl -e 'alarm shift; exec @ARGV' "${LIMIT:-60}" xcrun simctl "$@"; }

# Coding agents can read logs but not the artifact storage.
shot() {
  sim io "$1" screenshot "$screens/$2.png" > /dev/null 2>&1 || { echo "no screenshot of $2"; return 0; }
  sips -Z 700 -s format jpeg -s formatOptions 60 "$screens/$2.png" --out "$work/small.jpg" > /dev/null
  echo "SCREEN $2 $(base64 -i "$work/small.jpg" | tr -d '\n')"
}

start() {
  echo "$(date +%T) starting $1"
  sim boot "$1" && LIMIT=300 sim bootstatus "$1" -b > /dev/null
}

launch() {
  for _ in 1 2 3 4; do
    sim launch --terminate-running-process "$@" > /dev/null && return
    sleep 10
  done
  echo "$(date +%T) could not start $2"
  return 1
}

# Both take minutes to start, so they do it at the same time.
start "$phone" &
start "$watch"
sim install "$watch" "$bundle/Watch/EncoreWatch.app"
for example in start set rest done cardio intervals feeling machine offline; do
  launch "$watch" $app.watchkitapp -example "$example" || continue
  sleep 6
  shot "$watch" "watch-$example"
done

# The iPhone comes later: it installs the Watch app once more, and nothing starts there meanwhile.
wait
LIMIT=180 sim install "$phone" "$bundle"
launch "$phone" $app -inMemory -ready -AppleLanguages "(de)"
sleep 45
echo "$(date +%T) training together" && sim list pairs | grep -A2 "$(sim list pairs | grep -B1 "$watch" | head -1 | cut -c1-36)"
launch "$watch" $app.watchkitapp -tour
for _ in $(seq 1 20); do
  sleep 15
  LIMIT=60 sim spawn "$watch" log show --last 5m --style compact --predicate "subsystem == '$app' AND category == 'Watch'" > "$work/log" 2> /dev/null || true
  grep -q "tour done" "$work/log" && break
done
shot "$watch" watch-tour
shot "$phone" phone-tour
for each in "$phone" "$watch"; do
  echo "== log $each"
  LIMIT=120 sim spawn "$each" log show --last 10m --style compact --predicate "subsystem == '$app' AND category == 'Watch'" | cut -c1-160 | tail -30
done
