# Changelog

All notable changes to this project are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/);
versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.9.1] - 2026-12-31

### Fixed
- Quick Toggles Wi-Fi, Bluetooth, and Data buttons now reliably open the
  corresponding system connectivity panel or Settings screen on Android 11+
  (added `<queries>` visibility entries, exported-activity checks, and
  per-candidate intent fallbacks).
- Quick Toggles buttons in both the app and home-screen widget now
  highlight when Wi-Fi, Bluetooth, Data, or Location are enabled.

## [1.9.0] - 2026-12-30

### Changed
- The phone's widget list now has three widgets instead of 25: small
  2×2, wide 4×2 and large 4×4. A new one is blank. Tap it and the app
  shows every widget that comes in that size; the one you choose
  appears on the home screen.
- Tapping a widget on the home screen opens that widget in the app, where
  "Change widget" shows something else in its place.
- Every placed widget is its own: two notes can say different things.
- The gallery shows the widgets in 2×2, 4×2 or 4×4, and "Add to home
  screen" places the size you are looking at.
- Widgets placed with an earlier version have to be placed again.

### Fixed
- Tapping a widget could open the app on an error page.

## [1.8.0] - 2026-12-30

### Added
- The Search Bar on the home screen opens a search box: type, or tap
  the microphone and speak. Type an address such as wikipedia.org to
  open it straight away.
- Choose where it searches: Google, Bing, DuckDuckGo, Brave, Ecosia or
  Yahoo, in your default browser, any other browser on the phone, or
  the Google app.
- Also new since 1.6.0: drag to reorder in My widgets (1.7.0).

### Fixed
- In the app's search, the keyboard's Search key now searches the web.

## [1.7.0] - 2026-12-30

### Added
- Drag to reorder in My widgets: drag the handle, long-press a card,
  or use Move up / Move down in its menu. The order is saved and
  survives restarting the app.

## [1.6.0] - 2026-12-30

### Added
- Download photos, and set one as your home screen, lock screen or both.
  Public domain photos are saved by the app; the others open on Pixabay,
  where the download is free, and are then set from your gallery.
- Countdown shows how much of the wait is over when it has a start date.
- Quick Toggles shows free storage, battery and system on the home screen.

### Changed
- The widgets in the app now look the same as on the home screen: same
  layout, sizes, text, icons and colours.
- A widget starts at the size your phone places it at.

### Fixed
- The quote's font, the note's paper colour and the note's text size now
  reach the home screen.
- Screen readers can find and press Add on every widget card, and the
  app's other large buttons.

## [1.5.0] - 2026-12-30

### Added
- All widgets can go on the home screen and show up in the phone's own
  widget list. Before, only six of 22 did.
- "Add to home screen" on every card in My widgets.
- Three new widgets: Water Tracker, Year Progress and Agenda.
- The phone's widget list shows a picture of each widget.
- Wallpapers load without a key of your own, and there are videos too.
- Buttons on the home screen: start the focus timer, count a glass of
  water, control music, switch the torch, call a contact, open an app.

### Changed
- What you tick or count on the home screen is saved back to the app.
- Home-screen widgets update as soon as you change them in the gallery or
  in My widgets, not only from the editor.
- New installs start in Translucent with panels at 0% opacity.
- Widget background opacity goes down to 0%, and the number on the slider
  is now the real opacity. Translucent widgets start at 30%.
- Widgets follow the app's accent and appearance until you give them
  their own in the editor, including those on the home screen. "Same as
  app" and "Use app accent" switch back.
- The shade over the wallpaper adapts to how bright the wallpaper is, so
  dark wallpapers show through almost untouched.
- Home-screen widget text turns dark or light to suit the wallpaper when
  the background is see-through.

### Fixed
- Battery Ring no longer fails on Android 8.1 and older.
- Wallpaper categories match Pixabay's documented list, which has no
  architecture, abstract or technology.
- Wallpaper blur works in the web preview, and Settings says so when a
  phone has blur turned off instead of leaving a slider that does nothing.
