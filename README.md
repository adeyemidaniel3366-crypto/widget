# Material 0 — expressive Android widgets & wallpapers

Material 0 is a Flutter app with a gallery of 22 customisable,
functional widget designs and a Pixabay wallpaper section, built with
[material_3_expressive](https://pub.dev/packages/material_3_expressive)
(`^1.2.5`). Design background: [DESIGN_RESEARCH.md](DESIGN_RESEARCH.md).

> **Import rule:** this app imports `package:material_ui/material_ui.dart`,
> never `package:flutter/material.dart` — material_3_expressive requires it.

## Features

- **22 functional widget faces** — live and interactive in the gallery,
  editor and My Widgets (tick tasks, flip Quick Toggles dashboard
  tiles, check in habits, run the Pomodoro, rotate the slideshow…).
- **Preview-only system actions are labelled:** Quick Toggles change
  saved preview state, and App Shortcuts do not launch apps yet. The
  other 20 widget designs are not pinnable to Android home screens yet.
- **Content inputs** for everything a widget displays (to-do items,
  note text, countdown target, contacts, expenses, gallery photos,
  and more), with inline validation and immediate preview.
- **Any colour** — full picker (swatches, HSV sliders, hex) for widget
  background, widget accent and app accent; nothing is remapped.
- **Four appearance modes** — White (exact `#FFFFFF`), OLED black
  (exact `#000000`), Translucent (frosted, adjustable), System.
- **Battery Ring and Pinned Note** native Kotlin/Jetpack Glance widgets, and a Pixabay
  wallpaper gallery with contributor credit and 24h caching.

## Honest status

| Area | State |
|---|---|
| Gallery / editor / My Widgets / settings / onboarding | ✅ functional in app + web preview |
| **Battery Ring + Pinned Note home-screen widgets** (Glance, 2x2/4x2/4x4, resize, pin request + manual fallback) | ✅ code complete; on-device verification pending |
| Other 20 widgets | ✅ functional in-app faces; native Glance versions are later phases — they do **not** pin yet (order in [ROADMAP.md](ROADMAP.md)) |
| Wallpapers (search/categories/popular/latest, credit, favourites) | ✅ UI + Pixabay client; needs a key/proxy (below) |
| Download / set wallpaper | ⛔ feature-flagged **off** until written Pixabay permission |
| Weather widgets | User-entered values, labelled as such; provider undecided |
| Local storage | SharedPreferences behind an interface, schema-versioned and corruption-tolerant; drift is the planned DB |
| Release signing / application ID | Template defaults — owner decisions before shipping |

## Web preview (GitHub Pages)

**Live development preview:
https://adeyemidaniel3366-crypto.github.io/widget/**

Every push to `main` (or a manual run of the
*Deploy web preview to GitHub Pages* workflow) runs analyze + tests,
builds the app with
`flutter build web --release --base-href /widget/` and deploys
`build/web` via GitHub Actions. No build output is committed to the
repository.

Web-preview limits: this is the real Flutter UI in a browser, but
home-screen pinning, Glance widget updates and live battery state are
Android-only — the app says so where relevant and saving a widget in
the browser only stores its configuration locally. Wallpapers still
need a Pixabay key/proxy (below); none is baked into the web build.

## Setup

Requires Flutter ≥ 3.47 (Dart ^3.14.2 line; developed on Flutter 3.50.4).

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

### Pixabay key (local development only)

Never commit a key, and never paste one in chat.

```bash
flutter run --dart-define=PIXABAY_KEY=your_key_here
```

Without a key the Wallpapers tab shows a not-configured state — no fake results.
Responses are cached for 24 hours, search is debounced, and HTTP 429 shows
a friendly retry message.

### Release: use a proxy

A key inside an APK can be extracted. For release, point the wallpaper
source at a small proxy (e.g. a Cloudflare Worker) that:

1. holds `PIXABAY_KEY` as a server secret,
2. forwards `GET /api/` with the same parameters (`q`, `category`,
   `order`, `page`, `per_page`, `image_type=photo`,
   `orientation=vertical`, `safesearch=true`),
3. caches each request + response for 24 hours,
4. passes through rate-limit headers and 429s.

Download/set-wallpaper additionally stays behind
`--dart-define=WALLPAPER_DOWNLOAD_ENABLED=true` (default **false**) until
written Pixabay permission is confirmed — Pixabay's terms prohibit
distributing its content unchanged and name wallpapers as an example.

## Building the APK

```bash
flutter build apk --debug      # needs JDK 17 + Android SDK
flutter build apk --release    # configure your own signing first
```

Release signing is still the template debug config — add your keystore
before shipping. `minSdk` is 23+ (Jetpack Glance 1.2 requirement).

## Architecture

Feature-first, clean-ish layers:

```
lib/
  app/            providers (Riverpod), router + shell (go_router)
  core/           theme/appearance, storage interface, weather interface
  features/
    widgets/      catalog (22), config + content, gallery/editor/my-widgets, faces
    battery/      battery state wording
    native_widgets/  home_widget bridge descriptors for Glance widgets
    wallpapers/   source interface, Pixabay client (dio), screens
    settings/ onboarding/
android/.../BatteryRingWidget.kt + PinnedNoteWidget.kt   native Glance widgets
```

Home-screen widgets are native Kotlin/Jetpack Glance surfaces; Flutter
renders gallery/editor previews and mirrors each widget's config to the
native side as a JSON snapshot via `home_widget` SharedPreferences.
Widgets cannot backdrop-blur, so Translucent mode is simulated on the
home screen with a tinted translucent fill, border and scrim.

## Widgets

Stacked Clock · Today Glance · Month Calendar · Weather Now ·
**Battery Ring (live)** · Tasks · **Pinned Note (live)** · Daily Quote ·
Photo Frame · Countdown · Quick Toggles · Habit Streak ·
World Clock · Pomodoro · Now Playing · Favourite Contacts ·
App Shortcuts · Expense Snapshot · Steps & Activity · Sun & Moon ·
Search Bar · Photo Slideshow

Permissions are requested only when a widget needs one (e.g. Health
Connect for Steps, notification access for Now Playing).

## Testing

```bash
dart format .
flutter analyze   # stricter-than-baseline lints, must be clean
flutter test      # unit + widget + layout + corruption tests
```

Layout regression tests pin the shell geometry at phone and desktop
sizes (a past blank-page bug came from a centring wrapper swallowing
the bottom-navigation slot — see `test/layout_test.dart`). Persisted
data decodes tolerantly: corrupt or old saves degrade field-by-field
to defaults instead of crashing or wiping other widgets.

## Release checklist

- [ ] Choose final application ID; update Android config (app name is
      Material 0; the Dart package name stays `widget` for now)
- [ ] Configure release signing with a real keystore (never commit it)
- [ ] Build debug APK, install on a real device/launcher
- [ ] Verify Battery Ring + Pinned Note pin / resize / reboot / editor updates
- [ ] Decide weather provider (or keep user-entered, labelled)
- [ ] Obtain written Pixabay permission before enabling download/set
- [ ] Deploy the Pixabay proxy; confirm no key in repo or APK
- [ ] Add store screenshots (gallery, editor, Quick Toggles)
- [ ] Bump version in `pubspec.yaml` and update `CHANGELOG.md`

See [CONTRIBUTING.md](CONTRIBUTING.md), [SECURITY.md](SECURITY.md)
and [CHANGELOG.md](CHANGELOG.md).
