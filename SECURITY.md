# Security policy

## Reporting a vulnerability

Please report security issues privately to the repository owner via
GitHub (Security → Report a vulnerability, if enabled, or a private
message to the owner). Do not open a public issue with exploit details
or with any secret values.

Include: what you found, where, and how to reproduce it. You should
receive an acknowledgement within a few days.

## Secrets

- No API keys, tokens, keystores or passwords are committed to this
  repository, and none should ever be added.
- The Pixabay API key is supplied only at local run time via
  `--dart-define=PIXABAY_KEY=...`. Release builds must call Pixabay
  through a proxy that holds the key server-side, because a key
  inside an APK can be extracted.
- If you believe a secret has been committed, treat it as compromised:
  rotate/revoke it first, then report it privately.

## Data handling

- Widget configurations, favourites metadata and the wallpaper
  response cache are stored only on the user's device.
- Favourites store attribution metadata, never expiring Pixabay URLs.
- Permissions are requested only when a widget needs one.
- Download/set-wallpaper remains disabled until written Pixabay
  permission is confirmed (licence compliance, see README).

## Supported versions

Only the latest release on `main` is supported. The web preview is a
development build and should not be treated as a production service.
