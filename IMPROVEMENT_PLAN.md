# Improvement plan — widgets, UI, UX, features

Audit of the app as of 2026-12-29 (v1.2.0, Phase 3A branch). Every item
below is grounded in a specific face, editor field, or screen in the
code — file/function references are given so each item can be picked
up without re-auditing.

**How this relates to other docs:** [ROADMAP.md](ROADMAP.md) is the
phase plan (native Glance rollout, data providers, release). This
plan is the *quality* backlog: what to improve about the 22 widget
faces themselves, the app's UI/UX, and missing features — regardless
of native phase. Items that belong to a ROADMAP phase say so instead
of duplicating it.

**Priority key:** P0 = fix soon (misleading or broken-feeling),
P1 = high value, P2 = structural, P3 = later/polish.
**Effort:** S ≈ under a day, M ≈ a few days, L ≈ a week or more
(relative, for one developer).

## Principles this audit applies

1. **Honest data labelling.** Typed/sample values must say so on the
   face (Battery Ring and Weather already do this well — see
   `_batteryFace` "Preview values…", `_weatherNow` "entered by you").
2. **Preview = native parity.** Anything the editor offers must do
   something on the face it is offered for.
3. **No fake affordances.** If it looks tappable, the tap must do the
   thing it appears to promise — or the copy must not promise it.
4. **Respect saved work.** Destructive actions need undo; corrupt
   saves already degrade per-field (keep it that way).
5. **Accessible by default.** 48dp targets, semantics, text-scale
   safety and reduced-motion are already the house standard — new
   work must meet it too.

## Headline findings (top 10)

| # | Finding | Where | Pri |
|---|---|---|---|
| 1 | Contacts/shortcuts taps *promise* a call/open but only show a SnackBar | `_contacts`, `_shortcuts` in `widget_faces.dart` | P0 |
| 2 | Only **one instance per widget design** — configs are keyed by design id, so two different Task lists (or two notes) are impossible | `providers.dart`, `app_storage.dart`, routes | P0 (design) |
| 3 | Editor appearance controls are silently dead on some faces (Pinned Note ignores mode/accent/background entirely; photo faces hide the frame) | `editor_screen.dart` vs `_pinnedNote(c)`, `_photoBox` | P0 |
| 4 | No contrast check when the user picks accent/background colours — unreadable combinations are one picker away | `color_picker.dart`, `widget_preview.dart` (only fg flips) | P1 |
| 5 | Gallery grid uses a fixed 372dp tile extent, but preview height grows with text scale (up to 1.6×) — clipping risk at large accessibility sizes | `gallery_screen.dart` `SliverGridDelegateWithFixedCrossAxisCount` | P1 |
| 6 | Several taglines promise what faces don't render: Weather "hourly strip", Steps "active minutes", Photo Frame "expressive shape crops", Search "apps, widgets, web" (face searches widgets only) | `widget_catalog.dart` vs faces | P0 (copy) |
| 7 | Quick Toggles presents typed sample device details (chip/storage/Android version) as if they were the real device — no on-face labelling | `_quickToggles`, its editor fields | P0 (copy) |
| 8 | Three different selection patterns coexist (DepthButton filters, ChoiceChips, bespoke mode cards) | gallery / editor+wallpapers+onboarding / settings | P1 |
| 9 | Onboarding copy is stale ("Battery Ring pins today" — Pinned Note also pins) and shows icons instead of the actual live faces | `onboarding_screen.dart` | P1 |
| 10 | `AppearanceSettings.dynamicColor` is persisted but never read (`dynamicColoring: false` is hardcoded) — dead setting | `appearance.dart`, `app.dart` | P2 |

---

## Part A — Widget-by-widget improvements

Scorecard: what works today in-app, then the top improvement per
widget. Native-Glance sequencing for every widget lives in
ROADMAP.md Phase 3; items here are face/editor improvements that
apply regardless of phase.

