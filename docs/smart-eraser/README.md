# Smart Eraser — Foundation (28/12/2026)

This branch is an assisted local-first MVP, not an unattended account eraser. It never submits external requests, follows email links, logs in, or claims platform-confirmed deletion. Never test against real accounts without separate authorization and verification of the service's conditions.

## Start
- Flutter: existing build flow. Open Smart Eraser using the trash icon in the top bar or ELIMINA on a discovered service. Select the catalog recipe, attest ownership/impact, choose a local alias, then open the official guide manually.
- Legacy Windows Python: start the existing local FastAPI app, select Smart Eraser in the toolbar (/eraser). Requires existing dependencies plus httpx for tests. Keep binding to localhost.
- Both clients use the same bundled 20-service catalog. Their local databases are separate, not synced. Flutter schema migration 3→4 is additive. Existing evidence and status are not deleted.
- Cues: a submitted request, confirmation email, privacy request, user-reported closure, user-reported data deletion, partial retention, unresolved case, and local cancellation are separate states. Reminder dates are indicative and never promote jobs automatically. Local alias distinguishes multiple accounts; it is not proof of identity.
- GDPR draft is reviewed and sent manually using the verified provider's official channel. No document, password, email body, or token stored in erasure jobs.

## Compliance and gates
- Owner consent and provider automation permission are distinct. All 20 catalog recipes are either unverified or prohibited for live automation. No API/browser executor enabled. No CAPTCHA/MFA/SSO bypass, no cookie extraction. Booking, Airbnb, Discord documented restrictions in feasibility study.
- Email subject analyzer is a manual local hint (not an authenticated verification). The legacy Windows UI additionally offers an explicitly requested Gmail metadata-only check for pending jobs, with existing read-only credentials, matching mailbox, domain/date filtering, at most 20 messages, bounded quota retry and aggregated hints only. No subject/body/link/OTP returned or persisted. From header is not authentication; no job state changes or automatic link opening. Android/Web automatic monitor and validated platform evidence require further provider-specific tests and a privacy review.
- Article 17 GDPR is conditional; article 12 response deadline is usually one month and may be extended in specific circumstances. Drafts are not legal advice. Before commercial launch: legal review, provider terms, privacy notice, retention/deletion policy, Google OAuth verification, DPIA assessment and security audit.
- Existing legacy Gmail credentials storage/scanning and unrelated endpoints are NOT audited or changed by this patch. Do not expose the legacy app outside loopback. Smart Eraser mutation endpoints require a per-process token and reject foreign origins/hosts.
- Catalog maintenance: review source/region/public terms before every connector release; bundled recipes only, no remote scripts; unknown sites remain manual research.
- External provider execution is deliberately blocked until an applicable authorized API/automation channel is verified. Next: sandbox provider fixtures, contract tests, real-account test only with explicit separate approvals and policy validation. Browser adapters should default deny and stop on MFA or unexpected screens.

## Test checklist for next session
1. Install APK from this branch build, if signed and available. Verify launch, existing Google identity/consent, bounded scan and rate limiting on device (not re-proven by this change).
2. Open Smart Eraser from top bar and discovered account; catalog contains twenty recipes. Verify filters and unknown service fallback.
3. Create sample aliases without real credentials; attempt duplicate and distinct alias; restart app; coda and historical events persist; original findings survive migration.
4. Record waiting email, submitted, privacy request, reported closure/data deletion, unresolved and cancel. Check no direct prepared→erased transition and no automatic deadline completion. Do not log back into a pending account.
5. Paste synthetic email subject only (confirm, cancel/undo, received, completed, unrelated). Verify no job state changes and no links open. On legacy Windows separately test the optional Gmail metadata check with a development mailbox and explicit consent; it must reject mailbox mismatch and never return original subjects or link data.
6. Generate GDPR draft; ensure nothing sent. Remove local history; ensure external state unaffected.
7. For Windows run Python suite, local UI and CSRF/host guards. For Flutter run generated Drift schema, analyzer, widget/database tests and signed Android/Web/Windows builds in CI.
8. No live deletion test without a separate approved disposable account and a provider-authorized procedure.
