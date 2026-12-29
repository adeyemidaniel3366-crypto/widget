#!/usr/bin/env bash
# Installs the APK on a running emulator, walks the main screens and
# fails if the app crashes. Screenshots land in smoke/.
# Usage: tool/android_smoke.sh path/to/app.apk
set -uo pipefail
apk=$1
pkg=com.example.widget
mkdir -p smoke

shot() { adb exec-out screencap -p > "smoke/$1.png"; }

fail() {
  echo "::error::SMOKE $1"
  adb logcat -d | grep -E "AndroidRuntime|FATAL|flutter" | tail -40 |
    while IFS= read -r line; do echo "::error::SMOKE $line"; done
  shot failure
  exit 1
}

alive() { adb shell pidof "$pkg" > /dev/null || fail "app is not running after: $1"; }

# Flutter publishes its labels to the accessibility tree, which
# uiautomator can read; tap the middle of the first match.
tap() {
  local xy=""
  for _ in 1 2 3 4 5; do
    adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
    adb pull /sdcard/ui.xml smoke/ui.xml > /dev/null 2>&1
    xy=$(python3 - "$1" <<'PY'
import re, sys, xml.etree.ElementTree as ET
want = sys.argv[1]
try:
    nodes = list(ET.parse('smoke/ui.xml').iter('node'))
except Exception:
    sys.exit()
for n in nodes:
    label = n.get('content-desc') or n.get('text') or ''
    if label == want or label.startswith(want):
        a, b, c, d = map(int, re.findall(r'\d+', n.get('bounds')))
        print((a + c) // 2, (b + d) // 2)
        break
PY
)
    [ -n "$xy" ] && break
    sleep 2
  done
  [ -n "$xy" ] || fail "could not find \"$1\" on screen"
  # shellcheck disable=SC2086
  adb shell input tap $xy
  sleep 3
  alive "tapping $1"
}

adb install -r "$apk" || fail "install failed"
for p in READ_CALENDAR ACCESS_COARSE_LOCATION ACTIVITY_RECOGNITION; do
  adb shell pm grant "$pkg" "android.permission.$p"
done
adb shell cmd notification allow_listener "$pkg/$pkg.MediaNotificationListener"
adb logcat -c
adb shell am start -W -n "$pkg/.MainActivity" || fail "did not start"
sleep 12
alive "launch"
shot 1-onboarding
tap "Skip"
shot 2-widgets
adb shell input swipe 500 1800 500 500 400
sleep 3
shot 3-widgets-scrolled
tap "Settings"
tap "Translucent"
sleep 2
shot 4-translucent-settings
tap "Widgets"
shot 5-translucent-widgets
adb shell input swipe 500 1800 500 300 400
sleep 3
shot 6-translucent-scrolled
tap "My widgets"
tap "Wallpapers"
alive "walking the tabs"
adb logcat -d | grep -q "FATAL EXCEPTION" && fail "a fatal exception was logged"
adb logcat -d | grep -E " E/flutter|E flutter" | head -20 |
  while IFS= read -r line; do echo "::warning::SMOKE $line"; done
echo "Smoke test passed"
