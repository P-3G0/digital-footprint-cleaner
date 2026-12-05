import sqlite3, json
from pathlib import Path
DB_PATH = Path(__file__).resolve().parent.parent / "footprint.db"

def connect():
    con = sqlite3.connect(DB_PATH)
    con.row_factory = sqlite3.Row
    return con

def init_db():
    with connect() as con:
        con.execute("""CREATE TABLE IF NOT EXISTS services (
            id INTEGER PRIMARY KEY AUTOINCREMENT, domain TEXT NOT NULL UNIQUE,
            sender TEXT, service_name TEXT, category TEXT, evidence_count INTEGER DEFAULT 0,
            latest_date TEXT, latest_subject TEXT, evidence TEXT,
            status TEXT DEFAULT 'Da verificare', unsubscribe_url TEXT,
            seen_message_ids TEXT DEFAULT '[]', confidence INTEGER DEFAULT 0,
            classification_reasons TEXT DEFAULT '[]', account_score INTEGER DEFAULT 0,
            newsletter_score INTEGER DEFAULT 0, marketing_score INTEGER DEFAULT 0,
            transactional_score INTEGER DEFAULT 0, created_at TEXT DEFAULT CURRENT_TIMESTAMP
        )""")
        existing = {r["name"] for r in con.execute("PRAGMA table_info(services)")}
        additions = {
            "confidence": "INTEGER DEFAULT 0", "classification_reasons": "TEXT DEFAULT '[]'",
            "account_score": "INTEGER DEFAULT 0", "newsletter_score": "INTEGER DEFAULT 0",
            "marketing_score": "INTEGER DEFAULT 0", "transactional_score": "INTEGER DEFAULT 0",
            "sender_domain": "TEXT", "website_url": "TEXT", "deletion_url": "TEXT",
            "deletion_method": "TEXT", "deletion_notes": "TEXT", "catalog_source": "TEXT",
            "catalog_source_url": "TEXT", "match_confidence": "INTEGER DEFAULT 0",
        }
        for name, declaration in additions.items():
            if name not in existing:
                con.execute(f"ALTER TABLE services ADD COLUMN {name} {declaration}")

def upsert_service(item):
    with connect() as con:
        old = con.execute("SELECT * FROM services WHERE domain=?", (item["domain"],)).fetchone()
        seen = set(json.loads(old["seen_message_ids"] or "[]")) if old else set()
        message_id = item.get("message_id", "")
        is_new = bool(message_id and message_id not in seen)
        if message_id:
            seen.add(message_id)
        count = (old["evidence_count"] if old else 0) + (1 if is_new or not message_id else 0)
        def score(key):
            incoming = item.get(key, 0)
            if not old:
                return incoming
            return (old[key] or 0) + incoming if is_new else max(old[key] or 0, incoming)
        reasons = set(json.loads(old["classification_reasons"] or "[]")) if old else set()
        reasons.update(item.get("classification_reasons", []))
        acc, news, marketing, trans = (score(k) for k in ("account_score", "newsletter_score", "marketing_score", "transactional_score"))
        if acc >= 5:
            category = "Possibile account"
        elif news >= 5:
            category = "Newsletter"
        elif marketing >= 3 and acc == 0:
            category = "Comunicazione commerciale"
        elif trans >= 2:
            category = "Servizio transazionale"
        elif acc:
            category = "Possibile account"
        else:
            category = item["category"]
        confidence = max((old["confidence"] or 0) if old else 0, item.get("confidence", 0))
        con.execute("""INSERT INTO services(domain,sender,service_name,category,evidence_count,latest_date,
            latest_subject,evidence,unsubscribe_url,seen_message_ids,confidence,classification_reasons,
            account_score,newsletter_score,marketing_score,transactional_score,sender_domain,website_url,
            deletion_url,deletion_method,deletion_notes,catalog_source,catalog_source_url,match_confidence)
            VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
            ON CONFLICT(domain) DO UPDATE SET sender=excluded.sender, service_name=excluded.service_name,
            category=excluded.category,evidence_count=excluded.evidence_count,latest_date=excluded.latest_date,
            latest_subject=excluded.latest_subject,evidence=excluded.evidence,
            unsubscribe_url=COALESCE(excluded.unsubscribe_url,services.unsubscribe_url),
            seen_message_ids=excluded.seen_message_ids,confidence=excluded.confidence,
            classification_reasons=excluded.classification_reasons,account_score=excluded.account_score,
            newsletter_score=excluded.newsletter_score,marketing_score=excluded.marketing_score,
            transactional_score=excluded.transactional_score,sender_domain=excluded.sender_domain,
            website_url=COALESCE(excluded.website_url,services.website_url),
            deletion_url=COALESCE(excluded.deletion_url,services.deletion_url),
            deletion_method=COALESCE(excluded.deletion_method,services.deletion_method),
            deletion_notes=COALESCE(excluded.deletion_notes,services.deletion_notes),
            catalog_source=COALESCE(excluded.catalog_source,services.catalog_source),
            catalog_source_url=COALESCE(excluded.catalog_source_url,services.catalog_source_url),
            match_confidence=MAX(services.match_confidence,excluded.match_confidence)""",
            (item["domain"], item["sender"], item["service_name"], category, count,
             item["date"], item["subject"], item["evidence"], item.get("unsubscribe_url"),
             json.dumps(sorted(seen)), confidence, json.dumps(sorted(reasons)), acc, news, marketing, trans,
             item.get("sender_domain"), item.get("website_url"), item.get("deletion_url"),
             item.get("deletion_method"), item.get("deletion_notes"), item.get("catalog_source"),
             item.get("catalog_source_url"), item.get("match_confidence", 0)))

def list_services():
    with connect() as con:
        rows = [dict(r) for r in con.execute("SELECT * FROM services ORDER BY confidence DESC,evidence_count DESC,domain")]
    for row in rows:
        try: row["classification_reasons_list"] = json.loads(row.get("classification_reasons") or "[]")
        except (TypeError, json.JSONDecodeError): row["classification_reasons_list"] = []
    return rows

def update_status(service_id, status):
    allowed = {"Da verificare", "Account da cancellare", "Richiesta preparata", "Cancellazione confermata", "Non pertinente"}
    if status not in allowed: raise ValueError("Stato non valido")
    with connect() as con: con.execute("UPDATE services SET status=? WHERE id=?", (status, service_id))
