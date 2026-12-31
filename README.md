# Material 0

**Expressive Android home-screen widgets and wallpapers, built with Flutter and Jetpack Glance.**

Material 0 lets you design, customize, and place 25 interactive home-screen widgets alongside a curated wallpaper gallery. Every widget is rendered live inside the app using Material 3 Expressive styling (`material_3_expressive`) and runs natively on your Android home screen via Kotlin and Jetpack Glance.

> **Live Web Preview:** [adeyemidaniel3366-crypto.github.io/widget](https://adeyemidaniel3366-crypto.github.io/widget/)  
> **Android APK Downloads:** [GitHub Releases](https://github.com/adeyemidaniel3366-crypto/widget/releases)

---

## Purpose

Android home-screen customization often forces a choice between rigid, pre-baked widgets or bloated launchers. Material 0 gives you a clean, cohesive set of Material 3 Expressive widgets that adapt to your colors, wallpaper, and layout—while pulling real, live data from your device only when you choose to connect it.

---

## Capabilities

### 1. 25 Interactive Widgets (In-App & Home Screen)
Every widget works interactively both inside the app (Explore, Editor, and My Widgets) and directly on your Android home screen:
- **Home-Screen Slots (`2×2`, `4×2`, `4×4`):** Place a blank slot from your launcher's widget picker and tap it to choose any compatible widget, or pin a pre-configured widget straight from the editor.
- **Independent Copies:** Duplicate any widget in **My Widgets** to run multiple instances with their own content and styling (for example, two separate Pinned Notes or World Clocks).

| Category | Widgets |
|---|---|
| **Clock & Date** | **Stacked Clock** (large typographic numerals), **Month Calendar** (grid + agenda), **Countdown** (days left & progress), **World Clock** (cities with day/night cues), **Year Progress** (year completion) |
| **At a Glance** | **Today Glance** (date, next event & temperature), **Weather Now** (current temp & hourly strip via Open-Meteo), **Daily Quote**, **Favourite Contacts** (one-tap call/SMS), **Sun & Moon** (sunrise arc & moon phase), **Agenda** |
| **Productivity** | **Tasks** (tick off items in place), **Pinned Note** (quick sticky note), **Pomodoro Focus Timer** (start/pause/reset directly on the widget) |
| **Photo & Music** | **Photo Frame** (expressive crop shapes), **Photo Slideshow** (rotates photos automatically or on tap), **Now Playing** (live track info & playback controls for any media app) |
| **System** | **Battery Ring** (charging state & level), **Quick Toggles** (live Torch toggle + one-tap access to Wi-Fi, Bluetooth, Mobile Data, and Location settings with active-state indicators, storage, battery & device info), **App Shortcuts**, **Search Bar** (web & voice search across Google, Bing, DuckDuckGo, Brave, Ecosia, or Yahoo in your chosen browser) |
| **Health & Money** | **Habit Streak** (one-tap daily check-in), **Expense Snapshot** (today & weekly spend), **Steps & Activity** (step goal ring via Google Play services), **Water Tracker** (daily hydration counter) |

### 2. Live Device Integration & Privacy-First Permissions
- **On-Demand Access:** No permissions are demanded up front. Calendar, Location, Physical Activity (steps), and Notification Access (Now Playing) are requested only when you connect a widget that uses them.
- **Real Hardware & System Controls:** Toggle the camera flashlight directly from Quick Toggles, launch installed apps from App Shortcuts, dial/message Favourite Contacts, and open system connectivity panels for Wi-Fi, Bluetooth, Mobile Data, and Location.

### 3. Full Appearance & Color Customization
- **Any-Color Picker:** Choose custom swatches, HSV sliders, or exact hex values for widget backgrounds, widget accents, and the app theme.
- **Four Appearance Modes:** **White** (`#FFFFFF`), **OLED Black** (`#000000`), **Translucent** (see-through panels over your wallpaper), and **System** (follows device light/dark mode).

### 4. Wallpaper & Video Gallery
- Browse, search, and favorite photos and videos powered by **Pixabay**, complete with contributor attribution and 24-hour response caching.
- Set public-domain (CC0) photos directly as your home screen, lock screen, or both from inside the app, or open Pixabay downloads for non-CC0 media.

---

## Installation (Android)

1. Download the latest `.apk` from the [Releases page](https://github.com/adeyemidaniel3366-crypto/widget/releases) (requires Android 7.0+ / API 23+).
2. Open the APK on your device to install. *(Test releases are signed with a temporary key; uninstall any previous build before installing a newer version.)*

> **Note on Web Preview:** The [web preview](https://adeyemidaniel3366-crypto.github.io/widget/) runs the full Flutter UI in your browser, but Android-specific capabilities (home-screen pinning, Glance widgets, Torch, and live battery/system toggles) require the Android app.

---

## Development & Architecture

Material 0 uses a feature-first Flutter architecture paired with native Kotlin/Jetpack Glance widgets:

```text
lib/
  app/              # Riverpod providers, go_router navigation, app shell
  core/             # Theme/appearance, storage interface, weather & platform bridges
  features/
    widgets/        # 25-widget catalog, config/content models, gallery/editor/faces
    wallpapers/     # Pixabay client (dio), caching, wallpaper gallery
    native_widgets/ # home_widget bridge syncing JSON snapshots to Android
    battery/        # Battery state formatting
    settings/       # App preferences
    onboarding/     # First-run experience
android/.../        # Native Jetpack Glance widgets (CatalogWidget, TimeWidgets, ActionWidgets, HomeSlots)
```

> **Import rule:** This codebase imports `package:material_ui/material_ui.dart` (required by `material_3_expressive`), never `package:flutter/material.dart`.

### Local Setup & Testing

Requires **Flutter >= 3.47** (developed on 3.50.4) and **JDK 17 + Android SDK** for Android builds.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

To build a release APK or run Android Robolectric widget tests:

```bash
flutter build apk --release
cd android && ./gradlew :app:testDebugUnitTest
```

For Pixabay key configuration, proxy setup, and contributor guidelines, see [DESIGN_RESEARCH.md](DESIGN_RESEARCH.md), [CONTRIBUTING.md](CONTRIBUTING.md), [SECURITY.md](SECURITY.md), and [CHANGELOG.md](CHANGELOG.md).
