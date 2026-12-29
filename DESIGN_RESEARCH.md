# Design Research — Flutter Android Widget & Wallpaper App

**Status: approved 2026-12-29, with 10 more widgets added (22 total, §3.1). Phase 2 build in progress on branch `feat/widget-wallpaper-app`.**

Prepared 2026-12-29 for the repository `adeyemidaniel3366-crypto/widget`, from the supplied prompt
(`AI_Agent_Prompt_Flutter_Android_Widget_and_Wallpaper_App.md`).

## Executive summary

- Build a **coherent widget family**, not 12 unrelated designs: one expressive shape or hero numeral per
  widget, role-based colour, large rounded corners, and density that changes with footprint (rearrange on
  resize, never just scale).
- Home-screen widgets are **native Kotlin/Jetpack Glance** surfaces bridged by `home_widget`. Flutter
  renders the gallery/editor previews; it does not draw the live widget. Widget motion and blur are
  therefore limited — expression comes from shape, type and colour.
- The proposed stack resolves without hard conflicts **if current majors are used** (several packages only
  recently migrated to `material_ui`). Local database recommendation: **drift**.
- Two things need decisions before/at approval: the **weather data provider** (not specified in the prompt)
  and confirmation of the **12-widget list** below. The Pixabay download/set-wallpaper path stays
  feature-flagged **off** in release until written permission is confirmed.
- Environment blocker for Phase 2: **Flutter/Dart are not installed on this VM yet** (only git). Phase 2
  needs a Flutter shipping Dart ≥3.14.2 (repo `sdk: ^3.14.2`; `material_3_expressive` 1.2.5 needs
  Flutter ≥3.47.0 / Dart ^3.13.0), plus JDK + Android SDK, and a real device or emulator with a launcher
  to test pinning/resizing/reboot behaviour.

---

## 1. Design references (30)

Inspiration only. Original layouts will be created; no artwork, icons, fonts, templates or branding are to
be copied. Licensing shorthand: **Official** = follow the guidance, don't copy Google/Pixel branding or
artwork. **Proprietary** = public screenshots/listings for inspiration only. Sizes are design
recommendations unless the source states them.

### Official / Material guidance