| # | Widget | Works today | Top improvement | Pri | Effort |
|---|---|---|---|---|---|
| 1 | Stacked Clock | Live ticking, seconds toggle w/ adaptive ticker | Native tap → Clock app; week-number option | P2 | S |
| 2 | Today Glance | Date, typed event/time/temp, honestly labelled | Real calendar read (in-context permission) | P2 | L |
| 3 | Month Calendar | Real month grid, today marker, one typed event line | Per-day event dots from an editable events list | P1 | M |
| 4 | Weather Now | Typed temp/condition/city/high/low, labelled | Condition→icon mapping + °C/°F toggle; fix "hourly strip" claim | P0 | S |
| 5 | Battery Ring | Native Glance ✅, preview honestly labelled ✅ | Low-battery colour escalation on native ring | P2 | S |
| 6 | Tasks | Tick on face, full add/remove/edit in editor | "Clear done" + overflow count on face | P1 | S |
| 7 | Pinned Note | Native Glance ✅ | Paper-tint + text-size choices (content-level, not frame) | P1 | S |
| 8 | Daily Quote | Custom quote or bundled rotation via face button | Date-seeded quote-of-the-day (auto-rotates daily) | P1 | S–M |
| 9 | Photo Frame | URL photo + caption, graceful placeholder | Real shape crops (arch/circle/squircle) + photo picker | P1 | M/L |
| 10 | Countdown | Days-left ring, target date editor | Real progress fraction (start date in editor) | P1 | M |
| 11 | Quick Toggles | Dashboard face, tiles flip locally | Label sample device data on face; real device-info bridge | P0/P1 | S/M |
| 12 | Habit Streak | One-tap check-in, week dots, streak maths | Month heatmap at 4×4 | P2 | M |
| 13 | World Clock | Editable city set, live times | DST handling (or label "standard time"); day/night marker | P1 | M |
| 14 | Pomodoro | Start/pause/reset on face, wall-clock robust | Completion notification + preset chips (15/25/50) | P1 | S/M |
| 15 | Now Playing | Simulated playlist, play/pause/skip, auto-advance | "Sample playlist" face label; per-track durations | P0/P1 | S |
| 16 | Favourite Contacts | Name/phone editor, helpful empty-phone guidance | Actually dial/message (`tel:`/`sms:`) + contact picker | P0/P1 | M |
| 17 | App Shortcuts | Name list editor | Actually open apps (app picker w/ packages) or fix copy now | P0 | S→L |
| 18 | Expense Snapshot | Add expense (face + editor), today/week totals, 7-day bars | Edit/delete entries, categories, budget bar | P1 | M |
| 19 | Steps & Activity | Ring, goal, +/−100 on face | Date-stamp steps (today-only, resets daily); drop or add "active minutes" | P1 | S |
| 20 | Sun & Moon | Real moon phase from date ✅, sun arc from typed times | Compute sunrise/sunset from location (pure Dart solar maths) | P2 | M |
| 21 | Search Bar | Genuinely searches the catalog, opens editor | Honest hint copy ("Search widgets…") until native app/web search | P0 | S |
| 22 | Photo Slideshow | URL list + captions, 4s auto-advance, reduced-motion aware | Interval setting + page dots; photo picker (shared with #9) | P1 | S/M |

### Clock & date family

- **Stacked Clock** (`_stackedClock`): the adaptive ticker (1s with
  seconds, 20s without) is the right pattern — reuse it as the model
  for other ticking faces. Improvements: optional week number in the
  date line; editor is just two switches, fine. Native tap-to-Clock
  belongs to ROADMAP 3D.
- **Month Calendar** (`_monthCalendar`, `_calendarCell`): grid and
  today marker are correct, but "agenda" is currently *one typed
  string* (`event`) shown beside the month. Highest-value face
  upgrade in the app: an editable events list in the editor
  (date + label rows, like `_tasksEditor`/`_expensesEditor` already
  do), dots on those days in the grid, and the next event under the
  month at 4×4. This needs no permission and no provider decision,
  unlike Today Glance's calendar read.
- **Countdown** (`_countdown`): the ring fraction is a heuristic
  (`1 - days/60`, clamped) — a 10-day and a 55-day countdown look
  almost identical. Add an optional start date in
  `_countdownEditor` so progress = elapsed/total is real. Also:
  "🎉 passed" state exists; a "repeat yearly" (birthdays) toggle is
  cheap once start/target exist. Multiple countdowns at 4×4 needs
  instance/content lists (see F1).
- **World Clock** (`kWorldCities`, `cityTime`): offsets are
  standard-time only (acknowledged in code) — London/New York can be
  an hour wrong half the year. Decide: adopt a tz database (new
  dependency decision, see Decisions) or label faces "standard time".
  Add an AM/PM + day/night cue per city if not present at all sizes.

### At-a-glance family

- **Today Glance** (`_todayGlance`): honest ("You set this"), but the
  widget is only as good as typed values. Real calendar access is
  the P2/ROADMAP-3D item; until then, allow a fully blank event
  state to read "Nothing planned" (fallback already exists).
- **Weather Now** (`_weatherNow`): three quick wins — (a) the icon is
  always `wb_cloudy_outlined` regardless of condition text: map
  condition keywords (sun/cloud/rain/storm/snow/fog) to icons, S;
  (b) a °C/°F unit toggle in the editor (values are strings today —
  store unit + number, format on face), S–M; (c) tagline says
  "hourly strip" but the wide face shows High/Low/Now stats — either
  fix the tagline or add an editable hourly list (temp per hour,
  6–8 entries) like other list editors. Provider itself: ROADMAP
  Phase 4.
- **Daily Quote** (`_quote`, `kBundledQuotes`): rotation is manual
  (refresh button, bundled quotes only). Make it a true *daily*
  quote: pick by date-seeded index (`daysSinceEpoch % length`,
  offset by the existing `index` so the button still works),
  persisted via the existing 12-hour WorkManager task's remit rather
  than a widget-side tick. Optional typography treatments (serif
  italic vs mono caps) from DESIGN_RESEARCH §quotes as an editor
  choice — M, only if quote becomes a flagship face.
- **Sun & Moon** (`_sunMoon`, `moonPhase`): moon phase is genuinely
  computed — the most "real" glance widget today. Weakness is the
  typed sunrise/sunset strings. A compact solar-position calculation
  (NOAA approximation, ~80 lines of pure Dart, unit-testable against
  known cases) from a user-entered lat/lon (or device location later)
  removes the typing and powers "next: sunset 18:41 · in 2h" copy.
  Visual: shade the moon disc by illumination instead of a static
  icon (the `_ArcPainter` for the sun shows the pattern).

### Productivity family

- **Tasks** (`_tasks`, `_tasksEditor`): editing is complete
  (add/remove/tick). Face gaps: no "and N more" overflow indicator
  when the list exceeds the face, completed tasks stay inline
  forever, and there's no clear-done action. Add overflow count +
  "Clear done" (editor row + face footer at 4×4). Due dates/priority
  are scope the app hasn't promised — only add if instances (F1)
  don't satisfy users first.
- **Pinned Note** (`_pinnedNote`): now native ✅. Remaining: the
  editor's appearance section does nothing to this face (see U1) —
  move the useful choices *into content*: paper tint (cream classic,
  white, kraft, slate) and body text size (S/M/L). Empty-body
  placeholder already diverges from preview (native shows "Tap to
  add your note", preview shows blank) — align them.
- **Pomodoro** (`_pomodoro`): wall-clock `endsAt` design is robust
  (survives ticker gaps). Missing: any signal when the timer
  finishes (face just stops at 0), session/cycle dots, and duration
  presets (slider-only today — 15/25/50 chips are S). Finish-signal
  is F7 (notifications).
- **Expense Snapshot** (`_expenses`, `expenseTotals`,
  `_expensesEditor`): today/week/last-7 maths is solid. Gaps:
  entries can be added but managing them (edit/delete) is minimal —
  bring the editor list to parity with `_tasksEditor` (row delete
  with undo, X4); categories + a monthly budget bar turn it from a
  tally into a tool (F9). Currency is a free-text symbol (default
  `₦`) — fine, but `formatMoney` rounds to whole units; keep ledger
  precision if budgets arrive.

### Media family

- **Photo Frame** (`_photoBox`): tagline promises "expressive shape
  crops" but every photo renders in the same 18dp rounded rect.
  Implement shape choice (rounded rect / arch / circle / squircle
  via `ClipRRect`+`BorderRadius` extremes or a `clipPath`) in the
  editor — M, high visual payoff, and it becomes the shared path for
  Slideshow. Bigger item: URL-typing is the only way to supply a
  photo; the Android photo picker (F2) removes the worst friction
  in the whole app.
- **Photo Slideshow** (`_slideshow`, `_slideshowEditor`): fixed 4s
  interval (editor slider 2–30s = S), no visible position indicator
  (dots using the accent colour = S), tap advances but nothing
  signals that (dots solve discoverability). Pause-on-hold is
  unnecessary complexity — skip.
- **Now Playing** (`_nowPlaying`): charming simulation, but the face
  never says it's simulated (Battery/Weather set the precedent:
  one muted footnote line = S). Per-track lengths (`Title|Artist|3:24`
  in the editor text format) replace the fixed 210s constant = S.
  Artwork square is decorative until a MediaSession bridge exists
  (ROADMAP 3E).

### System family

- **Quick Toggles** (`_quickToggles`): the dashboard design is the
  app's showpiece, and the editor honestly says "type your device
  details" — but the *face* presents a chip name, storage GB and
  Android version as if live. Add the same footnote pattern
  ("Sample device details — values you type"), then replace typing
  with the device-info bridge (F5). Toggle copy must also stay
  honest natively: torch can toggle; Wi-Fi/Bluetooth/location
  deep-link to Settings (DESIGN_RESEARCH rule) — in-app flipping is
  local-state only and should say so once, in the editor note
  (it nearly does; tighten wording).
- **App Shortcuts** (`_shortcuts`): the editor stores display names
  only, and the face's SnackBar claims "Opening X…" while opening
  nothing (P0 honesty, violates Principle 3). Interim S fix: copy
  becomes "“X” will open here from the Android app" — but the real
  fix is F4 (store package/activity from a launcher app picker).
  Colour blocks use `Color.lerp(accent, black, i*0.12)` per slot —
  with real app icons this goes away.
- **Search Bar** (`_SearchFace`): genuinely useful in-app (catalog
  search → editor). The default hint "Search apps, widgets, web"
  overpromises — change the default hint to "Search widgets…"
  (S) until the native phase can search apps/web for real.

### Health & money family

- **Habit Streak** (`_habit`, `habitStats`): check-in/uncheck,
  week dots with check icons (not colour-alone ✅), today is
  border-marked. At 4×4 the check-in date list can render a month
  heatmap for free (data already exists) — M. Multiple habits =
  F1 instances, don't hack a second habit field in.
- **Steps & Activity** (`_steps`): the number is a typed value that
  never resets — tomorrow it still shows yesterday's steps as
  today's. Date-stamp it (`stepsDate` = todayKey) and reset to 0 on
  a new day = S, and label it "entered by you" until Health Connect
  (ROADMAP 3E). Tagline promises "active minutes" the face doesn't
  show — add the field or fix the tagline (S).
- **Favourite Contacts** (`_contacts`): tap shows SnackBar
  "Call Ada: 123" but doesn't dial (P0 honesty). `url_launcher`
  tel:/sms: makes the copy true (new dependency — see Decisions);
  long-press/second button for "Message" keeps faces uncluttered.
  Contact picker (F3) removes phone-error class entirely. The
  empty-phone SnackBar guidance is the pattern App Shortcuts
  should copy today.

---

## Part B — UI improvements

- **U1 (P0, S–M) Editor controls that do nothing.** The editor shows
  Size/Appearance/background/accent/opacity/radius for every widget,
  but `_pinnedNote(c)` ignores all of it (cream paper always),
  photo faces cover the frame, and Slideshow uses accent only for
  indicators. Per-widget editor behaviour: hide or disable sections
  that can't affect the face, with a one-line reason ("Pinned Note
  always uses the paper face — pick a tint under Content" once
  paper tints exist). Frame background *is* visible as the margin
  around the paper/photo on the home screen, so keep bg/opacity for
  those, but say so. Files: `editor_screen.dart` appearance section,
  `content_editor.dart` (tints live there).
