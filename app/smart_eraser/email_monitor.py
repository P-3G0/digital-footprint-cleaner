"""Explicit, read-only Gmail metadata check. No link following or state changes.

The caller supplies an already-authorized Gmail client. Results are indications
only; a matching From header does not prove message authenticity or ownership.
"""
import datetime as dt
from email.utils import parseaddr
import json
import random
import time

from .engine import classify_subject

ELIGIBLE = {"awaitingEmail", "waitingProvider", "privacyPending"}
LIMIT = 20


def _retryable(exc):
    status = getattr(getattr(exc, "resp", None), "status", None)
    if status == 429:
        return True
    if status != 403:
        return False
    try:
        error = json.loads(exc.content)["error"]
        reasons = {e.get("reason") for e in error.get("errors", [])}
        return bool(reasons & {"rateLimitExceeded", "userRateLimitExceeded"})
    except (ValueError, TypeError, KeyError, AttributeError):
        return False


def execute(request, sleep=time.sleep):
    for attempt in range(3):
        try:
            return request.execute()
        except Exception as exc:
            if attempt == 2 or not _retryable(exc):
                raise
            sleep((2 ** attempt) + random.random())


def monitor(service, job, expected_mailbox, *, sleep=time.sleep):
    if job["state"] not in ELIGIBLE:
        raise ValueError("Monitor only a submitted or awaiting-email operation")
    expected = expected_mailbox.strip().casefold()
    if "@" not in expected or len(expected) > 254:
        raise ValueError("Provide the expected mailbox")
    users = service.users()
    profile = execute(users.getProfile(userId="me"), sleep)
    if profile.get("emailAddress", "").casefold() != expected:
        raise ValueError("The authorized mailbox does not match")
    domain = job["domain"]
    # Domain originates from the bundled catalog, not the user or message.
    consent_time = dt.datetime.fromisoformat(job["consent_at"])
    since = int(consent_time.timestamp())
    result = execute(users.messages().list(
        userId="me", q=f'from:{domain} after:{since}',
        maxResults=LIMIT, includeSpamTrash=True), sleep)
    counts = {key: 0 for key in ["confirmation", "cancellationUndo", "completion", "received", "unknown"]}
    examined = 0
    for item in result.get("messages", [])[:LIMIT]:
        message = execute(users.messages().get(
            userId="me", id=item["id"], format="metadata",
            metadataHeaders=["From", "Subject"]), sleep)
        if int(message.get("internalDate", 0)) < since * 1000:
            continue
        headers = {h["name"].lower(): h.get("value", "") for h in message.get("payload", {}).get("headers", [])}
        sender = parseaddr(headers.get("from", ""))[1]
        host = sender.rsplit("@", 1)[-1].casefold() if "@" in sender else ""
        if host != domain and not host.endswith("." + domain):
            continue
        examined += 1
        counts[classify_subject(headers.get("subject", ""))] += 1
    return {"examined": examined, "hints": counts,
            "truncated": bool(result.get("nextPageToken")),
            "verified": False}
