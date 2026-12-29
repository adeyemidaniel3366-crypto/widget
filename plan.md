# Plan — Material 3 Expressive pass

The gallery looks like one purple rectangle copied 22 times. Settings, chips, cards and the navigation pill all inherit the same Material purple seed (`#6750A4`) plus a surface tint, so nothing has its own shape. Buttons are flat.

## What changes

1. **Kill purple everywhere.** Default accent becomes warm amber (`#F0A202`). The accent picker drops violet, indigo and magenta. Saved purple seeds are rewritten to amber on load. Surfaces are neutral ink / warm paper with `surfaceTint: transparent`, so cards stop washing purple even when an accent is selected.
2. **Real widget faces.** The home list stops using the shared “icon tile + two lines” fallback. Each of the 22 designs draws the layout it will actually have on a home screen: stacked numerals, month grid, weather hero, checklist, paper note, quote, photo frame, countdown, toggles, habit week, world clocks, focus timer, now playing, contacts, app grid, spend bars, step ring, sun arc, search field, slideshow. Weather and glance use clearly marked sample data so the face is visible before a provider is chosen.
3. **Depth on controls.** Primary, filter and pin actions use a raised button: top highlight, darker lower lip, cast shadow, press-in. Settings appearance is four raised cards instead of purple radios. Selected accent swatches get a double ring.
4. **Expressive shell, still one accent.** Large corners, tight display type, a pill navigation indicator, and a search field with an inset well. One accent on neutral surfaces — not a new rainbow.

## Files

- `lib/core/theme/appearance.dart` — seed, retired purples, accent list
- `lib/core/theme/expressive_theme.dart` — neutral schemes and control themes
- `lib/core/theme/depth_button.dart` — raised buttons and accent dots
- `lib/features/widgets/domain/widget_config.dart` — default accent
- `lib/features/widgets/presentation/widget_preview.dart` — frame + shadow
- `lib/features/widgets/presentation/widget_faces.dart` — 22 distinct faces
- `lib/app/app.dart`, gallery, settings, editor, onboarding, wallpaper placeholders

## Out of scope

Native Glance implementations for the other 21 widgets, Pixabay download, and a live weather provider. Those stay as they are; only the preview and the app chrome change.
