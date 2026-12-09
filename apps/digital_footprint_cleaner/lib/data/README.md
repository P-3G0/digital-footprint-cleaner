# Local data layer

The account-finding persistence proof of concept uses Drift over SQLite.

- Schema version: 2
- Tables: account findings and their evidence
- Finding status and evidence type are stored as enum names.
- Evidence rows reference their finding with cascade deletion.
- Finding plus evidence insertion is transactional.
- Finding confidence is constrained to the inclusive range 0–1 by application
  validation and SQLite triggers.
- Gmail tokens are deliberately outside this database and belong in platform
  secure storage.

Generate Drift sources from the app directory:

```sh
dart run build_runner build --delete-conflicting-outputs
```

The generated `app_database.g.dart` is produced by CI before analysis and tests.
The production UI uses `DriftAccountFindingRepository` backed by the local
database and starts with an empty database. Sample records are reserved for
automated UI tests.

`AppDatabase.defaults()` is the platform-aware Drift entry point for native
platforms. Web must not be treated as production-ready until the matching
Drift WASM and worker assets are configured and browser persistence is tested.
The constructor accepting a custom executor remains available for isolated
tests.

The Android proof of concept currently performs Google identity verification
and a separate Gmail read-only consent check. It uses the Gmail access token
only in the native layer to call the profile endpoint; the token is not returned
to Dart or persisted. The secure credential-store abstraction is not wired into
this flow. A platform-independent `GmailScanCoordinator` now defines the
bounded processing contract: at most 100 messages from the last 365 days, with
only sender-domain aggregates passed into classification and local persistence.
It rejects malformed aggregates and avoids duplicate service findings. This is
currently domain logic covered by fake-provider tests; there is not yet a live
Android Gmail message-listing/metadata provider, token refresh, or UI scan action.
No mailbox scan is started by the app.
