# Drift dependency spike

## Purpose

Validate the dependency and SDK baseline for the local SQLite persistence proof of concept before introducing database code or changing the UI repository implementation.

## Selected packages

- `drift: ^2.32.1` — relational persistence and typed SQL access.
- `drift_flutter: ^0.3.0` — Flutter-aware database opening on native platforms and Web.
- `drift_dev: ^2.32.1` — schema/code generation.
- `build_runner: ^2.4.13` — runs Drift code generation.

The package lower bounds are chosen from stable releases compatible with Dart 3.5 or newer. Pub resolves the newest versions compatible with the Dart SDK installed by CI. The app SDK lower bound is therefore raised from 3.3 to 3.5 to reflect the selected dependency baseline.

## Scope of this commit

This is a dependency-resolution spike only. It does not yet:
- create or open a database;
- replace the in-memory repository;
- persist demo data;
- alter the Accounts UI;
- add or transmit any Gmail data.

The in-memory repository remains the active implementation until the database proof of concept passes.

## Web requirements to validate

Drift Web requires both a matching `sqlite3.wasm` module and a Drift worker generated or downloaded from the same Drift release. These assets must be placed under the Flutter app's `web/` directory and served with the correct WASM MIME type. Depending on browser storage support, Drift uses the Origin Private File System API or an IndexedDB-backed shared-worker fallback.

COOP/COEP headers can enable the more capable storage implementation, but they can interfere with popup-based authentication flows. Do not enable them globally until Gmail OAuth popup behavior has been tested on target browsers.

## Next acceptance gates

1. Confirm dependency resolution in GitHub Actions.
2. Add Drift schema for findings and evidence, including enum serialization and schema version 1.
3. Add repository CRUD/status persistence tests using an in-memory SQLite executor.
4. Add native database opening and verify Android, iOS, Windows and macOS builds.
5. Add WebAssembly and worker assets matched to the resolved Drift version; verify browser persistence, reload behavior and offline operation.
6. Only after these checks, switch the UI from the in-memory repository to the persistent implementation.

## Privacy boundary

The local SQLite database is for user findings and evidence. Gmail access tokens remain in platform secure storage, not SQLite. Email content, sender addresses, subjects and scan details must not be sent to the backend or stored in PostgreSQL.
