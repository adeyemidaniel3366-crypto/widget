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
# Dump the accessibility tree to smoke/ui.xml. A failed dump leaves
# an older file on the device, so delete first and retry: acting on
# a stale tree means searching a screen that is no longer showing.
dump_ui_reported=""
dump_ui() {
  local tries=0
  while [ $tries -lt 3 ]; do
    tries=$((tries + 1))
    dev shell rm -f /sdcard/ui.xml
    rm -f smoke/ui.xml
    timeout 90 adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
    dev pull /sdcard/ui.xml smoke/ui.xml > /dev/null 2>&1
    [ -s smoke/ui.xml ] && return 0
    sleep 2
  done
  if [ -z "$dump_ui_reported" ]; then
    dump_ui_reported=1
    echo "::warning::SMOKE-DIAG dump gave up: $(timeout 20 adb shell uiautomator dump /sdcard/ui.xml 2>&1 | head -2 | tr '\n' ' ')" >&2
  fi
  return 1
}

where() {
  dump_ui
  python3 - "$@" <<'PY'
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
}

tap() {
  local xy=""
  for _ in 1 2 3 4 5; do
    xy=$(where "$@")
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

# Tap a label in a specific window package ("!" prefix = any other
# package). The pin dialog and the app behind it share button
# labels, so plain tap() can hit the wrong window's button.
tap_pkg() {
  local xy=""
  for _ in 1 2 3 4 5; do
    dump_ui
    xy=$(python3 - "$1" "$2" <<'PY'
import re, sys, xml.etree.ElementTree as ET
want, want_pkg = sys.argv[1], sys.argv[2]
try:
    nodes = list(ET.parse('smoke/ui.xml').iter('node'))
except Exception:
    sys.exit()
for n in nodes:
    label = n.get('content-desc') or n.get('text') or n.get('hint') or ''
    if label != want:
        continue
    pkg = n.get('package', '')
    if want_pkg.startswith('!'):
        if pkg == want_pkg[1:]:
            continue
    elif pkg != want_pkg:
        continue
    a, b, c, d = map(int, re.findall(r'\d+', n.get('bounds')))
    print((a + c) // 2, (b + d) // 2)
    break
PY
)
    [ -n "$xy" ] && break
    sleep 2
  done
  [ -n "$xy" ] || fail "could not find \"$1\" (package $2) on screen"
  # shellcheck disable=SC2086
  dev shell input tap $xy
  sleep 3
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
sleep 12
shot 6a-search
# The first result should be a public-domain photo whose page has a
# plain "Download" button; if the tap lands elsewhere (or the
# search was slow), back out and pick the first result again.
dl_xy=""
for _ in 1 2 3; do
  tap "Wallpaper by" prefix
  sleep 5
  shot 6b-public-domain
  dl_xy=$(where "Download")
  [ -n "$dl_xy" ] && break
  dev shell input keyevent KEYCODE_BACK
  sleep 3
done
if [ -z "$dl_xy" ]; then
  visible=$(grep -o ' \(text\|content-desc\)="[^"]\+"' smoke/ui.xml 2>/dev/null | tr '\n' ' ' | head -c 600)
  fail "could not find \"Download\" on screen; visible: $visible"
fi
# shellcheck disable=SC2086
dev shell input tap $dl_xy
sleep 3
alive "tapping Download"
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

# Android's widget list has one empty widget per size.
offered=$(dev shell dumpsys appwidget | grep -o "$pkg/$pkg\.[A-Za-z]*WidgetReceiver" | sort -u | wc -l)
echo "Android offers $offered widgets"
[ "$offered" -eq 3 ] || fail "Android offers $offered widgets, not 3"
placed() {
  dev shell dumpsys appwidget | tr -d '\r' > smoke/appwidget.txt
  sed -n '/^Widgets:/,/^Hosts:/p' smoke/appwidget.txt | grep -c "provider=.*$pkg\.$1WidgetReceiver"
}
on_screen() { echo "on screen: $(grep -o ' \(text\|content-desc\)="[^"]\+"' smoke/ui.xml | tr '\n' ' ')"; }

# A widget dropped from the picker (or pinned by the app) can land on
# a neighbouring home-screen page, and only the visible page reaches
# the accessibility tree. Sweep both ways until the label shows up;
# arguments are where()'s. Prints the coordinates when found.
# Tap a placed widget open by probing: the accessibility tree can
# stop answering after a pin followed by a force-stop, so tap a
# grid on each home-screen page instead and keep the tap that
# brings this app forward showing the editor ("Change widget").
tap_placed_widget() {
  local w="" h="" x="" y="" page="" poll=""
  read -r w h <<< "$(dev shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1 | tr x ' ')"
  [ -n "$w" ] || { w=1080; h=2400; }
  for page in 1 2 3; do
    for y in $((h / 5)) $((h * 2 / 5)) $((h * 3 / 5)) $((h * 4 / 5)); do
      for x in $((w / 4)) $((w / 2)) $((w * 3 / 4)); do
        dev shell input tap "$x" "$y"
        poll=""
        for _ in 1 2 3; do
          sleep 2
          if front | grep -q "$pkg"; then poll=ours; break; fi
        done
        if [ "$poll" = ours ]; then
          # Our app came forward: is it the widget's editor?
          for _ in 1 2 3 4 5; do
            [ -n "$(where "Change widget")" ] && return 0
            sleep 2
          done
          echo "::warning::SMOKE-DIAG grid tap at $x,$y opened the app but no editor; resuming"
          dev shell input keyevent KEYCODE_HOME
          sleep 2
          continue
        fi
        front | grep -qi launcher || dev shell input keyevent KEYCODE_HOME
        sleep 1
      done
    done
    dev shell input swipe $((w * 4 / 5)) $((h / 2)) $((w / 5)) $((h / 2)) 300
    sleep 2
  done
  return 1
}

# Like sweep_to_label but logs what each page shows (for the placed
# Wide widget, whose face texts depend on what the app pinned).
# Diagnostics go to stderr so they reach the job log as annotations.
sweep_report() {
  local xy="" i
  for i in 1 2 3 4 5 6 7 8 9 10; do
    xy=$(where "Wide widget" prefix)
    python3 - <<'PY' >&2
import re, xml.etree.ElementTree as ET
try:
    nodes = list(ET.parse('smoke/ui.xml').iter('node'))
except Exception:
    print('::warning::SMOKE-DIAG unparseable dump')
    raise SystemExit
texts = []
big = None
for n in nodes:
    label = n.get('content-desc') or n.get('text') or ''
    if label:
        texts.append(label)
    if n.get('clickable') == 'true':
        a, b, c, d = map(int, re.findall(r'\d+', n.get('bounds') or '0,0,0,0'))
        area = (c - a) * (d - b)
        if big is None or area > big[0]:
            big = (area, (a, b, c, d), label[:40])
print(f"::warning::SMOKE-DIAG texts={texts[:12]}")
print(f"::warning::SMOKE-DIAG biggest_clickable={big}")
PY
    echo "::warning::SMOKE-DIAG step=$i xy=[$xy] md5=$(md5sum smoke/ui.xml 2>/dev/null | cut -d' ' -f1) front=[$(front)]" >&2
    [ -n "$xy" ] && { echo "$xy"; return 0; }
    if [ "$i" -lt 5 ]; then
      dev shell input swipe 900 1200 300 1200 300
    else
      dev shell input swipe 300 1200 900 1200 300
    fi
    sleep 2
  done
  return 1
}

sweep_to_label() {
  local xy="" i
  xy=$(where "$@")
  [ -n "$xy" ] && { echo "$xy"; return 0; }
  for i in 1 2 3; do
    dev shell input swipe 900 1200 300 1200 300
    sleep 2
    xy=$(where "$@")
    if [ -n "$xy" ]; then echo "$xy"; return 0; fi
  done
  for i in 1 2 3 4 5 6; do
    dev shell input swipe 300 1200 900 1200 300
    sleep 2
    xy=$(where "$@")
    if [ -n "$xy" ]; then echo "$xy"; return 0; fi
  done
  return 1
}

# Drag the small one from the launcher's list. It arrives blank, and
# tapping it asks what to show.
dev shell input keyevent KEYCODE_HOME
sleep 4
dev shell input swipe 540 1000 540 1000 1500
sleep 2
tap "Widgets"
sleep 3
shot 8a-widget-list
on_screen
# The picker lists apps alphabetically and only visible rows reach
# the accessibility tree, so scroll until "Material 0" is well on
# screen: a row peeking in at the bottom edge has its centre off
# screen (the tap misses) and its widgets expand below the fold.
screen_h=$(dev shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1 | cut -dx -f2)
[ -n "$screen_h" ] || screen_h=2400
material_xy=""
for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
  material_xy=$(where "Material 0" prefix)
  if [ -n "$material_xy" ]; then
    read -r mx my <<< "$material_xy"
    [ "$my" -lt $((screen_h * 2 / 3)) ] && break
    material_xy=""
  fi
  dev shell input swipe 540 1600 540 900 300
  sleep 2
done
if [ -z "$material_xy" ]; then
  visible=$(grep -o ' \(text\|content-desc\)="[^"]\+"' smoke/ui.xml | tr '\n' ' ' | head -c 600)
  fail "could not find \"Material 0\" in the widget list; visible: $visible"
fi
# The list may still be flinging from the last swipe: let it settle
# and take fresh coordinates before tapping.
sleep 2
fresh_xy=$(where "Material 0" prefix)
[ -n "$fresh_xy" ] && material_xy=$fresh_xy
# shellcheck disable=SC2086
dev shell input tap $material_xy
sleep 3
shot 8b-three-sizes
on_screen
x=""; y=""
for _ in 1 2 3 4 5 6; do
  read -r x y <<< "$(where "Small widget" prefix)"
  [ -n "$x" ] && break
  dev shell input swipe 540 1600 540 1000 300
  sleep 2
done
if [ -z "$x" ]; then
  visible=$(grep -o ' \(text\|content-desc\)="[^"]\+"' smoke/ui.xml | tr '\n' ' ' | head -c 600)
  fail "the small widget is not in the list; visible: $visible"
fi
dev shell input draganddrop "$x" $((y - 150)) 540 900 3000
sleep 5
shot 8c-blank-widget
on_screen
[ "$(placed Small)" -ge 1 ] || fail "the blank widget was not placed"
xy=$(sweep_to_label "Tap to choose a widget")
if [ -z "$xy" ]; then
  visible=$(grep -o ' \(text\|content-desc\)="[^"]\+"' smoke/ui.xml | tr '\n' ' ' | head -c 600)
  fail "could not find the blank widget on any page; visible: $visible"
fi
# shellcheck disable=SC2086
dev shell input tap $xy
sleep 4
alive "tapping the blank widget"
shot 8d-chooser
where "Choose a widget" > /dev/null
on_screen
tap "Use"
sleep 3
shot 8e-chosen
[ -n "$(where "Change widget")" ] || fail "the chosen widget did not open"
dev shell input keyevent KEYCODE_HOME
sleep 5
shot 8f-filled
[ -z "$(where "Tap to choose a widget")" ] || fail "the widget is still blank"
on_screen

# From the app's own button it arrives filled in.
dev shell am start -W -n "$pkg/.MainActivity"
sleep 4
dev shell am force-stop "$pkg"
dev shell am start -W -n "$pkg/.MainActivity"
sleep 8
tap "Add"
tap_pkg "Add to home screen" "$pkg"
# The launcher answers with a dialog of its own, whose button has the
# same name as the app's: wait until it is the one on screen, then
# confirm in that window (not the app's button behind it).
for _ in 1 2 3 4 5 6; do
  where "Add to home screen" > /dev/null
  grep -q "launcher" smoke/ui.xml && break
  sleep 3
done
shot 9-pin-dialog
on_screen
tap_pkg "Add to home screen" "!$pkg"
for _ in 1 2 3 4 5; do
  where "Add to home screen" > /dev/null
  grep -q "Place it, then tap it to choose" smoke/ui.xml || break
  tap_pkg "Add to home screen" "!$pkg"
done
where "Add to home screen" > /dev/null
if grep -q "Place it, then tap it to choose" smoke/ui.xml; then
  visible=$(grep -o ' \(text\|content-desc\)="[^"]\+"' smoke/ui.xml | tr '\n' ' ' | head -c 600)
  fail "the pin dialog would not confirm; visible: $visible"
fi
dev shell input keyevent KEYCODE_HOME
sleep 8
# The app opens the editor when its pin lands, and that can arrive
# after the HOME press above: wait until the launcher is in front.
for _ in 1 2 3 4 5 6; do
  front | grep -q "$pkg" || break
  dev shell input keyevent KEYCODE_HOME
  sleep 2
done
echo "::warning::SMOKE-DIAG after-home front=[$(front)]"
shot 10-home-screen
[ "$(placed Wide)" -ge 1 ] || fail "the widget did not land on the home screen"
[ -z "$(where "Tap to choose a widget")" ] || fail "the widget added by the app is blank"

# Tapping it with the app closed opens the one that was tapped.
# (force-stop, not kill: kill leaves a foreground process alone.)
dev shell am force-stop "$pkg"
sleep 2
echo "::warning::SMOKE-DIAG after-force-stop front=[$(front)] pidof=[$(dev shell pidof "$pkg")]"
on_screen
echo "app running: $(dev shell pidof "$pkg")"
tap_placed_widget || fail "could not tap the placed widget open"
sleep 6
shot 11-tapped-widget
on_screen
alive "tapping the placed widget"
# Cold start after the kill: give the editor a while to appear.
changed=""
for _ in 1 2 3 4 5 6; do
  changed=$(where "Change widget")
  [ -n "$changed" ] && break
  sleep 3
done
if [ -z "$changed" ]; then
  visible=$(grep -o ' \(text\|content-desc\)="[^"]\+"' smoke/ui.xml | tr '\n' ' ' | head -c 600)
  fail "the tapped widget did not open; visible: $visible"
fi

dev logcat -d > smoke/logcat.txt
grep -q "FATAL EXCEPTION" smoke/logcat.txt && fail "a fatal exception was logged"
grep "E flutter" smoke/logcat.txt | head -20 |
  while IFS= read -r line; do echo "::warning::SMOKE $line"; done
echo "Smoke test passed"
