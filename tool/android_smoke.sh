#!/usr/bin/env bash
# Installs the APK on a running emulator, walks the main screens and
# fails if the app crashes. Screenshots land in smoke/, and small copies
# are printed to the log between SHOT markers.
# Usage: tool/android_smoke.sh path/to/app.apk
set -uo pipefail
apk=$1
pkg=com.example.widget
mkdir -p smoke

# Never wait on a device that has gone away.
dev() { timeout 40 adb "$@"; }

shot() {
  dev exec-out screencap -p > "smoke/$1.png" || return 0
  if command -v convert > /dev/null; then
    echo "SHOT-BEGIN $1"
    convert "smoke/$1.png" -resize 360x -quality 55 jpg:- | base64 -w 4000
    echo "SHOT-END $1"
  fi
}

fail() {
  echo "::error::SMOKE $1"
  dev logcat -d > smoke/logcat.txt
  grep -E "AndroidRuntime|FATAL|F DEBUG|E flutter|Killing .*$pkg|has died" smoke/logcat.txt |
    tail -40 | while IFS= read -r line; do echo "::error::SMOKE $line"; done
  shot failure
  exit 1
}

alive() {
  [ "$(timeout 15 adb get-state 2> /dev/null)" = device ] ||
    fail "the emulator itself went away after: $1"
  dev shell pidof "$pkg" > /dev/null || fail "the app died after: $1"
  echo "ok: $1"
}

