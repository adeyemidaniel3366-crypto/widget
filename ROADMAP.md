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
| 25 widgets, in the app and on the home screen | ✅ on-device verification pending |
| Wallpapers | ✅ Pixabay photos and videos, key built in; download and set as wallpaper |
| Weather | User-entered values, labelled; provider undecided (Phase 4) |
| Local storage | SharedPreferences behind an interface, schema v2 (drift planned) |
| Release signing / application ID | Template defaults — owner decisions (Phase 5) |

## Phase 3 — native Glance widgets ✅

Every design ships as a native Kotlin/Jetpack Glance widget. Flutter
renders the gallery/editor previews and mirrors each config to native as
a JSON snapshot via `home_widget` (`NativeWidgetBridge`). What is ticked
or counted on the home screen is marked `touched` and read back by the app.

Known limit: one snapshot per design, so two widgets of the same design
share their look and content. Per-widget settings need the app widget id
in the key and an Android configuration screen.

### How to add a widget

1. Dart: an entry in `widget_catalog.dart`, defaults in
   `widget_content.dart`, a face in `faces/` and inputs in
   `content_editor.dart`.
2. Kotlin: a `CatalogWidget("<id>")` and a `<Name>WidgetReceiver`, named
   after the id (`water_tracker` → `WaterTrackerWidgetReceiver`).
3. `res/xml/<id>_widget_info.xml`, a description string and a manifest
   receiver.
4. Add it to `HomeScreenWidgetsTest.kt` and render its picture with
   `WIDGET_PREVIEWS` (see that file). `app_test.dart` fails until the
   catalogue, manifest, info file and picture agree.
5. Make the Dart face match that picture. `PREVIEW_SHOTS=<dir> flutter
   test test/preview_match_test.dart` draws every face and prints how
   far off each one is, in percent.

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
