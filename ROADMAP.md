# Roadmap — Widget app

Status as of 2026-12-29 (v1.2.0 line). This file is the plan of record;
`plan.md` holds the (completed) Material 3 Expressive pass notes and
`DESIGN_RESEARCH.md` the design background.
[IMPROVEMENT_PLAN.md](IMPROVEMENT_PLAN.md) is the quality backlog —
per-widget, UI, UX and feature improvements with priorities —
complementing the phase plan here.

## Where the app stands

| Area | State |
|---|---|
| Gallery / editor / My Widgets / settings / onboarding | ✅ functional in app + web preview |
| 22 interactive widget faces (in-app) | ✅ all live and editable |
| **Battery Ring** home-screen widget (Glance) | ✅ code complete; on-device verification pending |
| **Pinned Note** home-screen widget (Glance) | ✅ code complete this phase; on-device verification pending |
| Other 20 widgets | ⏳ in-app faces only — native Glance versions are later phases below |
| Wallpapers | ✅ UI + Pixabay client; needs key/proxy; download flag off (licence) |
| Weather | User-entered values, labelled; provider undecided (Phase 4) |
| Local storage | SharedPreferences behind an interface, schema v2 (drift planned) |
| Release signing / application ID | Template defaults — owner decisions (Phase 5) |

## Phase 3 — native Glance widgets, one family at a time

Home-screen widgets are native Kotlin/Jetpack Glance surfaces. Flutter
renders the gallery/editor previews and mirrors each config to native
as a JSON snapshot via `home_widget` (`NativeWidgetBridge`). Widgets
are shipped in order of feasibility: content-static widgets first
(they redraw on save and need no permissions or ticking), then
interactive ones, then hardware/permission bridges.

- **3A — Generalized bridge + Pinned Note** ✅ this phase
  - `NativeWidgetBridge` descriptor map (`widgetId → receiver, prefs key`)
    replaces the battery-only bridge; the editor and the daily
    WorkManager refresh now publish *every* `nativeReady` widget.
  - Pinned Note native widget (2x2/4x2/4x4, cream paper parity with the
    Flutter face, custom background honoured).
  - Parity fixes found along the way: Kotlin default accent is now the
    app amber (was leftover purple), Battery Ring honours a custom
    widget background, remaining-time wording matches Dart exactly.
- **3B — Daily Quote, Countdown** (next)
  - Content/date-static; quote rotation stays an editor/face action,
    Countdown recomputes days-left on every native update (30-min
    floor + save/boot refreshes). Pure date maths mirrored from
    `widget_content.dart` into Kotlin, tested by parity cases.
- **3C — Tasks, Habit Streak** (interactive)
  - Glance `actionRunCallback` actions mutate the mirrored content and
    republish; requires careful action-parameter and state handling.
- **3D — Clocks & sky** (Stacked Clock, World Clock, Sun & Moon, Today
  Glance, Month Calendar)
  - Android's 30-minute `updatePeriodMillis` floor means these show
    last-update time on the home screen; design must accept coarse
    refresh (or use exact-alarm trade-offs — decide explicitly).
- **3E — System & media bridges** (Quick Toggles, Now Playing, Steps,
  Favourite Contacts, App Shortcuts, Search Bar, Photo Frame,
  Photo Slideshow, Expense Snapshot, Pomodoro, Weather Now)
  - Each needs a platform bridge and an in-context permission story:
    torch/settings deep-links (never promise direct Wi-Fi/Bluetooth
    toggles), notification access, Health Connect, photo picker,
    launcher intents. Expense/Pomodoro are local-only and can move
    earlier if wanted.

### How to add a native widget (template from 3A)

1. Native Kotlin Glance widget + receiver in
   `android/.../widget/<Name>Widget.kt`, responsive `SizeMode`,
   palette parity with `WidgetPreview` (mode defaults, custom
   `background`, `opacity`, `cornerRadius`) and face parity with
   `widget_faces.dart`.
2. `res/xml/<name>_widget_info.xml`, preview layout + drawable,
   description string, manifest receiver (update/boot/replaced).
3. Dart: add the target to `nativeWidgetTarget()` in
   `native_widget_bridge.dart`; flip `nativeReady` + `androidReceiver`
   in `widget_catalog.dart`. Editor/pin/refresh pick it up generically.
4. Tests: catalog parity (every `nativeReady` widget has a bridge
   target with matching receiver) + bridge descriptor cases.
5. Update README honest-status table, CHANGELOG, and this file.
   On-device verify: pin, resize 2x2/4x2/4x4, editor save updates,
   reboot, launcher picker preview.

## Phase 4 — data providers (owner decisions)

- **Weather:** pick a provider (keyless options exist) or keep clearly
  labelled user-entered values. `WeatherService` interface is ready;
  `UnavailableWeatherService` is the current default — no fake data.
- **Wallpapers:** deploy the Pixabay proxy (key as server secret,
  24h cache) described in README; pursue written permission before
  flipping `WALLPAPER_DOWNLOAD_ENABLED`.
- **Storage:** move SharedPreferences → drift when data grows beyond
  single-JSON blobs (favourites with downloaded files, expense
  history). The `AppStorage` interface keeps callers untouched;
  bump `schemaVersion` and migrate in `_migrateIfNeeded`.

## Phase 5 — release readiness (owner decisions, see README checklist)

Final app name + application ID, real release signing (never commit a
keystore), on-device verification of every pinned widget, store
screenshots, version bump + changelog.

## Cross-cutting rules

- Import `package:material_ui/material_ui.dart`, never
  `package:flutter/material.dart` (material_3_expressive requirement).
- No API keys in the repo or APK; no fake data presented as live.
- Permissions requested only in context, per widget.
- `flutter analyze` clean (stricter-than-baseline lints) and
  `flutter test` green before merging a phase; CI runs both on every
  push to `main` for the Pages preview.
- Persisted data decodes tolerantly — corrupt saves degrade
  field-by-field, never wipe other widgets.
