#!/usr/bin/env bash
# TEMPORARY: finds what kills the emulator when Widgets opens in
# Translucent mode. Usage: translucent_debug.sh app.apk on|off
set -uo pipefail
apk=$1 window_blur=$2
pkg=com.example.widget
mkdir -p debug
dev() { timeout 30 adb "$@"; }
say() { echo "DBG $(date +%T) $*"; }
host() {
  local p; p=$(pgrep -f 'qemu-system' | head -1)
  say "host free=$(free -m | awk '/Mem/{print $7}')MB qemu=${p:-GONE} rss=$(awk '/VmRSS/{print int($2/1024)}' "/proc/${p:-0}/status" 2>/dev/null)MB cpu=$(ps -o %cpu= -p "${p:-0}" 2>/dev/null)"
}
shot() {
  dev exec-out screencap -p > "debug/$1.png" || { say "no screenshot $1"; return; }
  echo "SHOT-BEGIN $1"; convert "debug/$1.png" -resize 300x -quality 50 jpg:- | base64 -w 4000; echo "SHOT-END $1"
}
finish() {
  say "RESULT $1"
  kill "$logger" 2>/dev/null
  echo "LOGCAT-BEGIN"
  grep -vE "GmsCore|Finsky|gms|chatty" debug/logcat.txt | tail -150 | cut -c1-260
  echo "LOGCAT-END"
  sudo dmesg | tail -15 | sed 's/^/DMESG /'
  exit 0
}
gone() { ! pgrep -f 'qemu-system' > /dev/null || [ "$(timeout 15 adb get-state 2>/dev/null)" != device ]; }
watch_for() { # seconds, label
  for _ in $(seq 1 $(($1 / 3))); do
    host
    gone && { sleep 5; host; finish "emulator lost during: $2"; }
    timeout 15 adb shell pidof "$pkg" > /dev/null || finish "app gone during: $2"
    sleep 3
  done
  say "ok $2"
}
# A slow emulator can cover the app with "Pixel Launcher isn't
# responding". Close that, but never one about this app.
dismiss_other_app() {
  grep -q "isn't responding\|isn&apos;t responding" debug/ui.xml 2> /dev/null || return 0
  grep -q "Material 0 isn" debug/ui.xml && return 0
  echo "closing another app's not-responding dialog"
  local wait_at
  wait_at=$(python3 -c "
import re, xml.etree.ElementTree as ET
for n in ET.parse('debug/ui.xml').iter('node'):
    if n.get('text') == 'Wait':
        a, b, c, d = map(int, re.findall(r'\d+', n.get('bounds')))
        print((a + c) // 2, (b + d) // 2)
")
  # shellcheck disable=SC2086
  [ -n "$wait_at" ] && dev shell input tap $wait_at
  sleep 3
}

tap() {
  local xy
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    dev shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
    dev pull /sdcard/ui.xml debug/ui.xml > /dev/null 2>&1
    xy=$(python3 - "$1" <<'PY'
import re, sys, xml.etree.ElementTree as ET
want = sys.argv[1]
try:
    nodes = list(ET.parse('debug/ui.xml').iter('node'))
except Exception:
    sys.exit()
for n in nodes:
    label = n.get('content-desc') or n.get('text') or ''
    if label == want or label.startswith((want + '\n', want + '. ')):
        a, b, c, d = map(int, re.findall(r'\d+', n.get('bounds')))
        print((a + c) // 2, (b + d) // 2)
        break
PY
)
    [ -n "$xy" ] && break
    dismiss_other_app
    gone && finish "emulator lost looking for: $1"
    sleep 2
  done
  if [ -z "$xy" ]; then
    say "focus: $(dev shell dumpsys window | grep mCurrentFocus)"
    say "labels: $(grep -oE '(content-desc|text)="[^"]+"' debug/ui.xml | head -30 | tr '\n' ' ')"
    shot stuck
    finish "could not find $1"
  fi
  say "tap $1 at $xy"
  # shellcheck disable=SC2086
  dev shell input tap $xy
}
[ "$window_blur" = off ] && dev shell settings put global disable_window_blurs 1
dev install -r "$apk" || { sleep 5; timeout 120 adb install -r "$apk"; }
for p in READ_CALENDAR ACCESS_COARSE_LOCATION ACTIVITY_RECOGNITION; do
  dev shell pm grant "$pkg" "android.permission.$p"
done
dev shell cmd notification allow_listener "$pkg/$pkg.MediaNotificationListener"
dev logcat -c
adb logcat > debug/logcat.txt & logger=$!
dev shell am start -W -n "$pkg/.MainActivity"
sleep 15
say "blur: $(dev shell dumpsys SurfaceFlinger | grep -iE 'blur' | grep -v backgroundBlurRadius=0 | head -5 | tr '\n' ';')"
tap "Skip"; watch_for 6 "gallery, normal"
tap "Settings"; watch_for 6 "settings, normal"
tap "Translucent"; watch_for 15 "settings, translucent"; shot settings
tap "Widgets"; watch_for 30 "gallery, translucent"; shot gallery
for i in 1 2 3; do
  dev shell input swipe 500 1800 500 400 400; watch_for 9 "gallery scroll $i"; shot "scroll$i"
done
finish "survived"
