# Contributing

Thanks for helping improve Widget.

## Ground rules

- **Imports:** use `package:material_ui/material_ui.dart`, never
  `package:flutter/material.dart` (material_3_expressive requires it).
- **No secrets:** never commit API keys, keystores or tokens. The
  Pixabay key is local-dev only via `--dart-define=PIXABAY_KEY=...`;
  release goes through a proxy. See README.
- **Licence gate:** download/set-wallpaper stays feature-flagged off
  until written Pixabay permission is confirmed. Do not enable it.
- **Honest labelling:** only Battery Ring pins natively today. Do not
  claim other widgets pin, and keep weather labelled user-entered
  until a provider is chosen.
- **Appearance spec:** White is exact `#FFFFFF`, OLED is exact
  `#000000`. Any user-chosen colour must be honoured as picked.

## Workflow

1. Branch from `main` (`feat/...`, `fix/...`).
2. Make the change; keep faces working in gallery, editor and
   My Widgets, and check phone + desktop widths.
3. Run the full gate before opening a PR:

   ```bash
   dart format .
   flutter analyze   # must be clean
   flutter test      # must all pass
   flutter build web --release --base-href /widget/
   ```

4. Add or update tests for behaviour you change — especially
   persistence, validation and layout. The layout regression tests in
   `test/layout_test.dart` must stay green.
5. Update `CHANGELOG.md` under an Unreleased heading.
6. Open a PR describing what changed and how you verified it.
   Merging to `main` deploys the web preview automatically.

## Style

- Follow the stricter lints in `analysis_options.yaml`.
- Prefer no new packages; justify any addition (maintenance, size,
  licence) in the PR.
- Interactive controls need semantics labels and ≥48dp touch targets.
- Persisted data must decode tolerantly: old or corrupt saves degrade
  to defaults, never crash.
