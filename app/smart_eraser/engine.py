"""Catalog, policy gate, and local durable tracking; no site calls."""
from pathlib import Path
from contextlib import contextmanager
import calendar
import datetime as dt
import json
import re
import sqlite3
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "apps/digital_footprint_cleaner/assets/erasure_catalog.json"
DB = ROOT / "footprint.db"
TERMINAL = {"reportedClosed", "reportedErased", "partialRetention", "cancelled"}
STATES = {"prepared", "awaitingEmail", "waitingProvider", "privacyPending",
          "reportedClosed", "reportedErased", "partialRetention", "unresolved", "cancelled"}


def load_catalog(path=CATALOG):
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    by_domain = {}
    for item in data:
        url = urlparse(item["guide"])
        if (url.scheme != "https" or not url.hostname or url.username or url.password
                or url.port is not None or item["policy"] not in {"unverified", "prohibited"}
                or item["domain"] in by_domain):
            raise ValueError("Invalid catalog recipe")
        by_domain[item["domain"]] = item
    return by_domain


def require_automation_permission(recipe):
    # No approved live provider exists in the bundled catalog.
    raise PermissionError("Live automation is disabled pending a validated provider agreement.")


def account_label(value):
    value = value.strip().lower()
    if not re.fullmatch(r"[a-z0-9][a-z0-9 _-]{0,39}", value):
        raise ValueError("Use a local alias, not personal credentials.")
    return value


def can_transition(current, target):
    if current not in STATES or target not in STATES or current == target or current in TERMINAL:
        return False
    if target == "cancelled":
        return True
    if current == "prepared":
        return target in {"awaitingEmail", "waitingProvider", "privacyPending", "unresolved"}
    if current == "awaitingEmail":
        return target in {"waitingProvider", "privacyPending", "unresolved"}
    return target not in {"prepared", "awaitingEmail"}


def classify_subject(subject):
    s = subject.lower()
    patterns = [
        ("cancellationUndo", r"cancel (your |the )?(deletion|request)|reactivat|riattiv|annulla.*(elimin|cancell)|restore account"),
        ("confirmation", r"confirm.*(delet|eras|clos)|conferm.*(elimin|cancell|chius)"),
        ("completion", r"(account|data).*(has been|have been|successfully).*(deleted|erased|closed)|account.*(eliminato|cancellato|chiuso)"),
        ("received", r"(request|richiesta).*(received|submitted|ricevuta|inoltrata)"),
    ]
    return next((kind for kind, pattern in patterns if re.search(pattern, s)), "unknown")


def privacy_draft(recipe):
    return (
        f"Oggetto: Richiesta di cancellazione dati personali — {recipe['name']}\n\n"
        "Desidero esercitare il diritto alla cancellazione dei dati personali ai sensi "
        "dell'art. 17 GDPR, qualora applicabile. Vi chiedo di chiudere il mio account "
        "[identificativo da compilare sul canale ufficiale], cancellare i dati "
        "associati, indicare eventuali dati conservati con motivi e tempi, "
        "e confermare l'esito.\n\nCordiali saluti."
    )


def reminder(now, target, recipe):
    if target == "waitingProvider" and recipe.get("waitDays") is not None:
        return (now + dt.timedelta(days=recipe["waitDays"])).isoformat()
    if target == "privacyPending":
        month = now.month % 12 + 1
        year = now.year + (now.month == 12)
        return now.replace(year=year, month=month,
                           day=min(now.day, calendar.monthrange(year, month)[1])).isoformat()
    return None


class Store:
    def __init__(self, path=DB, clock=None):
        self.path = path
        self.clock = clock or (lambda: dt.datetime.now(dt.timezone.utc))
        with self.connect() as conn:
            conn.executescript("""
                CREATE TABLE IF NOT EXISTS smart_erasure_jobs (
                    id INTEGER PRIMARY KEY,
                    domain TEXT NOT NULL, account_label TEXT NOT NULL,
                    recipe_version INTEGER NOT NULL, state TEXT NOT NULL,
                    consent_at TEXT NOT NULL, updated_at TEXT NOT NULL, due_at TEXT,
                    UNIQUE(domain, account_label)
                );
                CREATE TABLE IF NOT EXISTS smart_erasure_events (
                    id INTEGER PRIMARY KEY,
                    job_id INTEGER NOT NULL REFERENCES smart_erasure_jobs(id) ON DELETE CASCADE,
                    state TEXT NOT NULL, created_at TEXT NOT NULL
                );
            """)

    @contextmanager
    def connect(self):
        conn = sqlite3.connect(self.path, timeout=10)
        conn.row_factory = sqlite3.Row
        conn.execute("PRAGMA foreign_keys=ON")
        try:
            with conn:
                yield conn
        finally:
            conn.close()

    def prepare(self, domain, label, ownership, impact):
        if ownership is not True or impact is not True:
            raise ValueError("Ownership and impact confirmation required")
        recipe = load_catalog()[domain]
        label = account_label(label)
        now = self.clock().isoformat()
        with self.connect() as conn:
            conn.execute("BEGIN IMMEDIATE")
            row = conn.execute("SELECT id FROM smart_erasure_jobs WHERE domain=? AND account_label=?",
                               (domain, label)).fetchone()
            if row:
                return row["id"]
            cursor = conn.execute("""INSERT INTO smart_erasure_jobs
                (domain, account_label, recipe_version, state, consent_at, updated_at)
                VALUES (?,?,?,'prepared',?,?)""", (domain, label, recipe["version"], now, now))
            job = cursor.lastrowid
            conn.execute("INSERT INTO smart_erasure_events(job_id,state,created_at) VALUES(?,?,?)",
                         (job, "prepared", now))
            return job

    def list(self):
        with self.connect() as conn:
            return [dict(row) for row in conn.execute(
                "SELECT * FROM smart_erasure_jobs ORDER BY updated_at DESC,id DESC")]

    def transition(self, job_id, expected, target, attested):
        if attested is not True:
            raise ValueError("Attestation required")
        with self.connect() as conn:
            conn.execute("BEGIN IMMEDIATE")
            job = conn.execute("SELECT * FROM smart_erasure_jobs WHERE id=?", (job_id,)).fetchone()
            if not job or job["state"] != expected or not can_transition(expected, target):
                raise ValueError("Invalid or stale transition")
            recipe = load_catalog()[job["domain"]]
            if recipe["version"] != job["recipe_version"]:
                raise ValueError("Recipe version changed; review required")
            now = self.clock()
            conn.execute("UPDATE smart_erasure_jobs SET state=?,updated_at=?,due_at=? WHERE id=?",
                         (target, now.isoformat(), reminder(now, target, recipe), job_id))
            conn.execute("INSERT INTO smart_erasure_events(job_id,state,created_at) VALUES(?,?,?)",
                         (job_id, target, now.isoformat()))

    def history(self, job_id):
        with self.connect() as conn:
            return [dict(row) for row in conn.execute(
                "SELECT state,created_at FROM smart_erasure_events WHERE job_id=? ORDER BY id", (job_id,))]

    def forget(self, job_id):
        with self.connect() as conn:
            conn.execute("DELETE FROM smart_erasure_jobs WHERE id=?", (job_id,))
