import base64
from email.utils import parseaddr
from pathlib import Path
from google.oauth2.credentials import Credentials
from google_auth_oauthlib.flow import InstalledAppFlow
from google.auth.transport.requests import Request
from googleapiclient.discovery import build
from .storage import upsert_service
from .classifier import classify_message, GENERIC_MAIL_DOMAINS
from .service_resolver import resolve_service

SCOPES = ["https://www.googleapis.com/auth/gmail.readonly"]
BASE = Path(__file__).resolve().parent.parent
QUERIES = [
    'newer_than:10y (subject:welcome OR subject:benvenuto OR subject:"your account")',
    'newer_than:10y (subject:verify OR subject:verification OR subject:conferma OR subject:attivazione)',
    'newer_than:10y (subject:registration OR subject:registrazione OR subject:account OR subject:iscrizione)',
    'newer_than:10y (subject:receipt OR subject:ordine OR subject:invoice OR subject:fattura)',
    'newer_than:10y ("unsubscribe" OR "disiscriviti" OR "list-unsubscribe")',
    'newer_than:10y ("password reset" OR "reimposta password" OR "recupero password")'
]

def gmail_service():
    token = BASE / "token.json"
    creds = Credentials.from_authorized_user_file(str(token), SCOPES) if token.exists() else None
    if creds and creds.expired and creds.refresh_token: creds.refresh(Request())
    if not creds or not creds.valid:
        client = BASE / "credentials.json"
        if not client.exists(): raise FileNotFoundError("Inserisci credentials.json nella cartella principale. Vedi README.md.")
        flow = InstalledAppFlow.from_client_secrets_file(str(client), SCOPES)
        creds = flow.run_local_server(port=0)
    token.write_text(creds.to_json(), encoding="utf-8")
    return build("gmail", "v1", credentials=creds, cache_discovery=False)

def decode_part(data):
    if not data: return ""
    try: return base64.urlsafe_b64decode(data + "==").decode("utf-8", errors="ignore")
    except Exception: return ""

def extract_text(payload):
    chunks = []
    def walk(part):
        if part.get("mimeType") in {"text/plain", "text/html"} and part.get("body", {}).get("data"):
            chunks.append(decode_part(part["body"]["data"]))
        for child in part.get("parts", []) or []: walk(child)
    walk(payload)
    return "\n".join(chunks)

def header_map(payload):
    return {h.get("name", "").lower(): h.get("value", "") for h in payload.get("headers", [])}

def iter_message_ids(service, query, max_total=2500):
    token, ids = None, []
    while len(ids) < max_total:
        args = {"userId": "me", "q": query, "maxResults": min(500, max_total-len(ids))}
        if token: args["pageToken"] = token
        page = service.users().messages().list(**args).execute()
        ids.extend(m["id"] for m in page.get("messages", []))
        token = page.get("nextPageToken")
        if not token: break
    return ids

def scan_gmail():
    service = gmail_service()
    found_ids = set()
    for query in QUERIES: found_ids.update(iter_message_ids(service, query))
    scanned, domains = 0, set()
    for msg_id in found_ids:
        msg = service.users().messages().get(userId="me", id=msg_id, format="full").execute()
        payload = msg.get("payload", {})
        headers = header_map(payload)
        sender_name, sender_email = parseaddr(headers.get("from", ""))
        sender_email = sender_email.lower()
        if "@" not in sender_email: continue
        domain = sender_email.rsplit("@", 1)[1].lower()
        if domain in GENERIC_MAIL_DOMAINS: continue
        subject = headers.get("subject", "(senza oggetto)")
        body = extract_text(payload)
        result = classify_message(subject, body, headers)
        resolved = resolve_service(sender_email, sender_name, headers, body)
        snippet = (msg.get("snippet", "") or "")[:220]
        reasons = result["reasons"]
        evidence = (f"Classificazione: {result['category']} ({result['confidence']}%). "
                    f"Oggetto: {subject[:140]}. Segnali: {'; '.join(reasons[:4])}. Estratto: {snippet}")
        upsert_service({
            "domain": resolved["service_domain"], "sender": sender_email,
            "service_name": resolved["service_name"], "sender_domain": resolved["sender_domain"],
            "website_url": resolved["website_url"], "deletion_url": resolved["deletion_url"],
            "deletion_method": resolved["deletion_method"], "deletion_notes": resolved["deletion_notes"],
            "catalog_source": resolved["catalog_source"], "catalog_source_url": resolved["catalog_source_url"],
            "match_confidence": resolved["match_confidence"], "category": result["category"],
            "date": headers.get("date", ""), "subject": subject[:250], "message_id": msg_id,
            "evidence": evidence, "unsubscribe_url": headers.get("list-unsubscribe", "")[:1000] or None,
            "confidence": result["confidence"], "classification_reasons": reasons,
            "account_score": result["account_score"], "newsletter_score": result["newsletter_score"],
            "marketing_score": result["marketing_score"], "transactional_score": result["transactional_score"]
        })
        domains.add(resolved["service_domain"]); scanned += 1
    return {"messages_examined": scanned, "services_seen": len(domains)}
