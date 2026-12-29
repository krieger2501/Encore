#!/bin/bash
# Takes a screenshot of every Watch screen, or lets both apps train together in a pair of simulators.
#
# Usage: scripts/try_watch.sh screens|together products.tgz folder-for-screenshots
set -euo pipefail

part=$1
products=$2
screens=$3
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

if [ "$part" = screens ]; then
  start "$watch"
  sim install "$watch" "$bundle/Watch/EncoreWatch.app"
  for example in start set rest done cardio intervals feeling machine offline; do
    launch "$watch" $app.watchkitapp -example "$example" || continue
    sleep 6
    shot "$watch" "watch-$example"
  done
  exit
fi

# The Watch first, and the iPhone only when it has calmed down. Any other order froze the machine.
start "$watch"
sim install "$watch" "$bundle/Watch/EncoreWatch.app"
launch "$watch" $app.watchkitapp -example start
sleep 60
start "$phone"
LIMIT=180 sim install "$phone" "$bundle"
launch "$phone" $app -inMemory -ready -AppleLanguages "(de)"
sleep 30
echo "$(date +%T) training together"
launch "$watch" $app.watchkitapp -tour

watch_log() {
  LIMIT=90 sim spawn "$1" log show --last 10m --style compact \
    --predicate "subsystem == '$app' AND category == 'Watch'" 2> /dev/null | cut -c1-190 | tail -40
}
for _ in $(seq 1 12); do
  sleep 20
  watch_log "$watch" > "$work/log" || true
  grep -q "tour done" "$work/log" && break
done
shot "$watch" watch-tour
shot "$phone" phone-tour
echo "== log Watch" && cat "$work/log"
echo "== log iPhone" && watch_log "$phone"
grep -q "tour done" "$work/log"