- **U2 (P1, S–M) Contrast guard in colour picking.** Nothing checks
  readability: `_palette` flips foreground for custom backgrounds,
  but a user can pick an accent that's invisible on their chosen
  background. Add a WCAG-ratio helper (relative luminance already
  used via `computeLuminance`) in `color_picker.dart`: non-blocking
  warning chip near the picker ("Low contrast — accent on widget
  background") when accent-vs-effective-bg < 3:1 (large text/shapes)
  — never block saving, matching the tolerant-decode philosophy.
  Unit-test the ratio maths.
- **U3 (P1, S–M) One selection pattern.** Gallery filters use
  `DepthButton`, editor Size/Mode and wallpaper order/categories
  use `ChoiceChip`, Settings modes use bespoke `_ModeCard`s,
  onboarding uses `ChoiceChip`. Pick one system (recommendation:
  `DepthButton` compact for filters/actions per the expressive
  direction, `_ModeCard`-style cards only for appearance modes
  where the preview matters) and sweep. Also fixes focus/selected
  semantics inconsistencies between the patterns.
- **U4 (P1, S) Gallery "pins live" signalling + grid safety.**
  (a) Native-ready is currently encoded only in the footer button
  label ("Pin…" vs "Edit") — add a small "Pins live" pill on the
  tile and an All / Pins live / Preview filter row, with counts.
  (b) `mainAxisExtent: 372` is fixed while `WidgetPreview` height
  scales to 1.6× with text scaling — at large font sizes tiles can
  clip. Derive extent from the size/text-scale, or fall back to
  the one-column list above a scale threshold. Add a layout test
  at 1.6× (pattern exists in `layout_test.dart`).
- **U5 (P1, M) Editor structure.** It's one long scroll (preview →
  Content → Size → Appearance → two pickers → two sliders). The
  sticky save bar is good; the preview scrolling away is the pain.
  Convert Content/Size/Appearance into collapsible sections
  (Content expanded, Appearance collapsed by default after first
  edit) *or* a Content | Look segmented control — collapsible is
  less disruptive to the dirty-state flow. Animate preview height
  changes when Size changes (currently a jump).