| # | Reference | What works well | Suits | Licence |
|---|---|---|---|---|
| 1 | [Widget quality — Android Developers](https://developer.android.com/docs/quality-guidelines/widget-quality) | Tier 1/2/3 quality bar: fill all four grid edges, system corner radius, theming + light/dark palettes, accurate picker previews, resize to 2×1 plus at least two of 1×1/2×2/4×2/4×4; collections reveal more as they grow | All; acceptance checklist | Official |
| 2 | [Canonical widget layouts — Android Developers](https://developer.android.google.cn/design/ui/mobile/guides/widgets/layouts) | Patterns map directly to this app: text-only (quotes/countdown), text+image (weather/photo), toolbar (toggles), checklist (to-dos), action list, image grid/full-bleed photo. Add 48dp toolbar actions only when space allows | Text 2×2/4×2; toolbar 4×2; checklist 4×2/4×4; photo 2×2/4×4 | Official (mirror page) |
| 3 | [Android 12 widgets improvements](https://developer.android.com/about/versions/12/features/widgets?hl=en&authuser=1&auto_signin=false) | Launcher crops rounded corners — use `system_app_widget_background_radius` / inner radius; device theme colours light+dark; responsive/exact layouts; dynamic previews; stateful checkbox/switch/radio | All, esp. responsive families | Official |
| 4 | [Create a widget with Glance — codelab](https://developer.android.com/codelabs/glance) | Responsive layout, zero state, `GlanceTheme` dynamic colour (`widgetBackground`, `onSurface`) — the right mental model for native rendering | 2×2/4×2, extends to 4×4 | Official |
| 5 | [Material 3 Expressive — get started](https://m3.material.io/get-started) | Flexible components, vibrant styles, emphasized typography, spring motion, 35-shape library for crops/progress. In widgets: one expressive shape/hero number each; don't rely on motion | Shape accents 2×2; type 4×2; hierarchy 4×4 | Official |

### Clock

| # | Reference | What works well | Suits | Licence |
|---|---|---|---|---|
| 6 | [Google Clock widgets, via Axo Launcher](https://www.axolauncher.com/blog/best-android-widgets) | World / Analog / Digital / Stacked (hour above minutes in a tall pill) / Stopwatch, redesigned rounder M3 Expressive style. Stacked lesson: use the tall 2×2 for huge numerals instead of shrinking a wide clock | Stacked/Analog 2×2; Digital/World 4×2; World list 4×4 | Proprietary |
| 7 | [Chronus / KWGT / clock-weather, via EZToolset](https://eztoolset.com/the-best-android-clock-and-weather-widgets-in-2026/) | Chronus = clock+weather+calendar+tasks suite; KWGT = deep customisation. Lesson: one calm default, depth in the app editor, not clutter on the widget | Strip 4×2; suite 4×2/4×4; hero clock 2×2/4×2 | Proprietary |
| 8 | [Nothing-style clock recipe — WidgetCraft](http://widgetcraft.hysoft.online/blog/nothing-phone-widgets/) | Dot-matrix numerals, strict black/white, one red accent, uppercase mono labels. Glanceability through restraint; a distinct "mono/dot" theme direction | 2×2 hero; 4×2 clock+date | Proprietary branding; page notes Doto as free dot-matrix font — verify licence before shipping |

### Date / calendar

| # | Reference | What works well | Suits | Licence |
|---|---|---|---|---|
| 9 | [Sectograph Day & Time planner](https://play.google.com/store/apps/details?id=prox.lab.calclock&source=android-1.ru) | Events as coloured sectors on a 12-hour dial; sector width = duration, gaps = free time. "How long until / how much free" faster than a list | 2×2 / 4×4 square; avoid wide-short | Proprietary |
| 10 | [Month Calendar Widget & Fossify Calendar, via SerpAstra](https://serpastra.com/blog/best-android-widget-apps) | Full month/agenda/to-do in many themes; Fossify is the open-source counterpoint. Month grids need a strong "today" marker, muted other-month days, event dots not text per cell | Month 4×4; agenda 4×2; mini date 2×2 | Month proprietary; Fossify open source — verify repo licence before reuse |
| 11 | [Google Calendar schedule + month, via Axo Launcher](https://www.axolauncher.com/blog/best-android-widgets) | Two jobs: schedule list from 2×2, month view 4×4. Don't force one layout to serve "next event" and "month overview" | Schedule 2×2/4×2; month 4×4 | Proprietary |

### Weather

| # | Reference | What works well | Suits | Licence |
|---|---|---|---|---|
| 12 | [Weawow & Overdrop, via Axo Launcher](https://www.axolauncher.com/blog/weather-widgets-android) | Scale content by size: temperature+condition → hourly strip → hourly+daily, rather than shrinking a dense forecast. Provider choice matters | 2×2 current; 4×2 hourly; 4×4 hourly+daily | Proprietary; weather data needs its own terms |
| 13 | [Overdrop — Google Play](https://play.google.com/store/apps/details?id=widget.dd.com.overdrop.free&ref=apkbog.com) | 70+ designs, condition-reactive colour/illustration, but temperature numeral stays dominant, secondary metrics in a quiet row | 2×2 minimal; 4×2 strip; 4×4 detailed | Proprietary artwork — do not copy |
| 14 | [At a Glance redesign — 9to5Google](https://9to5google.com/2023/10/06/at-a-glance-widget-redesign-pixel/) | Pill container, date/event/forecast left, temperature in a scalloped Dynamic Color shape right; transparent/semi/solid styles. Model for a 4×2 "today" widget | 4×2; 2×2 = date + temp shape only | Proprietary |

### Battery

| # | Reference | What works well | Suits | Licence |
|---|---|---|---|---|
| 15 | [Battery Meter & Widget](https://battery.ifateam.dev/) | M3 Expressive, 17+ widgets, resizable circles/bars/pixel dots, Bluetooth levels, history graphs. Single-number widget: expressive ring does the work | Ring 2×2; bar+details 4×2; history 4×4 | Proprietary |
| 16 | [Ampy: Battery Widget, via IndieTower](https://indietower.com/apps/android/app.ampy.battery) | 20 designs, layout adapts graphic-only → graphic+details. Accessibility: low battery in words + warning symbol, not red alone; text-size options; high-contrast themes | Ring 2×2; +time-left 4×2; details 4×4 | Proprietary; claims are listing-reported |
| 17 | [Material You battery widget recipe — WidgetCraft](https://widgetcraft.hysoft.online/blog/material-you-battery-widget/) | Thick rounded ring, tonal container, big centred %, 28dp radius on 2×2. Shape = proportion, numeral = exact value | 2×2; 4×2 adds charging/time-left | Recipe — don't assume assets licensed; use pattern with own tokens |

### Notes / to-do

| # | Reference | What works well | Suits | Licence |
|---|---|---|---|---|
| 18 | [Google Keep & Tasks, via Axo Launcher](https://www.axolauncher.com/blog/best-android-widgets) | Keep separates quick-capture, collection, one pinned note; Tasks = list + add button, wallpaper colours. Capture / browse / pinned are three jobs | Pinned/capture 2×2/4×2; list 4×2/4×4 | Proprietary |
| 19 | [Todoist & TickTick, via TechWench](https://www.techwench.com/best-widgets-android-home-screen-2026/) | Scrollable filtered list, tap to complete, + to add; tasks+habits combined. Checkbox rows need large targets + completion feedback in-widget | 4×2 top tasks; 4×4 full list; 2×2 = count + next task | Proprietary |
| 20 | [ColorNote sticky note, via The Business Standard](https://www.tbsnews.net/tech/little-widget-goes-long-way-1286366) | Sticky-note metaphor, user colour coding = meaning, not decoration. Keep contrast safe on every colour | Single note 2×2; longer 4×2/4×4 | Proprietary |

### Quotes

| # | Reference | What works well | Suits | Licence |
|---|---|---|---|---|
| 21 | [Daily Affirm](https://dailyaffirm.app/en-gb/?ct=ig_ad) | Ten typographic styles (Minimalist, Serif, Bold, Handwritten, Noir…). Quote widgets are typography products: few strong type treatments, generous line spacing | Short 2×2; standard 4×2; editorial 4×4 | Proprietary; quote text needs rights check |
| 22 | [Gentle Words: Quotes Widget](https://www.snailpixel.com/gentlewords) | One calm card/day, heart/next in-widget, matching clock/calendar/countdown/battery/photo family. A quote widget can anchor a whole family | 2×2 short; 4×2 standard; 4×4 poster | Proprietary; check quote/translation rights |
| 23 | [Daily Spark, via AppBrain](https://www.appbrain.com/app/daily-spark-quote-widget/dev.kalaganov.spark) | No-repeat pack, author/book attribution in layout, offline; explicitly fights battery-saver refresh stalls with a system alarm. Refresh reliability is a design feature | 4×2; 2×2 very short; 4×4 excerpts | Listing says free pack = public-domain editions (pre-1930) + World English Bible — verify each text |

### Photo frame

| # | Reference | What works well | Suits | Licence |
|---|---|---|---|---|
| 24 | [Material Photo Widget & Google Photos, via Axo Launcher](https://www.axolauncher.com/blog/photo-widgets-android) | One photo/slideshow in 28 shapes, folder sync, border, timer; People & pets vs Memories from 2×2. Shape crop is the expressive feature; controls off-image or in a scrim pill | 2×2 frame; 4×2 landscape; 4×4 hero/collage | Material Photo Widget described as public code — verify licence; Google proprietary; user photos are the user's |
| 25 | [Google Photos frame shapes, via MakeUseOf](https://www.makeuseof.com/i-didnt-expect-a-simple-android-widget-to-feel-this-meaningful) | Circle/square/squiggle/oval frames, 1×1→full screen, auto-refresh. M3E shapes (cookie, scallop, arch, squircle) are a natural crop system — mind faces | 2×2 shape; 4×4 large; 4×2 landscape-safe only | Proprietary |

### Countdown

| # | Reference | What works well | Suits | Licence |
|---|---|---|---|---|
| 26 | [Pretty Progress](https://play.google.com/store/apps/details?id=com.keinois.prettyprogress&hl=en) | Countdown/count-up/% complete + progress bar, transparent options. Show exact days **and** proportion: bar = "how far", numeral = "how many" | Days+ring 2×2; event+bar 4×2; multiple 4×4 | Proprietary templates |
| 27 | [Days Left](https://play.google.com/store/apps/details?id=com.daysleft.wan&referrer=utm_source%3Dappbrain%26utm_medium%3Dappbrain_web%26utm_campaign%3Dappbrain_web) | Year dial, 365-dot grid with events ringed, nested rings, life-in-days; midnight refresh. Dot grids make abstract time tactile | Event 2×2; units/list 4×2; dot grid 4×4 | Proprietary |
| 28 | [Days To \| Countdown](https://play.google.com/store/apps/details?id=com.develhoping.days_to&hl=en_ZA) | Clean size system: single-event 2×2, wide 2×1, 4×2 upcoming list. Same data, different density by footprint | 2×2 single; 4×2 list; 4×4 list+progress | Proprietary |

### Quick toggles

| # | Reference | What works well | Suits | Licence |
|---|---|---|---|---|
| 29 | [One Widget quick toggles — user guide](https://spacemanmeow.com/posts/tutorial-one-widget/) | 11 toggles singly or up to 5 in a bar. Crucial honesty: torch toggles directly; Wi-Fi/Bluetooth/DND open system settings. Don't promise direct toggling where Android forbids it | 4×2 toolbar (4–5 targets); 2×2 grid of 4; 4×4 panel | Proprietary; its "Material You" style is fixed palettes, not dynamic colour |
| 30 | [Settings Widget: Quick Toggles](https://play.google.com/store/apps/details?id=com.sjapps.settingswidget) | User picks settings/order/rows/columns/colours/labels; some toggle instantly, others deep-link (Android restriction). State readable at a glance: filled vs tonal + label, not icon colour alone | 4×2 row of 4; 2×2 grid; 4×4 grid 8–12 | Proprietary |

### Guidance rules we will design against

- **Sizing/resizing:** fill host grid bounds, system corner radius; responsive states that rearrange and
  add detail — never linear scaling; cap max size if larger only adds blank space. Aim for Tier 1 resize
  coverage (2×1 + at least two of 1×1/2×2/4×2/4×4) even though proposals are presented at 2×2/4×2/4×4.
  Collection widgets scroll and show more items/detail when larger. Picker preview must be accurate.
- **Tap targets:** minimum 48×48dp; toolbar adds an action only when a full 48dp target fits. Content
  updates after in-widget and in-app actions; designed loading/error/zero states on the widget itself;
  manual refresh where users expect fresher data.
- **Updates/battery:** a widget is a hosted snapshot, not a running screen. `updatePeriodMillis` has a
  **30-minute floor** and delivery can be batched/delayed by Doze/OEM policies. Prefer event-driven updates
  (tap actions, app-data changes, broadcasts, scheduled work only where justified). Never show confidently
  wrong stale data — timestamp where it matters.
- **Theming:** Tier 1 = device/app-context colour + light **and** dark palettes. Android 12+ dynamic colour
  from wallpaper; use semantic roles (`widgetBackground`/`surface`, `onSurface`, `primaryContainer`), not
  fixed hex, for the default. Test on light/dark/busy/pale wallpapers.
- **Translucency:** RemoteViews/Glance **cannot backdrop-blur** the wallpaper. Frosted glass is approximated
  with translucent solid + scrim + border (see §4). Never promise "glass blur" on the home screen.
- **Accessibility:** contrast in every state (incl. translucent/photo); never encode state by colour alone
  (battery low, toggle on/off, today, completed, urgency need label/icon/shape redundancy); respect font
  scaling and test large-font 2×2; clear labels/states for tappable regions; one primary glanceable value
  per small widget.
- Caveat: several references are roundups/store listings — they show what ships, not measured usability;
  listing claims (no tracking, WCAG, counts) are developer-reported, not independently verified here.

---

## 2. Package stack — versions checked 2026-12-29 (pub.dev)

Headline: **no hard solver conflict if current majors are used.** The packages exposing Material types have
migrated to `material_ui` (go_router 18, flutter_riverpod 3.5, dynamic_color 2, cached_network_image 4);
older majors are what would clash with `material_3_expressive`. Repo `material_ui: ^1.1.0` already admits
the `^1.13.0` floor (caret = `>=1.1.0 <2.0.0`, resolves 1.14.0), but bump the written constraint so the
floor is explicit. `cupertino_icons ^1.0.8` is unrelated to the transitive `cupertino_ui ^1.1.8`.
Repo `sdk: ^3.14.2` sits above every floor below but commits us to a Flutter shipping Dart ≥3.14.2.
Original `hive` (2022) and `isar` (2023) are stalled — excluded.

| Package | Latest (published) | Notes / risk |
|---|---|---|
| [material_3_expressive](https://pub.dev/packages/material_3_expressive/changelog) | 1.2.5 (2026-12-14) | Flutter ≥3.47.0, Dart ^3.13.0; `material_ui ^1.13.0`, `cupertino_ui ^1.1.8`. 46 `M3E*` widgets, `M3ETheme`/`M3EMaterialApp`. Young, ~10k downloads — commit lockfile. Import `package:material_ui/material_ui.dart` (hide `CornerRounding`, `RoundedPolygon` if needed) + `package:material_3_expressive/material_3_expressive.dart`; **never** `package:flutter/material.dart` |
| [material_ui](https://packagetrack.dev/pub/material_ui) | 1.14.0 (2026-12-14) | Bump repo constraint `^1.1.0` → `^1.14.0` |
| [home_widget](https://pub.dev/packages/home_widget/versions) | 0.11.0 (2026-12-14) | Pre-1.0, 0.11 itself breaking; no Material dependency. Pin via lockfile |
| [flutter_riverpod](https://pub.dev/packages/flutter_riverpod/install) | 3.5.0 (2026-11-06) | Migrated to `material_ui` imports. `riverpod_annotation` is **4.0.8** and `riverpod_generator` 4.0.10 — major 4 against runtime 3.5 is intentional; "aligning" to 3.x breaks resolution |
| [go_router](https://pub.dev/packages/go_router/versions) | 18.2.1 (2026-12-14) | 18.0 migrated to material_ui/cupertino_ui; avoid <18. Dart ^3.12, Flutter ≥3.44 |
| [dio](https://pub.dev/publishers/flutter.cn/packages) | 5.12.0 (2026-12-28) | Pure Dart, no Material dependency |
| [drift](https://pub.dev/packages/drift/versions) (+ drift_flutter 0.3.1, drift_dev 2.36.0) | 2.36.0 (~2026-12-09) | **Recommended DB** (below). Codegen via build_runner |
| [sqflite](https://pub.dev/packages/sqflite/changelog) | 2.4.8 (2026-12-18) | Maintained; raw SQL, no reactivity/type safety |
| [hive_ce](https://pub.dev/packages/hive_ce) | 2.28.0 (2026-12-28) | Maintained fork, but rapid churn (2.24→2.28 in ~5 weeks, a deprecated release), no relational querying, adapter typeId clash risk (200/201) |
| [isar_community](https://pub.dev/publishers/isar-community.dev/packages) | 3.4.1 (Oct 2026) | Bug-fix fork; discontinued `js` dependency, native binaries, generator coupling — weakest long-term bet |
| [workmanager](https://pub.dev/packages/workmanager) | 0.10.11 (2026-12-23) | Pre-1.0, actively fixed (Android 16 background-start, built-in Kotlin). Flutter ≥3.44 |
| [cached_network_image](https://pub.dev/packages/cached_network_image/changelog) | 4.1.2 (2026-12-16) | Original maintained again (Baseflow), 4.x on material_ui — **recommended** over the [CE fork](https://pub.dev/packages/cached_network_image_ce) 4.14.0, whose "unmaintained original" pitch is now stale |
| [async_wallpaper](https://pub.dev/packages/async_wallpaper) | 3.8.2 (2026-12-23) | **Recommended** for set-wallpaper: active, capability checks, minSdk 24. Churn is the risk. Alternative [wallpaper_manager_plus](https://pub.dev/packages/wallpaper_manager_plus) 2.0.4 is much smaller/slower |
| [permission_handler](https://pub.dev/packages/permission_handler/changelog) | 13.1.1 (2026-12-07) | Healthy; add **only** if a runtime permission is actually needed (set-wallpaper generally isn't; gallery save may be). Doesn't declare manifest permissions for you |
| [dynamic_color](https://pub.dev/packages/dynamic_color) | 2.1.0 (2026-08-20) | Already transitive via material_3_expressive (re-exported); add directly only if imported |

**Local DB recommendation: drift.** Favourites/cache/widget-configs are relational: favourites joined to
cached items, cache expiry as `DELETE … WHERE fetched_at < ?`, configs keyed by widget id. Type-safe,
reactive streams (fits Riverpod), real migrations, Flutter Favorite, inspectable SQLite file. Cost:
build_runner codegen (already needed for Riverpod) + `drift_flutter`/`path_provider`. hive_ce is the
second choice if data stays flat key-value. Regardless of choice: **Glance widgets can't read the Dart
DB** — mirror a small widget-ready snapshot through home_widget SharedPreferences (`saveWidgetData` +
`updateWidget`) on every relevant change; DB is source of truth, snapshot is a projection.

**Jetpack Glance (native, not pub):** stable **1.2.0** (2026-08-26) —
`androidx.glance:glance-appwidget:1.2.0` + `androidx.glance:glance-material3:1.2.0`; 1.3.0 is alpha, avoid
([AndroidX stable channel](https://developer.android.com/jetpack/androidx/versions/stable-channel)).
Glance 1.2 raised library minSdk 21→**23**; `targetCellWidth/Height` multi-size needs API 31+, generated
picker previews API 35+/compileSdk 35+; needs Compose compiler Gradle plugin. Pairing: receiver extends
`HomeWidgetGlanceWidgetReceiver`, widget sets `stateDefinition = HomeWidgetGlanceStateDefinition()`, reads
`currentState.preferences`; Dart `HomeWidget.updateWidget(androidName: …)` triggers reload.

Proposed `pubspec.yaml` additions for Phase 2 (versions only — **not applied yet**):

```yaml
environment:
  sdk: ^3.14.2
dependencies:
  flutter: {sdk: flutter}
  material_ui: ^1.14.0            # bumped from ^1.1.0 (floor for material_3_expressive is ^1.13.0)
  material_3_expressive: ^1.2.5
  cupertino_icons: ^1.0.8
  home_widget: ^0.11.0
  flutter_riverpod: ^3.5.0
  riverpod_annotation: ^4.0.8     # major 4, intentionally not 3
  go_router: ^18.2.1
  dio: ^5.12.0
  drift: ^2.36.0
  drift_flutter: ^0.3.1
  path_provider: ^2.1.7
  workmanager: ^0.10.11
  cached_network_image: ^4.1.2
  async_wallpaper: ^3.8.2
  # permission_handler: ^13.1.1   # only if a runtime permission is needed
  # dynamic_color: ^2.1.0         # transitive via material_3_expressive
dev_dependencies:
  flutter_test: {sdk: flutter}
  flutter_lints: ^6.0.0
  build_runner: ^2.17.2
  drift_dev: ^2.36.0
  riverpod_generator: ^4.0.10
```

Risks: pre-1.0 home_widget/workmanager can break in minors; drift_dev + riverpod_generator + build_runner
share analyzer versions (verify `flutter pub get` + one codegen run early); three WorkManager users
(workmanager plugin, async_wallpaper rotation, home_widget background callbacks) need distinct unique work
names and cold-start testing; material_3_expressive/material_ui are young and fast-moving — keep the
lockfile committed; confirm repo Android template minSdk/compileSdk against Glance 1.2 before widget work.

---

## 3. Proposed 12 widgets — **approved 2026-12-29**

Common editor options for every widget (not repeated per row): appearance mode (White/OLED/Translucent/
System), accent colour (dynamic or fixed seed), background opacity, corner radius (within system radius),
plus the widget-specific options listed. Common behaviour: accurate gallery preview, one-tap pin where the
launcher supports it with manual instructions otherwise, resize support, tap opens the relevant app screen
unless stated, permission requested only when that widget needs it.

| # | Widget (category) | Sizes | Data needs | Permissions | Update cadence / battery | Tap actions | Editor options (specific) |
|---|---|---|---|---|---|---|---|
| 1 | **Stacked Clock** (clock) — hour over minutes, huge expressive numerals, date line | 2×2, 4×2 | Device time/date, timezone | None | Minute-accurate display is the hard part: periodic updates floor at 30 min, so Phase 2 must validate the native time-update mechanism on device; degrade gracefully, never show stale time confidently | Open app clock screen; optional alarm shortcut | 12/24h, show seconds (only if mechanism allows), date on/off, numeral weight/shape accent, mono/dot style |
| 2 | **Today Glance** (date + weather) — date, next event, temperature in scalloped shape | 4×2, 2×2 (date+temp only) | Date; calendar next event (optional); current weather (provider TBD) | Calendar + location **only if** those sections enabled | Weather 30–60 min via WorkManager; event on calendar change; show "updated" time if stale | Date→calendar, temp→weather detail, event→event | Toggle sections, temperature unit, location (auto/manual city) |
| 3 | **Month Calendar** (date/calendar) — month grid, today marker, event dots; agenda variant | 4×4 month; 4×2 agenda; 2×2 mini date | Device calendar events (optional; works as plain calendar without) | Calendar only for event dots/agenda | Daily at midnight + on calendar change; cheap | Day→agenda for that day; header→app calendar | Week start, show week numbers, agenda vs month at 4×2, dot colour per calendar |
| 4 | **Weather Now** (weather) — temp hero, condition, hourly strip, daily at large | 2×2, 4×2, 4×4 | Weather provider API (TBD — see open questions), location or manual city | Location only if auto-location chosen | 30–60 min WorkManager, cached; manual refresh button; stale timestamp | Open weather detail; refresh icon | Unit, provider fields (feels-like/wind/rain %), hourly vs daily emphasis, city |
| 5 | **Battery Ring** (battery) — expressive ring + %, charging state, time-left estimate | 2×2, 4×2, 4×4 (history/devices if available) | Battery level/charging via Android battery APIs | None | Event-driven on battery change broadcasts; negligible cost; low state in words + icon, not colour alone | Open battery detail in app | Ring/bar/dots style, show time-left, low-battery threshold accent |
| 6 | **Tasks** (notes/to-do) — checklist, tap to complete, + to add | 4×2, 4×4; 2×2 = count + next task | Local task lists in drift (app-owned; no external account in v1) | None | Instant on app/widget change via snapshot mirror; no polling | Checkbox completes in-widget; row opens task; + opens quick-add | List choice, show completed, max rows, due-date labels |
| 7 | **Pinned Note** (notes) — single sticky note / quick capture | 2×2, 4×2, 4×4 | Local notes in drift | None | Instant on change | Note opens editor; capture button opens new note | Note choice or "latest", paper colour (user meaning), text size, lined/plain |
| 8 | **Daily Quote** (quotes) — typographic card, author attribution, heart/next | 2×2 short, 4×2, 4×4 editorial | Bundled quote pack shipped in app (rights-checked texts only); favourites in drift | None | Once daily (scheduled work/alarm); no network; no-repeat until pack exhausted | Heart favourites; next cycles; card opens quote screen | Type treatment (serif/bold/minimal/noir), pack/category, change time |
| 9 | **Photo Frame** (photo) — expressive shape crops (arch/scallop/cookie/squircle), slideshow | 2×2, 4×2 landscape, 4×4 hero | User-picked photos (copied into app storage so widget survives permission changes) | Photo picker (no broad storage permission; picker grants per-photo access) | Slideshow interval ≥15 min recommended; static = zero cost | Photo opens app photo screen; optional next-photo button | Shape, border, caption on/off, slideshow interval/order, focal point |
| 10 | **Countdown** (countdown) — days numeral + progress ring/bar; dot-grid at large | 2×2 single, 4×2 list, 4×4 dots/multiple | Local events in drift (title, target date, start date for %) | None | Daily at midnight; cheap | Event opens countdown editor; list row likewise | Event(s), units (days/weeks), ring/bar/dots, count-up mode |
| 11 | **Quick Toggles** (quick toggles) — toolbar/grid: torch, rotate, vibrate/silent, dark mode, settings shortcuts | 4×2 toolbar, 2×2 grid of 4, 4×4 panel | System settings state where readable | Only per-toggle if required (e.g. DND policy access) — requested in context, with explanation | State read on update/tap; no polling | Direct toggle **only where Android allows** (torch, rotate…); Wi-Fi/Bluetooth/DND deep-link to system settings and are labelled as such | Toggle selection/order, labels on/off, filled/tonal state style |
| 12 | **Habit Streak** (habits) — streak ring, week dots, one-tap check-in | 2×2, 4×2, 4×4 (multiple habits) | Local habits/check-ins in drift | None | Daily reset at midnight; instant on check-in | Check-in button in-widget; card opens habit detail | Habit choice, goal per week, week start, reminder time (app-side) |

### 3.1 Added on approval: widgets 13–22 (22 total)

Same common editor options and behaviour as §3. Note: several of these were "deliberately excluded
from v1" in the original research (music, app shortcuts, world clock, steps/health) because of
permission/policy surface — they are now in the catalog at the user's request, so those risks are
called out per row and the permission is requested only when that widget is enabled.

| # | Widget (category) | Sizes | Data needs | Permissions | Update cadence / battery | Tap actions | Editor options (specific) |
|---|---|---|---|---|---|---|---|
| 13 | **World Clock** (clock) — 2–4 cities, day/night cue, offset from local | 4×2 (2–3 cities), 4×4 (list), 2×2 (one city) | IANA timezones on-device; no network | None | Minute display has the same 30-min periodic floor problem as #1 — validate native mechanism on device; day/night flips at local sunrise approximation | City row opens world-clock screen; + adds a city | Cities/order, 12/24h, show date line, day/night tint on/off |
| 14 | **Pomodoro Focus Timer** (focus) — ring + remaining, session count | 2×2, 4×2, 4×4 (with today's sessions) | Local timer state (end timestamp persisted, so it survives process death/reboot) | Notifications only if user enables end-of-session alert | Alarm/exact-ish scheduling for session end; widget redraw on start/pause/end, no per-second polling (show mm:ss only if mechanism allows, else minutes) | Start/pause/resume in-widget; card opens focus screen | Focus/break lengths, sessions goal, auto-start break, sound/vibrate |
| 15 | **Now Playing** (music) — artwork, title/artist, transport controls | 4×2, 2×2 (art + play), 4×4 | Active media session metadata/controls via notification-listener access — **high permission sensitivity, OEM variance** | Notification access, requested in context with explanation; graceful "no access" state | Event-driven on session/metadata change; artwork cached to app storage | Play/pause/next/prev where session allows; card opens the playing app | Show artwork/controls, preferred player app, progress bar on/off |
| 16 | **Favourite Contacts** (people) — avatar grid, tap to call/message | 2×2 (2–4), 4×2 (4–6), 4×4 (grid) | User-picked contacts (picker, copied snapshot: name/photo/number) | Contacts only if user chooses address-book sync; picker path needs none | Instant on edit; photo snapshot refreshed on app open | Tap = call (or chosen action); long-press/alternate = message | Contacts/order, default action (call/message/WhatsApp deep-link), labels on/off |
| 17 | **App Shortcuts** (launcher) — favourite apps grid | 2×2 (4), 4×2 (4–8), 4×4 (grid) | Installed-app list/icons — **package-visibility policy risk**: query only user-picked packages where possible | None for picked apps; broad `QUERY_ALL_PACKAGES` avoided | Instant on edit; icon cache in app storage | Tap launches app; card header opens shortcut editor | Apps/order, icon shape, labels on/off, columns |
| 18 | **Expense Snapshot** (money) — today/week total, top category, mini bars | 2×2 (today), 4×2, 4×4 (week + categories) | Local expense entries in the app DB (manual entry; **no bank/account connection**) | None | Instant on entry; daily rollover at midnight | + quick-add expense; card opens money screen | Currency, period (day/week/month), budget line, category colours |
| 19 | **Steps & Activity** (health) — step ring, distance, active minutes | 2×2, 4×2, 4×4 (week bars) | Health Connect steps/activity — **health-data policy review + permission** | Health Connect read (steps/activity) only when enabled; clear unavailable state otherwise | Periodic 30–60 min + on app open; show "updated" time; never fabricate counts | Card opens activity screen; refresh button | Daily goal, metrics shown, week start |
| 20 | **Sun & Moon** (sky) — sunrise/sunset arc, golden hour, moon phase | 2×2 (phase/next event), 4×2 (arc), 4×4 | On-device solar/lunar calculation from date + coarse location or manual city; no network needed | Location only if auto-location chosen; manual city needs none | Daily recalculation + at sunrise/sunset events; cheap | Card opens sky detail (times table) | Location, show golden/blue hour, moon label style |
| 21 | **Search Bar** (search) — pill search, recent shortcuts | 4×2 (bar), 2×2 (button), 4×4 (bar + recents) | Local recent searches (app-owned); web search via browser intent | None | Static; recents update on use | Tap opens in-app search (apps/widgets/wallpapers) with web fallback | Search scope default, show recents, pill style |
| 22 | **Photo Slideshow** (photo) — rotating user photos, M3E shape crops, caption | 2×2, 4×2, 4×4 hero | User-picked photos copied to app storage (as #9); optional Pixabay-sourced set **only** under the §5 licence gate/flag | Photo picker (per-photo grant, no broad storage) | Interval ≥15 min recommended (WorkManager); static = zero cost; pause on low battery option | Photo opens slideshow screen; next-photo button | Album/photos, interval/order, shape, caption, shuffle |

**Build first end-to-end: #5 Battery Ring.** It exercises the whole vertical slice — Glance widget,
home_widget snapshot bridge, pinning, resize (2×2→4×2→4×4), all four appearance modes, editor → widget
update, reboot survival — with **no permissions, no network, no API keys and no content licensing**, and
its data is event-driven so battery behaviour is provably good. Stacked Clock (#1) is second, once the
minute-update mechanism is validated on a real device; Daily Quote (#8) third, as the typography/editor
showcase. Weather (#4) and Today Glance (#2) wait on the provider decision.

Originally excluded from v1 (music/media, app shortcuts, world clock, steps/health) — reinstated as
#13–#22 in §3.1 at the user's request on approval, with their permission/policy risks noted per row.

---

## 4. Appearance modes on Material 3 Expressive

App shell: `M3EMaterialApp` with `data: M3EThemeData.light/dark(seedColor: …)`, `autoTheming` and
`dynamicColoring` flags, edge-to-edge (`drawUnderSystemBars`). Tokens are read via `M3ETheme.of(context)`
(`colorScheme`, `typeScale`, shapes/dimensions); per-component themes adjust via `copyWith`. Exact
`copyWith` surface for scheme overrides to be verified against the 1.2.5 API in Phase 2 — the mapping
below is the design intent, not yet code. Widgets cannot use Flutter/M3E directly: the same tokens are
translated to Glance Material3 colour providers (dynamic colour on API 31+, token fallback below that)
and pushed per-widget through the home_widget snapshot (mode, accent seed, opacity, radius).

| Mode | In-app (M3EThemeData) | Home-screen widget (Glance) |
|---|---|---|
| **White** `#FFFFFF` | Light scheme, seed = chosen accent; override surface/background roles to pure `#FFFFFF`, soft tonal `surfaceContainer*` cards, dark on-surface text | Solid white widget background, tonal containers, same accent; light palette regardless of system |
| **OLED black** `#000000` | Dark scheme with surface/background forced to true `#000000`, thin `outlineVariant` borders, no grey container wash (containers = black + outline) | Solid black background, outlined containers, bright accent; dark palette regardless of system. Battery-friendly on OLED |
| **Translucent** (frosted) | Transparent scaffold over the user's wallpaper (previewed in editor), panels = surface colour at adjustable opacity with real `BackdropFilter` blur **in-app only**, subtle border, scrim behind text | **No true blur is possible** in RemoteViews/Glance. Simulate: semi-transparent tonal fill (editor opacity, floor ~55–65% for contrast), 1dp lighter border, soft scrim strip behind text, no busy detail. Labelled honestly as "translucent", never "glass blur". Test on light/dark/busy wallpapers; auto-darken/lighten text by chosen base tone |
| **System / dynamic** | `autoTheming: true` follows phone light/dark; `dynamicColoring: true` seeds from wallpaper dynamic colour (via dynamic_color, already transitive), fixed-seed fallback | `GlanceTheme` dynamic colours (API 31+) for background/onSurface/primary roles; below 31 or if dynamic off, push token colours from the app snapshot. Both light and dark palettes always defined (Tier 1) |

Cross-cutting: expressive shapes (large radius, scallop/arch/cookie accents), bold headline type, spring
motion and wavy loading **in-app**; widgets get shape/type/colour only. 48dp targets, font-scaling
support, reduced-motion respect, and contrast checks in every mode — especially translucent over unknown
wallpapers.

## 5. Pixabay wallpaper section — constraints (from prompt, spot-checked 2026-12-29)

- **Licence gate (most important):** Pixabay's terms prohibit distributing content unchanged on a
  standalone basis and name **wallpapers** as an example. Therefore: wallpaper source sits behind an
  interface (swappable provider), and **download + set-wallpaper stay behind a feature flag that is OFF
  in release builds until written permission from Pixabay is confirmed**. Browsing/preview design must
  not assume the flag will turn on.
- **Credit:** visible Pixabay credit wherever results appear; contributor name + link to `pageURL` on the
  detail screen.
- **API shape:** `GET https://pixabay.com/api/` with `key`, `q` (≤100 chars), `image_type=photo`,
  `orientation=vertical`, `category`, `safesearch=true`, `order`, `page`, `per_page`. Search, categories,
  popular/latest, infinite scroll, full-screen preview, favourites, download, set home/lock/both
  (flag-gated). At most **500 images per query**; full-HD/original URLs need extra approval — don't
  depend on them.
- **Rate limit & caching:** default **100 requests / 60 seconds per key**; debounce search, read
  `X-RateLimit-*` headers, handle **HTTP 429** with a friendly retry message. **Cache each request +
  response for 24 hours** (drift cache table with expiry; proxy also caches).
- **No hotlinking / no bulk:** `webformatURL` expires after 24 hours; saved/favourited images are stored
  files, never Pixabay URLs. No bulk/automated downloading — only the single image a user chooses.
- **Key security:** never hardcode or commit the key; never paste it in chat. Release calls go through a
  small proxy (e.g. Cloudflare Worker) holding the key + 24h cache, because a key in an APK can be
  extracted. Local development only: `--dart-define=PIXABAY_KEY=...`. No key exists in this report, the
  repo, or (per the done criteria) the release APK.

## 6. Build order after approval (per prompt)

1. ✅ Research + approval (approved 2026-12-29, expanded to 22 widgets)
2. Theme system (four modes on M3E) + navigation (go_router) + architecture skeleton
3. One widget end-to-end on a real device (Battery Ring), `flutter analyze` + tests after each step
4. Remaining widgets + editor
5. Wallpaper section + proxy (flag off in release)
6. Polish, tests (API client, caching, theme logic), release build, README

Phase 2 prerequisites: install Flutter (Dart ≥3.14.2 line) + JDK + Android SDK on the build machine;
confirm Android template minSdk (≥23 for Glance 1.2) / compileSdk; verify `flutter pub get` + build_runner
codegen with the §2 versions before writing annotated code; a physical device/launcher for pinning,
resize, reboot and OEM battery-policy testing.

## 7. Decisions needed from you

1. ~~Approve / amend the 12 widgets~~ — **approved 2026-12-29, plus 10 more (§3.1, 22 total)**.
2. **Weather provider** for #2/#4 (e.g. Open-Meteo — no key, attribution required — vs a keyed provider
   behind the same proxy pattern as Pixabay). Not specified in the prompt; widgets are designed to work
   with either, but data/licence/refresh terms differ.
3. **Quote pack source** for #8: bundled public-domain texts (verify each edition) vs your own affirmations.
4. Confirm **Battery Ring first** end-to-end, or pick another first widget.
5. Pixabay: proceed with browse-only + flag-off download/set-wallpaper until written permission, as the
   prompt specifies — confirm no change.

*Approved 2026-12-29. This file is committed to the repo as `DESIGN_RESEARCH.md` on
`feat/widget-wallpaper-app` with the Phase 2 build.*
