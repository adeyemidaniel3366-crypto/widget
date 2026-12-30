# Security policy

## Reporting a vulnerability

Please report security issues privately to the repository owner via
GitHub (Security → Report a vulnerability, if enabled, or a private
message to the owner). Do not open a public issue with exploit details
or with any secret values.

Include: what you found, where, and how to reproduce it. You should
receive an acknowledgement within a few days.

## Secrets

- No tokens, keystores or passwords are committed to this repository,
  and none should ever be added.
- One exception, chosen by the owner: the Pixabay API key is built into
  the app and is public. It can only search Pixabay. If it is abused,
  replace it in `pixabay_source.dart`, or move it behind the proxy
  described in README.
- If you believe a secret has been committed, treat it as compromised:
  rotate/revoke it first, then report it privately.

## Data handling

- Widget configurations, favourites metadata and the wallpaper
  response cache are stored only on the user's device.
- Favourites store attribution metadata, never expiring Pixabay URLs.
- Permissions are requested only when a widget needs one.
- The app saves or sets a photo only when the user asks for that one.
  Which photos it may save itself is a licence matter, see README.

## Supported versions

Only the latest release on `main` is supported. The web preview is a
development build and should not be treated as a production service.
