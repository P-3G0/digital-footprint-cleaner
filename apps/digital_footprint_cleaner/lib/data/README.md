# Local data layer

The account-finding persistence proof of concept uses Drift over SQLite.

- Schema version: 1
- Tables: account findings and their evidence
- Finding status and evidence type are stored as enum names.
- Evidence rows reference their finding with cascade deletion.
- Finding plus evidence insertion is transactional.
- Gmail tokens are deliberately outside this database and belong in platform secure storage.

Generate Drift sources from the app directory:

```sh
dart run build_runner build --delete-conflicting-outputs
```

The generated `app_database.g.dart` is produced by CI before analysis and tests.
The production UI still uses the demo in-memory repository until platform-specific
database opening and Web worker/WASM setup are validated.
