# Digital Footprint Cleaner — Flutter app

This directory contains the new multiplatform client scaffold. It is intentionally
separate from the existing Python/Windows prototype in `app/`.

## Current status

- Flutter Material 3 application shell.
- Responsive navigation: bottom navigation on narrow screens and navigation rail
  on wider screens.
- Initial dashboard and placeholder sections for accounts, email scan, and privacy.
- Account findings and user decisions are wired to the local Drift/SQLite repository.
- The production app starts with an empty local database; sample records are used only by automated UI tests.
- No real email data is loaded.
- Gmail OAuth and scanning are not implemented.
- The backend is not called by the Flutter client.

## Run locally

Install the Flutter SDK and the platform toolchains required by your target.
From this directory:

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```

For Windows desktop, enable Windows desktop support in Flutter and run
`flutter run -d windows` from a Windows development environment.

## Privacy boundary

Do not add Gmail tokens, email content, sender addresses, subjects, or scan
evidence to backend requests. The OAuth flow and secure token storage must be
validated per platform before implementing the Gmail connector.