- The 12-hour refresh no longer resets tasks and habits ticked on the home
  screen.
- Battery Ring and Pinned Note use the same colours as the other widgets.
- Changing the appearance repaints the whole page at once. The old page
  colour used to stay behind the new text, which made Translucent
  unreadable when switched on from light mode.

## [1.4.0] - 2026-12-29

### Added
- Widgets read the phone instead of typed values: today's steps, the
  song playing in any app (with cover and controls), your calendar's
  events, local weather, sunrise and sunset, and Bluetooth state.
- App shortcuts show installed apps with their real icons and open them.
- The search bar finds apps on your phone and searches the web.
- Photo Frame and Photo Slideshow take photos from your gallery.
- World Clock follows daylight saving on Android.
- An Android APK is built, opened on an emulator and published as a
  GitHub Release.

### Changed
- Navigation is four floating icon tiles instead of a labelled bar.
- Each widget has one big focal point: the clock, date, countdown and
  temperature fill their card instead of sitting in empty space.
- Weather, Sun & Moon and World Clock take the colour of the sky they
  describe, Now Playing the colour of the album cover, and every contact
  has a colour of their own.
- World Clock says how far away each city is ("+9h, tomorrow").
- Pomodoro has real breaks: five minutes, or fifteen after four sessions.
- New habits and expenses start with a prompt instead of zeros.
- Untouched widgets match the app's appearance, so light mode no longer
  shows black cards. Buttons on a widget use that widget's colours.
- Translucent mode shows your own wallpaper behind see-through panels
  on Android. Untouched widgets follow it.
- A widget with nothing to show says what to connect. Sample songs,
  steps, events and contacts are gone, and events, tracks, steps,
  weather and shortcut names can no longer be typed in.
- Editor: the preview stays pinned while controls scroll on phones, the
  colour sliders sit behind "Mix a colour", and the actions are now
  "Save" and "Add to home screen" / "Add to My widgets".
- Gallery: shorter header, standard filter chips, no blank space under
  desktop cards. 2x2 widgets preview as squares.
- My widgets: Duplicate and Reset moved to a menu; a duplicate appears
  next to its original and Reset can be undone.
- Wallpapers hides search and filters while no photo source is set up.

### Fixed
- Status and navigation bar icons are visible in light mode, and buttons
  no longer sit under the gesture bar.
- The step sensor's total since the last restart was shown as today's.
- The sun left its arc on wide Sun & Moon widgets, and a clear night
  showed a sun icon.
- Accent text was too faint to read on white widgets.
- Battery and dashboard repeated the same value and showed bare dashes.
- Native widgets failed to compile for Android.
- The app now uses the exact accent colour picked in Settings; amber
  used to appear as brown on buttons, sliders and navigation.
- Text on accent and custom backgrounds picks the more readable of
  dark ink and white (in-app and in native widgets).
- Raised buttons no longer stay pressed in after a tap.
- Messages with an action (such as Undo) dismiss themselves again.
- The editor has a way back when opened from a link or refresh.
- Saving a duplicated widget no longer replaces the original's content
  on the home screen unless you choose to add it there.
- Corrected outdated text about which widgets reach the home screen,
  permissions and live weather.

## [1.3.0] - 2026-12-29

### Changed
- Renamed the app to **Material 0** (launcher label, web preview,
  in-app titles, onboarding and a new Settings → About section).
  The Dart package name and application ID are unchanged for now.
- New Material 3 style app icon: dark ink background, cream "0" ring
  with an amber arc and dot accents — adaptive icon with a monochrome
  themed-icon layer on Android, matching SVG favicon on the web, and
  the same artwork drawn in-app.
- Device info is now read from the device (storage, battery, model,
  Android version, chip) instead of being typed in. On the web,
  battery comes from the Battery API where available and the other
  device fields show as unavailable.

## [1.2.0] - 2026-12-29

Native-widget phases begin (ROADMAP.md Phase 3).