- **U6 (P1, S–M) Wallpaper detail honesty/polish.** The raw
  `pageUrl` is shown as long SelectableText — replace with a
  proper "View on Pixabay" action (needs a URL-launch decision,
  shared with F3) and keep contributor text. Disabled download/set
  buttons when the flag is on read as broken ("wiring next phase")
  — acceptable, but prefer hiding them behind the existing
  explanatory card until they work.
- **U7 (P1, M) Onboarding shows the real product.** Pages explain
  widgets with a generic icon tile while the app's best asset —
  live interactive faces — sits unused. Embed real `WidgetPreview`
  faces (Battery Ring, Tasks, Pinned Note) on page 1 (they're
  tappable there, which *demonstrates* the concept), fix the stale
  "Battery Ring pins today" copy, and add a final "Try a live
  face" action that deep-links into the Battery Ring editor.
  Page 3's liveapplying mode chips are the pattern to keep.
- **U8 (P2, M) My Widgets density/reorder.** Full-height ticking
  previews are delightful but heavy to scan. Add a compact/list
  toggle (mini preview + name + Edit/Delete) reusing the same
  faces at small height, and drag-to-reorder (ids are an ordered
  list already; `restore(index, id)` shows index-aware ops exist).
  Duplicate needs F1.
- **U9 (P2, S) Settings dead field + missing defaults.** Remove or
  implement `dynamicColor` (don't persist settings nothing reads).
  Add "Widget defaults" (default accent/size/corner radius for new
  configs) wired into `configFor`'s fallback — today new widgets
  always start amber/4×2/28dp regardless of the user's app accent.
  Also surface storage: "Clear wallpaper cache" exists; show
  wallpaper-favourites count here since the screen is titled
  "Favourites & downloads".
- **U10 (P2, M–L) Split the two monoliths.** `widget_faces.dart`
  (2,235 lines, 22 faces + `_FaceHost` switch) and
  `content_editor.dart` (835 lines) are the maintenance bottleneck
  for every item above. Split by family (`faces/clock_faces.dart`,
  `faces/media_faces.dart`, …; `content/*_editor.dart`) behind the
  existing `buildWidgetFace`/`ContentEditor` APIs, no behaviour
  change, existing tests as the safety net. Do this *before* the
  native-parity work in ROADMAP 3B–3E multiplies touch points.
- **U11 (P0, S) Sample-data footnote pattern.** Standardise the
  muted 10sp footnote already used by Battery ("Preview values…")
  and Weather ("entered by you") into one helper, and apply to:
  Quick Toggles device details, Now Playing playlist, Steps
  number. One copy pass, big honesty win.
- **U12 (P2, M) Face text-scale sweep.** Faces mix fixed sizes,
  `FittedBox` (clock) and `Flexible`/ellipsis ad hoc. Add layout
  tests per face at 1.3×/1.6× text scale + 4×4 size (the enterprise
  suite tests scaling generally; per-face overflow is the gap) and
  fix offenders with `Flexible`/`maxLines` discipline.

---

## Part C — UX improvements

- **X1 (P0, S) Stop promising actions that don't happen.** Contacts
  ("Call Ada: …" doesn't dial) and Shortcuts ("Opening X…" doesn't
  open) — either wire the intent (F3/F4) or change copy to describe
  what the tap *does* today. Audit every SnackBar in
  `widget_faces.dart` against Principle 3.
- **X2 (P1, S) Discoverability hints on faces.** Most controls look
  tappable (checkboxes, tiles, buttons ✅). Exceptions: Slideshow
  tap-to-advance (add dots, A), quote refresh is icon-only when
  bundled (tooltip exists ✅ — keep), Habit uncheck-by-retap is
  invisible (the button label flips to "Checked ✓" — add semantics
  hint "tap again to undo"). Gallery subtitle "tap a face, it
  works" + editor hint carry the rest; don't add banners.
- **X3 (P0 design / P2 build) Multiple instances.** The single
  biggest UX ceiling: one Tasks list, one note, one countdown per
  device, forever (`Map<String, WidgetConfig>` keyed by design id;
  `MyWidgetsNotifier` dedupes). Users reasonably expect "Add
  another Tasks — Work". This is F1 below — listed here because it
  changes flows everywhere: editor route becomes
  `/editor/<instanceId>`, My Widgets gains Duplicate + rename,
  gallery "Edit" creates/opens the (single) default instance.
- **X4 (P1, S) Undo coverage.** My Widgets removal has Undo ✅.
  Destructive editor actions don't: task-row delete
  (`_tasksEditor`), expense entries, city/contact/app removals.
  Standard SnackBar-with-Undo (or restore-at-index like
  `MyWidgetsNotifier.restore`) for each. Editor discard already
  confirms ✅.
- **X5 (P1, S–M) Empty-face states.** Gallery/MyWidgets/Favourites
  empty states are good. Faces themselves: zero tasks, zero
  expenses, no contacts/apps, blank note — each should render a
  muted one-liner ("No tasks yet — add one in Edit") instead of
  blank space, so a pinned widget never looks broken. Sweep all
  22 faces once.
- **X6 (P1, S) Photo-load failure copy.** `errorWidget` shows a
  broken-image icon over the gradient. Swap caption to "Photo
  couldn't load — check the URL in Edit" when the error widget
  shows (stateful photo box). Minor, but URLs will rot.
- **X7 (P2, M) Screen-reader summary for previews.** `WidgetPreview`
  has no merged semantics — a screen reader walks every face
  control in gallery order. Offer a `semanticsLabel` (design name +
  state summary, e.g. "Battery Ring, 82%, charging") that collapses
  the subtree in gallery/MyWidgets contexts while keeping controls
  focusable in the editor. Habit week dots: add "today" to the
  selected day's semantics (border alone is visual-only).
- **X8 (P2, S) First-run path to success.** Onboarding ends at the
  gallery (22 lazy faces — fine perf-wise). A "Try a live face"
  deep-link (U7) shortens time-to-first-interaction, which is the
  app's whole pitch.
- **X9 (P2, S) Save-state visibility in editor.** Dirty state is
  only the "•" on Save-only. A subtle "Unsaved changes" in the top
  bar subtitle when dirty (the discard dialog already protects
  work) — S, only if it doesn't fight `AppTopBar`'s capped scaler.
- **X10 (P3) Settings findability.** Favourites is reachable from
  Settings and the Wallpapers app bar ✅. Leave it.

---

## Part D — Feature improvements

- **F1 (P2, L) Multiple widget instances — the structural feature.**
  Schema v3: configs keyed by *instance id*; `WidgetConfig` gains
  the design id as a field distinct from instance id (today
  `widgetId` conflates both). Migration in `_migrateIfNeeded`
  (existing hook): wrap each current config as instance
  `<designId>-1`. Editor route `/editor/:instanceId`; gallery opens
  the default instance or a chooser; My Widgets entries become
  instances (Duplicate, rename, reorder per U8). Native constraint
  to design around: `home_widget` updates by receiver name hit
  *all* instances of a Glance widget, and each pinned instance
  reads the same prefs key today — per-instance snapshots need a
  key per instance + Glance state mapping (home_widget's
  `HomeWidgetGlanceState` is app-wide prefs; GlanceAppWidget
  `GlanceId` distinguishes instances but joining them to instance
  ids needs care). Spike this mapping before committing to F1
  build; Battery/Pinned Note are the testbeds. Unlocks: two task
  lists, work+personal notes, two countdowns, habit**s**.
- **F2 (P1, L) Photo picker for Photo Frame/Slideshow.** Replace
  URL-only input with the Android Photo Picker (no broad storage
  permission) and a web file input, storing copied files in app
  storage (favourites already assume on-device files; Pixabay URLs
  are never persisted because they expire — same rule). Content
  gains `localPath` alongside `url`; faces prefer local. Dependency
  decision (picker package vs platform channel) — see Decisions.
- **F3 (P1, M) Contact actions + picker.** `tel:`/`sms:` intents
  (shared URL-launch decision with U6), then a system contact
  picker for `_contactsEditor` (Android; web keeps manual entry).
  Makes #16's copy true and removes phone-typo errors
  (`isValidPhone` stays as the manual-entry guard).
- **F4 (P2, L) App picker for Shortcuts/Search.** Query launcher
  activities (`<queries>` intent in the manifest — currently only
  `PROCESS_TEXT` is declared), store package+activity in content,
  face tiles show real icons (drawable → bitmap) and open the app.
  Android-only; on web the editor shows a disabled explanation.
  Interim: X1 copy fix.
- **F5 (P1, M) Device-info bridge for Quick Toggles.** Small
  platform channel (or reuse `home_widget` prefs): device model,
  Android version, storage free/total (`StatFs`), battery %.
  No permission needed. Face/editor switch from "type your device
  details" to live values with the U11 footnote reserved for the
  manual override. Kotlin side is ~100 lines next to
  `BatteryRingWidget.kt`'s `readBattery` patterns.
- **F6 (P2, M) Widget-tap deep links.** Native widgets currently
  open the app home. Pass a launch URI per widget so tapping
  Pinned Note opens *its editor* (Glance `actionStartActivity`
  intent data → `MainActivity` → Flutter deep link, or
  home_widget's launch-URI support). Also the entry point for
  3C interactive Glance actions later.
- **F7 (P2, M–L) Notification framework.** One in-context request
  helper (permission only when the widget enables it, per the
  app's rule): Pomodoro completion, optional habit reminder time,
  countdown-day-of alert. Reuses the 12h WorkManager task for
  scheduling checks; needs `POST_NOTIFICATIONS` handling and a
  web/no-op degrade. Sequence after F6 (tap → app) so alerts land
  somewhere useful.
- **F8 (P1, S–M) Date-driven content refresh.** Quote-of-the-day
  (A/Daily Quote), countdown yearly-repeat, Tasks "new day" view,
  Steps daily reset (A/Steps) — all are the same pattern: content
  derived from `todayKey(now)` at read time, no storage churn.
  The midnight-boundary case matters: faces tick every 30s and
  `_FaceHost` rebuilds, so date-derived content rolls over live in
  preview; native widgets refresh via the existing periodic +
  save/boot updates (ROADMAP 3B covers Countdown there).
- **F9 (P2, M) Expense budgets/categories/export.** Category field
  per entry (default "General"), monthly budget amount in editor
  with a spend-vs-budget bar on the face, month total line, and
  CSV export via share sheet. Depends on entry management (X4)
  landing first so the data model is touched once.
- **F10 (P1, S–M) Export/import + share.** Export all configs +
  favourites as one JSON file (Web: download; Android: share
  sheet) and import with the existing tolerant decoders. Per-widget
  share actions where content is the point (copy note text, copy
  quote with attribution). This is also the cheap backup story
  until drift (ROADMAP Phase 4) exists.
- **F11 (P1, M) "Widget defaults" setting.** Default accent, size,
  corner radius, and mode for newly created configs, stored in
  `AppearanceSettings`-adjacent prefs and consulted by
  `configFor`. Pairs with U9. S–M.
- **F12 (P3, L) Localisation readiness.** All user-facing strings
  are hardcoded, and `defaultContent` samples are personalised
  (Lagos weather, `₦`, Lagos-first world clocks). Decide the
  ambition: (a) neutralise samples only (S — centralise constants,
  keep English), or (b) full l10n via `flutter_localizations`
  (L — string extraction across faces/editors). Recommend (a) now,
  (b) only with a release-market decision.
- **F13 (P2, L) Health Connect for Steps.** ROADMAP 3E item;
  listed here so the Steps face work (date-stamp, labelling) is
  sequenced before it. Health Connect permission flow +
  `SCHEDULE`… step reads via Health Connect APIs; manual ±100
  becomes the web/preview fallback.
- **F14 (P2, M) Drift (storage) — trigger-based.** Already in
  ROADMAP Phase 4; F1 (instances) + F2 (files) are the triggers
  that make single-JSON-blob SharedPreferences the wrong shape.
  The `AppStorage` interface is the seam; schema-version bumps
  ride `_migrateIfNeeded`.

---

## Suggested sequence

**Sprint 1 — honesty & quick wins (mostly S):**
X1 copy fixes · U11 footnotes (Quick Toggles, Now Playing, Steps) ·
tagline/hint fixes (Weather, Steps, Search) · weather condition
icons + unit toggle · U4a gallery "Pins live" pill/filter ·
onboarding stale copy (U7 copy part) · Steps date-stamp · Pomodoro
presets · Slideshow interval + dots.

**Sprint 2 — editor & face quality (S–M):**
U1 dead-controls handling · U2 contrast guard · X5 empty-face sweep ·
X4 undo coverage · Tasks overflow/clear-done · Month Calendar event
dots · Countdown real progress · Pinned Note tints/text size ·
Daily Quote date-seeding (F8).

**Sprint 3 — capability (M):**
F3 contact intents (decide URL-launch dep) · F5 device-info bridge ·
F11/U9 widget defaults + dead-field cleanup · U5 editor sections ·
U4b grid-extent fix + tests · U12 text-scale sweep.

**Sprint 4 — structural (L, design first):**
F1 instances spike (Glance per-instance mapping) → build ·
U10 monolith split (before or interleaved with F1) ·
F2 photo picker · F6 tap deep links.

**Then:** ROADMAP 3B–3E native rollout absorbs F4/F7/F13/F14 at
their phases; F9/F12 follow product decisions.

## Decisions needed from the owner

1. **New dependencies?** The app is deliberately lean. `url_launcher`
   (F3/U6), a photo-picker route (F2), and a timezone database
   (World Clock DST) each need a yes/no. Platform-channel-only
   alternatives exist for F3/F2 at higher build cost.
2. **Multiple instances (F1):** worth the structural cost now, or
   after the native rollout? It changes storage, routing, editor,
   My Widgets, and native snapshots at once.
3. **Sample-data localisation (F12):** neutralise samples now, or
   commit to full l10n with a target market?
4. **Dynamic colour:** implement (feed system accent into
   `dynamicColoring`) or delete the setting (U9)? Currently neither.
5. **Quote typography pack** (A/Daily Quote): flagship polish or
   restraint?

## Definition of done (applies to every item above)

- Preview and native behaviour match, or the divergence is labelled
  on the face itself (Principle 1/2).
- New controls meet the enterprise baseline: 48dp targets,
  semantics, text-scale-safe, reduced-motion respected.
- Tolerant persistence: new content keys decode with defaults;
  schema bumps migrate in `_migrateIfNeeded`.
- Tests: unit for maths/parsers, catalog/bridge parity when native
  flags change, layout tests at 1.6× text scale for face changes.
  `flutter analyze` clean, `flutter test` green.
- README honest-status + CHANGELOG updated when user-visible.
