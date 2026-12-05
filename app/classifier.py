"""Regole locali e trasparenti per distinguere account, newsletter e promozioni."""

STRONG_ACCOUNT = {
    "verify your email": 5, "verify your email address": 5,
    "confirm your email": 5, "confirm your account": 5,
    "activate your account": 5, "account has been created": 5,
    "registration successful": 5, "complete your registration": 5,
    "conferma il tuo indirizzo email": 5, "verifica il tuo indirizzo email": 5,
    "attiva il tuo account": 5, "registrazione completata": 5,
    "conferma la registrazione": 5, "account è stato creato": 5,
}
MEDIUM_ACCOUNT = {
    "welcome": 2, "benvenuto": 2, "welcome to": 3,
    "password reset": 2, "reimposta la password": 2,
    "your account": 1, "il tuo account": 1,
    "registration": 2, "registrazione": 2, "activation": 2,
    "attivazione": 2, "email verification": 3, "email confirmation": 3,
}
NEWSLETTER = {
    "newsletter": 4, "unsubscribe": 3, "disiscriviti": 3,
    "manage preferences": 2, "gestisci le preferenze": 2,
    "weekly digest": 3, "daily digest": 3, "offerte esclusive": 2,
    "special offer": 1,
}
MARKETING = {
    "limited time offer": 3, "offerta limitata": 3,
    "shop now": 2, "acquista ora": 2, "black friday": 2,
    "save today": 2, "sconto": 1, "discount": 1,
}
TRANSACTIONAL = {
    "order confirmation": 2, "conferma ordine": 2,
    "your receipt": 2, "ricevuta": 1, "invoice": 1, "fattura": 1,
    "shipment": 1, "spedizione": 1, "payment received": 2,
    "pagamento ricevuto": 2,
}
GENERIC_MAIL_DOMAINS = {
    "gmail.com", "googlemail.com", "outlook.com", "hotmail.com", "live.com",
    "yahoo.com", "yahoo.it", "icloud.com", "libero.it", "virgilio.it",
    "proton.me", "protonmail.com",
}


def _hits(text, dictionary):
    return [(phrase, weight) for phrase, weight in dictionary.items() if phrase in text]


def classify_message(subject, body, headers):
    """Classifica una email: il risultato è un indizio, non prova di account attivo."""
    headers = {str(k).lower(): str(v) for k, v in (headers or {}).items()}
    text = ((subject or "") + "\n" + (body or "")[:12000]).lower()
    account_hits = _hits(text, STRONG_ACCOUNT) + _hits(text, MEDIUM_ACCOUNT)
    newsletter_hits = _hits(text, NEWSLETTER)
    marketing_hits = _hits(text, MARKETING)
    transactional_hits = _hits(text, TRANSACTIONAL)
    account_score = sum(w for _, w in account_hits)
    newsletter_score = sum(w for _, w in newsletter_hits)
    marketing_score = sum(w for _, w in marketing_hits)
    transactional_score = sum(w for _, w in transactional_hits)
    reasons = []
    if headers.get("list-unsubscribe") or headers.get("list-id"):
        newsletter_score += 5
        reasons.append("Header List-Unsubscribe/List-Id presente")
    reasons += [f"Segnale account: «{p}»" for p, _ in account_hits[:4]]
    reasons += [f"Segnale newsletter: «{p}»" for p, _ in newsletter_hits[:3]]
    reasons += [f"Contenuto promozionale: «{p}»" for p, _ in marketing_hits[:2]]
    reasons += [f"Comunicazione transazionale: «{p}»" for p, _ in transactional_hits[:2]]
    if account_score >= 5:
        category, confidence = "Possibile account", min(98, 70 + account_score * 3)
    elif newsletter_score >= 5 and account_score < 5:
        category, confidence = "Newsletter", min(97, 65 + newsletter_score * 4)
    elif marketing_score >= 3 and account_score == 0:
        category, confidence = "Comunicazione commerciale", min(90, 55 + marketing_score * 5)
    elif transactional_score >= 2:
        category, confidence = "Servizio transazionale", min(85, 50 + transactional_score * 5)
    elif account_score:
        category, confidence = "Possibile account", min(65, 40 + account_score * 5)
    else:
        category, confidence = "Da verificare", 25
    if not reasons:
        reasons.append("Nessun indicatore specifico trovato nelle parti analizzate")
    return {"category": category, "confidence": int(confidence), "account_score": account_score,
            "newsletter_score": newsletter_score, "marketing_score": marketing_score,
            "transactional_score": transactional_score, "reasons": reasons}