### Added
- **Pinned Note** is now a real home-screen widget: native
  Kotlin/Jetpack Glance (2x2/4x2/4x4, resize, pin request with manual
  fallback), cream-paper face matching the in-app preview, custom
  background/opacity/corner radius honoured.
- `NativeWidgetBridge`: generalized descriptor-based bridge
  (`widgetId → receiver + prefs key`) replacing the battery-only
  bridge; editor pinning and the daily background refresh now cover
  every `nativeReady` widget. `BatteryWidgetBridge` remains as a
  typed shortcut.
- ROADMAP.md: phased plan for the remaining 20 native widgets, data
  providers, and release readiness.

### Fixed
- Overlapping widget-config saves could lose a config (load-modify-
  write race on the single JSON blob); writes are now serialized,
  with a regression test.
- Wallpaper detail route crashed on browser refresh/deep link
  (missing in-memory `extra`); it now shows a recoverable fallback.
- Battery Ring Glance widget: default accent corrected to the app
  amber (was leftover purple), custom widget background now honoured
  with luminance-flipped foreground, remaining-time wording matches
  the Dart preview exactly ("1h", not "1h 0m").

## [1.1.0] - 2026-12-29

Enterprise-quality pass.

### Added
- Inline validation for content inputs (hex colours, image URLs,
  phone numbers, numeric fields); invalid input no longer overwrites
  saved values.
- Editor: sticky save bar, unsaved-changes confirmation on back,
  save-in-progress guard, "Save only" no longer adds to My Widgets.
- My Widgets: delete with Undo (restores original position),
  empty state with a browse action.
- Gallery: two-column layout on wide screens, lazy sliver lists,
  search matches name/tagline/category with a clear button,
  empty state with clear-search action.
- Accessibility: DepthButton is a real focusable button with a 48dp
  minimum target; semantics for colour swatches, task checkboxes,
  quick toggles, appearance mode cards and wallpaper tiles;
  reduced-motion respect; text-scale-safe previews and top bar.
- Storage schema versioning with migration hook; per-entry corruption
  tolerance so one bad save cannot wipe the rest.
- Friendly error fallback instead of the red error screen.
- Expanded test suite (robustness, validation, flows, text scaling).
- README rewrite, CONTRIBUTING.md, SECURITY.md, this changelog.

### Fixed
- Face state/ticker leaking between widgets when gallery filtering
  reused elements (keys + timer restart on design change).
- Slideshow auto-advance no longer persists/rebuilds the gallery
  every few seconds; tickers run at the granularity each face needs.
- Wallpaper loading: stale responses cannot overwrite newer results,
  failed "load more" no longer skips a page, load-more hides at
  end of results.
- Expense dialog text controllers are disposed; invalid amounts
  show feedback instead of silently doing nothing.
- Images decode at bounded cache sizes instead of full resolution.
- Removed the dead "Remember dynamic colour" switch.

## [1.0.0] - 2026-12-29

- Blank-page layout fix: content-width wrapper no longer collapses
  the body or floats the bottom navigation mid-screen; layout
  regression tests added at phone and desktop sizes.

## [0.3.0] - 2026-12-29

- Any-colour picker for widget background, accent and app accent
  (purple allowed again).
- Unified top bar on every screen.
- Per-widget content inputs and functional interactive faces for all
  22 widgets; Quick Toggles redesigned as a device dashboard.

## [0.2.0] - 2026-12-29

- Merged Grok design pass: real widget faces for all 22 widgets,
  purple-free warm theme with amber accent, depth controls.
- GitHub Pages web preview with automatic deployment on push to main.

## [0.1.0] - 2026-12-29

- App foundation: Material 3 Expressive theme, four appearance modes,
  22-widget gallery and editor, My Widgets, settings, onboarding.
- Battery Ring native Kotlin/Jetpack Glance widget (only pinnable
  widget so far).
- Pixabay wallpaper section behind a licence feature flag (off),
  no API key in the repository.
