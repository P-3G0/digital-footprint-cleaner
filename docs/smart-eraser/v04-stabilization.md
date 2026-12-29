# v0.4 development checkpoint — 2026-12-29

Baseline: signed Android 0.3.5+8, commit cd48e9e98fbe9462bb636c934d99e15107a1dce4. Real device report: 94 recovered entries, second scan completed at 500 messages; 4 catalog matches, 104 unclassified domains, 29 new findings. These numbers do not establish ownership. No account has been deleted.

## Increment 1

- Separate probable accounts (lifecycle/security evidence or explicit user confirmation) from weak sender, links, marketing and transactional evidence.
- Keep existing SQLite rows/statuses; compact expandable details and visual group for explicitly known service domains. Experteer regional domains are listed in its [official terms](https://eu.experteer.com/terms/terms_of_use).
- Block Google/Gmail identity in queue selection, job creation, transition and old queue links.
- Require explicit confirmation for weak findings before batch deletion; a batch still requires ownership and impact consent. No external operation or account deletion is performed by tests.
- Regression tests cover legacy records, status of 173 new records on Android, signed release canonical plus incompatible status fixture, weak evidence and protected domain.

## Next increment (not yet implemented)

- Explicit continuation beyond 500, using stable Gmail page cursor and query snapshot; commit cursor only after findings saved. Bind cursor to verified mailbox; never store access token or message content. Handle cursor expiration with explicit restart without losing previous results; skip spam/trash by default.
- Durable progress and total scanned across sessions, pause/resume at page boundaries, historical evidence reclassification without destroying decisions, safe selective deletion instructions/official routes.
- Do not distribute new APK until Flutter unit/widget, Android integration and signed APK regressions are green.
