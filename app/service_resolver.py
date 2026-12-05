"""Stima il servizio reale a partire da mittente e URL presenti nell'email."""
import re
from urllib.parse import urlparse
from .service_catalog import CATALOG, INFRASTRUCTURE_DOMAINS, catalog_entry, normalize_domain

URL_RE = re.compile(r'https?://[^\s<>"\']+', re.IGNORECASE)
IGNORED_PATH_WORDS = ("unsubscribe", "optout", "preferences", "track", "click", "redirect", "pixel", "open")


def _registrable_candidate(host):
    host = normalize_domain(host)
    if not host or any(host == d or host.endswith("." + d) for d in INFRASTRUCTURE_DOMAINS):
        return None
    if host in {"localhost", "127.0.0.1"}:
        return None
    parts = host.split(".")
    if len(parts) < 2:
        return None
    if len(parts) >= 3 and parts[-2] in {"co", "com", "org", "net", "gov", "ac"} and len(parts[-1]) == 2:
        return ".".join(parts[-3:])
    return ".".join(parts[-2:])


def resolve_service(sender_email, sender_name, headers, body):
    sender_domain = normalize_domain((sender_email or "").rsplit("@", 1)[-1])
    urls = URL_RE.findall((body or "")[:30000])
    counts = {}
    for raw in urls:
        raw = raw.rstrip(".,);]}")
        try:
            parsed = urlparse(raw)
            host = (parsed.hostname or "").lower()
            if any(word in parsed.path.lower() for word in IGNORED_PATH_WORDS):
                continue
            candidate = _registrable_candidate(host)
            if not candidate or candidate == sender_domain:
                continue
            counts[candidate] = counts.get(candidate, 0) + 1
        except ValueError:
            continue
    sender_entry = catalog_entry(sender_domain)
    if sender_entry:
        return _result(sender_domain, sender_domain, sender_entry, "Catalogo", 98, sender_name)
    ranked = sorted(counts.items(), key=lambda x: (catalog_entry(x[0]) is not None, x[1]), reverse=True)
    if ranked:
        candidate, count = ranked[0]
        entry = catalog_entry(candidate)
        if entry:
            return _result(candidate, sender_domain, entry, "Catalogo + link email", min(95, 78 + count * 5), sender_name)
        label = candidate.split(".")[0].replace("-", " ").title()
        return {"service_domain": candidate, "sender_domain": sender_domain, "service_name": label,
                "website_url": f"https://{candidate}/", "deletion_url": None,
                "deletion_method": "Non presente nel catalogo: cercare la procedura sul sito ufficiale",
                "deletion_notes": "Dominio ricavato da un link presente nell'email; verifica che sia il servizio corretto prima di accedere.",
                "catalog_source": "Link email non verificato", "catalog_source_url": None,
                "match_confidence": min(65, 40 + count * 5)}
    name = sender_name.strip() if sender_name and sender_name.strip() else sender_domain.split(".")[0].title()
    return {"service_domain": sender_domain, "sender_domain": sender_domain, "service_name": name,
            "website_url": f"https://{sender_domain}/", "deletion_url": None,
            "deletion_method": "Non identificata: verificare il mittente e cercare la procedura ufficiale",
            "deletion_notes": "Il dominio del mittente potrebbe essere un provider di invio email e non il servizio presso cui esiste l'account.",
            "catalog_source": "Mittente non verificato", "catalog_source_url": None,
            "match_confidence": 25}


def _result(service_domain, sender_domain, entry, source, confidence, sender_name):
    return {"service_domain": service_domain, "sender_domain": sender_domain,
            "service_name": entry["name"], "website_url": entry["website"],
            "deletion_url": entry["delete_url"], "deletion_method": entry["method"],
            "deletion_notes": entry["notes"], "catalog_source": source + ": " + entry["source"],
            "catalog_source_url": entry["source_url"], "match_confidence": confidence}
