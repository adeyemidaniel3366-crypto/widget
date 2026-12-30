# Material 0 — expressive Android widgets & wallpapers

Material 0 is a Flutter app with a gallery of 25 customisable,
functional widget designs and a Pixabay wallpaper section, built with
[material_3_expressive](https://pub.dev/packages/material_3_expressive)
(`^1.2.5`). Design background: [DESIGN_RESEARCH.md](DESIGN_RESEARCH.md).

> **Import rule:** this app imports `package:material_ui/material_ui.dart`,
> never `package:flutter/material.dart` — material_3_expressive requires it.

## Features

- **25 functional widget faces** — live and interactive in the gallery,
  editor and My Widgets (tick tasks, check in habits, run the
  Pomodoro, rotate the slideshow…). They look the same in the app as on
  the home screen; `test/preview_match_test.dart` compares the two.
- **Filled in by the phone, not typed:** steps, the song playing in any
  app, calendar events, local weather, sun times, battery, storage,
  connection toggles, installed apps, contacts and gallery photos. Each
  asks for access only when you connect it, and says so when there is
  nothing to show.
- **Search Bar searches where you choose:** Google, Bing, DuckDuckGo,
  Brave, Ecosia or Yahoo, in any browser on the phone or the Google app,
  by typing or by voice.
- **App Shortcuts and Search open real apps.** Toggles open the matching
  Android panel, because Android lets only the system flip them.
- **Content inputs** for what only you know (to-do items, note text,
  countdown target, expenses, captions, step goal), with inline
  validation and immediate preview.
- **Any colour** — full picker (swatches, HSV sliders, hex) for widget
  background, widget accent and app accent; nothing is remapped.
- **Four appearance modes** — White (exact `#FFFFFF`), OLED black
  (exact `#000000`), Translucent (see-through panels
  over your own wallpaper on Android), System.
- **Every widget goes on the home screen**, as a native Kotlin/Jetpack
  Glance widget. The phone's widget list has three blank ones, 2×2, 4×2
  and 4×4: place one, tap it, and choose from the widgets of that size.
  The editor and My widgets add one that is already filled in.
- **Pixabay photos and videos** with contributor credit and 24h caching.

## Honest status

| Area | State |
|---|---|
| Gallery / editor / My Widgets / settings / onboarding | ✅ functional in app + web preview |
| 25 home-screen widgets (Glance, 2x2/4x2/4x4, resize, pin request + manual fallback) | ✅ drawn at every size in CI, and one pinned on an emulator; not yet tried on a physical phone |
| Two widgets of the same design | ✅ each its own: duplicate it in My widgets, then choose the copy |
| Photos and videos (search/categories/popular/latest, credit, favourites) | ✅ with the built-in Pixabay key (below) |
| Download / set as wallpaper | ✅ in the app for public domain photos; others download on Pixabay, then set from the gallery |
| Weather | Open-Meteo, from the approximate location or a chosen city |
| Steps | Google Play services step recording; counts from when you connect it |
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
the browser only stores its configuration locally.

## Setup

Requires Flutter ≥ 3.47 (Dart ^3.14.2 line; developed on Flutter 3.50.4).

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

### Pixabay key

The owner chose to build a key into the app so nobody is asked for one.
It sits in `lib/features/wallpapers/data/pixabay_source.dart`, which means
it is public: anyone can copy it from this repository or from the APK, and
everyone shares its request limit. If it is abused, get a new one from
[pixabay.com/api/docs](https://pixabay.com/api/docs/) and replace it there,
or override it for one build:

```bash
flutter run --dart-define=PIXABAY_KEY=your_key_here
```

Responses are cached for 24 hours, search is debounced, and HTTP 429 shows
a friendly retry message.

### Optional: a proxy, so the key stays private

To keep the key out of the app, point the wallpaper source at a small
proxy (e.g. a Cloudflare Worker) that:

1. holds `PIXABAY_KEY` as a server secret,
2. forwards `GET /api/` and `GET /api/videos/` with the same parameters (`q`, `category`,
   `order`, `page`, `per_page`, `image_type=photo`,
   `orientation=vertical`, `safesearch=true`),
3. caches each request + response for 24 hours,
4. passes through rate-limit headers and 429s.

### Downloading photos

[Pixabay's terms](https://pixabay.com/service/terms/) do not allow
distributing its content unchanged, and name wallpapers as an example.
Content published before 9 January 2019 is public domain (CC0) and exempt.
So the app saves and sets those photos itself (`isPublicDomainUpload`),
and for the rest opens the photo's Pixabay page, where the download is
free. "Set as wallpaper" then takes the photo from the phone's gallery.
With written permission from Pixabay, every photo can use the direct way.

## Getting the APK

Ready-made builds are on the
[Releases page](https://github.com/adeyemidaniel3366-crypto/widget/releases).
The *Build Android APK* workflow builds each push and opens the app on
an emulator; running it by hand also publishes a release. These builds
are signed with a temporary key, so remove an older copy before
installing a newer one.

```bash
flutter build apk --release    # needs JDK 17 + Android SDK
```

Release signing is still the template debug config: add your keystore
before shipping. `minSdk` is 23+ (Jetpack Glance 1.2 requirement).

## Architecture

Feature-first, clean-ish layers:

```
lib/
  app/            providers (Riverpod), router + shell (go_router)
  core/           theme/appearance, storage interface, weather interface
  features/
    widgets/      catalog (25), config + content, gallery/editor/my-widgets, faces
    battery/      battery state wording
    native_widgets/  home_widget bridge descriptors for Glance widgets
    wallpapers/   source interface, Pixabay client (dio), screens
    settings/ onboarding/
android/.../CatalogWidget.kt   shared base of the native Glance widgets
               TimeWidgets.kt, ActionWidgets.kt, RefreshWorker.kt (weather, steps)
```

Home-screen widgets are native Kotlin/Jetpack Glance surfaces; Flutter
renders gallery/editor previews and mirrors each widget's config to the
native side as a JSON snapshot via `home_widget` SharedPreferences.
Widgets cannot blur what is behind them, so Translucent on the home
screen is a see-through dark fill.

## Widgets

Stacked Clock · Today Glance · Month Calendar · Weather Now ·
Battery Ring · Tasks · Pinned Note · Daily Quote ·
Photo Frame · Countdown · Quick Toggles · Habit Streak ·
World Clock · Pomodoro · Now Playing · Favourite Contacts ·
App Shortcuts · Expense Snapshot · Steps & Activity · Sun & Moon ·
Search Bar · Photo Slideshow · Water Tracker · Year Progress · Agenda

Permissions are requested only when a widget needs one (e.g. Health
Connect for Steps, notification access for Now Playing).

## Testing

```bash
dart format .
flutter analyze   # stricter-than-baseline lints, must be clean
flutter test      # unit + widget + layout + corruption tests
cd android && ./gradlew :app:testDebugUnitTest   # draws every native widget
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
- [ ] Verify the widgets pin / resize / reboot / editor updates
- [ ] Decide weather provider (or keep user-entered, labelled)
- [ ] Optional: ask Pixabay for written permission to download every photo in the app
- [ ] Replace the public Pixabay key, or move it behind a proxy (above)
- [ ] Add store screenshots (gallery, editor, Quick Toggles)
- [ ] Bump version in `pubspec.yaml` and update `CHANGELOG.md`

See [CONTRIBUTING.md](CONTRIBUTING.md), [SECURITY.md](SECURITY.md)
and [CHANGELOG.md](CHANGELOG.md).
