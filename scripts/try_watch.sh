#!/bin/bash
# Takes a screenshot of every Watch screen, without an iPhone.
#
# Usage: scripts/try_watch.sh products.tgz folder-for-screenshots
set -euo pipefail

products=$1
screens=$2
app=com.krieger2501.encore
mkdir -p "$screens" && work=$(mktemp -d) && tar -C "$work" -xzf "$products"
bundle=$(ls -d "$work"/*/Encore.app)

sudo xcode-select -s "$(ls -d /Applications/Xcode_27*.app | grep -vi beta | sort -V | tail -1)"
watch=$(xcrun simctl list devices available -j | python3 -c "
import json, sys
devices = json.load(sys.stdin)['devices'].items()
print([d['udid'] for system, found in devices if 'watchOS' in system for d in found if '46mm' in d['name']][-1])")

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

start "$watch"
sim install "$watch" "$bundle/Watch/EncoreWatch.app"
for example in start set rest done cardio intervals feeling machine offline; do
  launch "$watch" $app.watchkitapp -example "$example" || continue
  sleep 6
  shot "$watch" "watch-$example"
done