# A slow emulator can cover the app with "Pixel Launcher isn't
# responding". Close that, but never one about this app.
dismiss_other_app() {
  grep -q "isn't responding\|isn&apos;t responding" smoke/ui.xml 2> /dev/null || return 0
  grep -q "Material 0 isn" smoke/ui.xml && return 0
  echo "closing another app's not-responding dialog"
  local close_at
  close_at=$(python3 -c "
import re, xml.etree.ElementTree as ET
for n in ET.parse('smoke/ui.xml').iter('node'):
    if n.get('text') == 'Close app':
        a, b, c, d = map(int, re.findall(r'\d+', n.get('bounds')))
        print((a + c) // 2, (b + d) // 2)
")
  # shellcheck disable=SC2086
  [ -n "$close_at" ] && dev shell input tap $close_at
  sleep 3
}

# Flutter publishes its labels to the accessibility tree, which
# uiautomator can read; tap the middle of the first match.
# With a second argument, a label that only starts like that will do.
# "EditText" finds a text field: its hint is not in the dump.
tap() {
  local xy=""
  for _ in 1 2 3 4 5; do
    dev shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
    dev pull /sdcard/ui.xml smoke/ui.xml > /dev/null 2>&1
    xy=$(python3 - "$@" <<'PY'
import re, sys, xml.etree.ElementTree as ET
want = sys.argv[1]
try:
    nodes = list(ET.parse('smoke/ui.xml').iter('node'))
except Exception:
    sys.exit()
for n in nodes:
    label = n.get('content-desc') or n.get('text') or n.get('hint') or ''
    if n.get('class', '').endswith('.' + want) or label == want or label.startswith((want + '\n', want + '. ')) or (
            len(sys.argv) > 2 and label.startswith(want)):
        a, b, c, d = map(int, re.findall(r'\d+', n.get('bounds')))
        print((a + c) // 2, (b + d) // 2)
        break
PY
)
    [ -n "$xy" ] && break
    dismiss_other_app
    alive "looking for $1"
    sleep 2
  done
  [ -n "$xy" ] || fail "could not find \"$1\" on screen"
  # shellcheck disable=SC2086
  dev shell input tap $xy
  sleep 3
  alive "tapping $1"
}

scroll() {
  dev shell input swipe 500 1800 500 400 400
  sleep 3
  alive "scrolling"
}

timeout 120 adb install -r "$apk" || fail "install failed"
for p in READ_CALENDAR ACCESS_COARSE_LOCATION ACTIVITY_RECOGNITION; do
  dev shell pm grant "$pkg" "android.permission.$p"
done
dev shell cmd notification allow_listener "$pkg/$pkg.MediaNotificationListener"
dev logcat -c
dev shell am start -W -n "$pkg/.MainActivity" || fail "did not start"
sleep 12
alive "launch"
tap "Skip"
shot 1-widgets
for i in 2 3 4 5; do
  scroll
  shot "$i-widgets"
done
tap "Wallpapers"
shot 6-photos
tap "Videos"
sleep 5
shot 6-videos
# The first clip; its label changes with what is popular.
dev shell input tap 280 1000
sleep 10
shot 6-video-playing
alive "playing a video"
dev shell input keyevent KEYCODE_BACK
sleep 2

# A public domain photo is saved and set by the app itself. This search
# starts with one from 2013.
front() { dev shell dumpsys activity activities | grep -m1 -i "topResumedActivity"; }
wallpaper_id() { dev shell dumpsys wallpaper | tr -d '\r' | grep -o "id=[0-9]*" | head -1; }
tap "Photos"
tap "EditText"
dev shell input text "typewriter%santique"
dev shell input keyevent KEYCODE_ENTER
sleep 8
shot 6a-search
tap "Wallpaper by" prefix
sleep 5
shot 6b-public-domain
tap "Download"
sleep 6
saved=$(dev shell ls "/sdcard/Pictures/Material\ 0" | tr -d '\r')
echo "saved: $saved"
[[ $saved == *pixabay-*.jpg* ]] || fail "the photo was not saved"
before=$(wallpaper_id)
tap "Set as wallpaper"
tap "Both"
sleep 8
shot 6c-after-setting
echo "wallpaper $before -> $(wallpaper_id)"
[ "$(wallpaper_id)" != "$before" ] || fail "the wallpaper did not change"

# Any other photo is downloaded on Pixabay, then set from the gallery.
dev shell am force-stop "$pkg"
dev shell am start -W -n "$pkg/.MainActivity"
sleep 8
tap "Wallpapers"
sleep 4
tap "Wallpaper by" prefix
sleep 4
shot 6d-newer-photo
tap "Download from Pixabay"
echo "browser: $(front)"
front | grep -q "$pkg" && fail "Pixabay did not open"
dev shell am start -n "$pkg/.MainActivity"
sleep 4
before=$(wallpaper_id)
tap "Set as wallpaper"
sleep 4
shot 6e-picker
tap "Photo taken" prefix
sleep 3
tap "Home screen"
sleep 8
echo "wallpaper $before -> $(wallpaper_id)"
[ "$(wallpaper_id)" != "$before" ] || fail "the picked wallpaper was not set"

# The Search Bar's box sends what is typed to a browser.
dev shell am start -W -n "$pkg/.SearchActivity" -a com.example.widget.action.SEARCH
sleep 4
tap "EditText"
shot 6f-search-box
dev shell input text "material%sdesign"
dev shell input keyevent KEYCODE_ENTER
sleep 6
echo "search: $(front)"
front | grep -q "$pkg" && fail "the search did not open a browser"
dev shell am force-stop "$pkg"
dev shell am start -W -n "$pkg/.MainActivity"
sleep 8
tap "My widgets"
tap "Settings"
shot 6-settings
tap "Translucent"
shot 7-translucent-settings
tap "Widgets"
shot 8-translucent-widgets

# Android must offer every widget, and one must really land on the
# home screen from the app's own button.
offered=$(dev shell dumpsys appwidget | grep -o "$pkg/$pkg\.[A-Za-z]*WidgetReceiver" | sort -u | wc -l)
echo "Android offers $offered widgets"
[ "$offered" -eq 25 ] || fail "Android offers $offered widgets, not 25"
tap "Add"
tap "Add to home screen"
# The launcher answers with a dialog of its own, whose button has the
# same name as the app's: wait until it is the one on screen.
for _ in 1 2 3 4 5 6; do
  dev shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  dev pull /sdcard/ui.xml smoke/ui.xml > /dev/null 2>&1
  grep -q "launcher" smoke/ui.xml && break
  sleep 3
done
shot 9-pin-dialog
echo "on screen: $(grep -o ' text="[^"]\+"' smoke/ui.xml | tr '\n' ' ')"
tap "Add to home screen"
dev shell input keyevent KEYCODE_HOME
sleep 8
shot 10-home-screen
dev shell dumpsys appwidget | tr -d '\r' > smoke/appwidget.txt
placed=$(sed -n '/^Widgets:/,/^Hosts:/p' smoke/appwidget.txt)
echo "$placed" | head -40
# Whichever design was on screen when "Add" was tapped.
echo "$placed" | grep -q "provider=.*$pkg\.[A-Za-z]*WidgetReceiver" ||
  fail "the widget did not land on the home screen"

dev logcat -d > smoke/logcat.txt
grep -q "FATAL EXCEPTION" smoke/logcat.txt && fail "a fatal exception was logged"
grep "E flutter" smoke/logcat.txt | head -20 |
  while IFS= read -r line; do echo "::warning::SMOKE $line"; done
echo "Smoke test passed"
