# Widget — expressive Android widgets & wallpapers

A Flutter Android app with a gallery of 22 customisable home-screen
widget designs and a Pixabay wallpaper section, built with
[material_3_expressive](https://pub.dev/packages/material_3_expressive)
(`^1.2.5`). Design background: [DESIGN_RESEARCH.md](DESIGN_RESEARCH.md).

> **Import rule:** this app imports `package:material_ui/material_ui.dart`,
> never `package:flutter/material.dart` — material_3_expressive requires it.

## Status

| Area | State |
|---|---|
| Gallery (22 widgets, by category, search) | ✅ |
| Widget editor (mode/accent/opacity/radius/size, live preview) | ✅ |
| Appearance: White / OLED / Translucent / System + dynamic colour | ✅ in-app |
| **Battery Ring home-screen widget** (Kotlin + Jetpack Glance, 2x2/4x2/4x4, resize, tap-to-open, pin request + manual fallback) | ✅ code complete, needs on-device verification |
| Other 21 widgets | Gallery + editor previews only — native Glance versions are later phases, they do **not** pin yet |
| Wallpapers (search/categories/popular/latest, credit, favourites) | ✅ UI + Pixabay client; needs a key (below) |
| Download / set wallpaper | ⛔ feature-flagged **off** until written Pixabay permission |
| Weather widgets | Provider undecided — interface + honest unavailable state |
| Local storage | SharedPreferences behind an interface; drift is the planned DB |

## Web preview (GitHub Pages)

**Live development preview:
https://adeyemidaniel3366-crypto.github.io/widget/**

Every push to `main` (or a manual run of the
*Deploy web preview to GitHub Pages* workflow) builds the app with
`flutter build web --release --base-href /widget/` and deploys
`build/web` via GitHub Actions. No build output is committed to the
repository.

> **One-time activation (repo owner):** the Muse GitHub App does not
> have permission to create workflow files, so the workflow ships as a
> template at
> [`docs/deploy-pages.workflow.yml`](docs/deploy-pages.workflow.yml).
> Copy its contents into a new file at
> `.github/workflows/deploy-pages.yml` on `main`
> ([create it on GitHub](https://github.com/adeyemidaniel3366-crypto/widget/new/main?filename=.github/workflows/deploy-pages.yml)),
> then set **Settings → Pages → Build and deployment → Source:
> GitHub Actions**. The workflow then runs on that push and on every
> later push to `main`.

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

Without a key the Wallpapers tab shows a configure state — no fake results.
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
    widgets/      catalog (22), config, gallery/editor/my-widgets, previews
    battery/      battery state wording + home_widget bridge
    wallpapers/   source interface, Pixabay client (dio), screens
    settings/ onboarding/
android/.../BatteryRingWidget.kt   native Glance widget
```

Home-screen widgets are native Kotlin/Jetpack Glance surfaces; Flutter
renders gallery/editor previews and mirrors each widget's config to the
native side as a JSON snapshot via `home_widget` SharedPreferences.
Widgets cannot backdrop-blur, so Translucent mode is simulated on the
home screen with a tinted translucent fill, border and scrim.

## Widgets

Stacked Clock · Today Glance · Month Calendar · Weather Now ·
**Battery Ring (live)** · Tasks · Pinned Note · Daily Quote ·
Photo Frame · Countdown · Quick Toggles · Habit Streak ·
World Clock · Pomodoro · Now Playing · Favourite Contacts ·
App Shortcuts · Expense Snapshot · Steps & Activity · Sun & Moon ·
Search Bar · Photo Slideshow

Permissions are requested only when a widget needs one (e.g. Health
Connect for Steps, notification access for Now Playing).
