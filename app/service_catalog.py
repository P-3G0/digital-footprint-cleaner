"""Catalogo locale di servizi noti. I link sono punti di accesso ufficiali o guide ufficiali; non eseguono cancellazioni."""

CATALOG = {
    "google.com": {"name": "Google", "website": "https://www.google.com/", "delete_url": "https://myaccount.google.com/deleteaccount", "method": "Pagina ufficiale di eliminazione account", "notes": "La cancellazione dell'intero Account Google può coinvolgere Gmail, Drive, Foto e altri servizi. Valuta prima l'esportazione dei dati.", "source": "Google Account", "source_url": "https://support.google.com/accounts/answer/32046"},
    "facebook.com": {"name": "Facebook", "website": "https://www.facebook.com/", "delete_url": "https://www.facebook.com/help/224562897555674", "method": "Centro assistenza ufficiale; eliminazione da Centro gestione account", "notes": "Non confondere disattivazione temporanea ed eliminazione permanente.", "source": "Meta Help Center", "source_url": "https://www.facebook.com/help/224562897555674"},
    "instagram.com": {"name": "Instagram", "website": "https://www.instagram.com/", "delete_url": "https://www.instagram.com/accounts/remove/request/permanent/", "method": "Pagina di eliminazione account (richiede accesso)", "notes": "Verifica che la pagina sia ancora disponibile e salva prima i contenuti che vuoi conservare.", "source": "Instagram", "source_url": "https://help.instagram.com/370452623149242"},
    "microsoft.com": {"name": "Microsoft", "website": "https://www.microsoft.com/", "delete_url": "https://account.live.com/closeaccount.aspx", "method": "Procedura ufficiale di chiusura account", "notes": "La chiusura può coinvolgere Outlook, OneDrive, Xbox e altri servizi Microsoft.", "source": "Microsoft Account", "source_url": "https://support.microsoft.com/account-billing/how-to-close-your-microsoft-account-c1b9f1d8-6f7d-4c69-8c7c-5f6b6f0f5a8b"},
    "linkedin.com": {"name": "LinkedIn", "website": "https://www.linkedin.com/", "delete_url": "https://www.linkedin.com/help/linkedin/answer/a1379064", "method": "Centro assistenza ufficiale; chiusura account dalle impostazioni", "notes": "Scarica prima una copia dei dati e verifica eventuali abbonamenti Premium.", "source": "LinkedIn Help", "source_url": "https://www.linkedin.com/help/linkedin/answer/63"},
    "spotify.com": {"name": "Spotify", "website": "https://www.spotify.com/", "delete_url": "https://support.spotify.com/article/close-account/", "method": "Assistenza ufficiale per chiusura account", "notes": "Controlla prima eventuali piani Premium e gli accessi collegati.", "source": "Spotify Support", "source_url": "https://support.spotify.com/article/close-account/"},
    "dropbox.com": {"name": "Dropbox", "website": "https://www.dropbox.com/", "delete_url": "https://www.dropbox.com/account/general", "method": "Impostazioni account; opzione di eliminazione", "notes": "Esporta i file e verifica eventuali piani a pagamento prima della chiusura.", "source": "Dropbox", "source_url": "https://help.dropbox.com/delete-restore/delete-account"},
    "netflix.com": {"name": "Netflix", "website": "https://www.netflix.com/", "delete_url": "https://help.netflix.com/node/407", "method": "Assistenza ufficiale sulla cancellazione", "notes": "La cancellazione dell'abbonamento e la cancellazione dei dati/account possono essere passaggi distinti.", "source": "Netflix Help", "source_url": "https://help.netflix.com/node/407"},
    "amazon.it": {"name": "Amazon Italia", "website": "https://www.amazon.it/", "delete_url": "https://www.amazon.it/gp/help/customer/display.html?nodeId=GDK92DNLSGWTV6MP", "method": "Pagina ufficiale per chiusura account", "notes": "Scarica fatture e verifica ordini, resi, garanzie e servizi collegati prima della chiusura.", "source": "Amazon Customer Service", "source_url": "https://www.amazon.it/gp/help/customer/display.html?nodeId=GDK92DNLSGWTV6MP"},
    "amazon.com": {"name": "Amazon", "website": "https://www.amazon.com/", "delete_url": "https://www.amazon.com/gp/help/customer/display.html?nodeId=GDK92DNLSGWTV6MP", "method": "Pagina ufficiale per chiusura account", "notes": "Scarica fatture e verifica ordini, resi, garanzie e servizi collegati prima della chiusura.", "source": "Amazon Customer Service", "source_url": "https://www.amazon.com/gp/help/customer/display.html?nodeId=GDK92DNLSGWTV6MP"},
    "paypal.com": {"name": "PayPal", "website": "https://www.paypal.com/", "delete_url": "https://www.paypal.com/myaccount/settings/", "method": "Impostazioni account; chiusura account", "notes": "Verifica saldo, contestazioni e pagamenti ricorrenti prima della chiusura.", "source": "PayPal", "source_url": "https://www.paypal.com/"},
    "apple.com": {"name": "Apple", "website": "https://www.apple.com/", "delete_url": "https://privacy.apple.com/", "method": "Portale ufficiale Dati e privacy Apple", "notes": "La cancellazione dell'Apple Account può compromettere acquisti, iCloud e dispositivi associati.", "source": "Apple Data & Privacy", "source_url": "https://privacy.apple.com/"},
    "x.com": {"name": "X", "website": "https://x.com/", "delete_url": "https://help.x.com/en/managing-your-account/how-to-deactivate-x-account", "method": "Disattivazione dalle impostazioni; eliminazione successiva secondo i termini X", "notes": "La disattivazione non equivale all'eliminazione immediata. Evita di accedere durante il periodo previsto.", "source": "X Help Center", "source_url": "https://help.x.com/en/managing-your-account/how-to-deactivate-x-account"},
    "tiktok.com": {"name": "TikTok", "website": "https://www.tiktok.com/", "delete_url": "https://support.tiktok.com/en/account-and-privacy/deleting-an-account", "method": "Istruzioni ufficiali; eliminazione da impostazioni account", "notes": "Verifica eventuali acquisti, contenuti e accessi collegati.", "source": "TikTok Support", "source_url": "https://support.tiktok.com/en/account-and-privacy/deleting-an-account"},
    "adobe.com": {"name": "Adobe", "website": "https://www.adobe.com/", "delete_url": "https://account.adobe.com/privacy", "method": "Gestione privacy e cancellazione account Adobe", "notes": "Controlla abbonamenti, licenze e file cloud prima di procedere.", "source": "Adobe Account", "source_url": "https://account.adobe.com/privacy"},
}
INFRASTRUCTURE_DOMAINS = {
    "mailchimp.com", "sendgrid.net", "sendgrid.com", "amazonses.com", "mailgun.org", "mailgun.net",
    "sparkpostmail.com", "mandrillapp.com", "hubspotemail.net", "hubspot.com", "constantcontact.com",
    "salesforce.com", "exacttarget.com", "campaign-archive.com", "click.mailchimp.com", "googleusercontent.com",
    "gstatic.com", "doubleclick.net", "google-analytics.com", "bit.ly", "t.co",
}

def normalize_domain(domain: str) -> str:
    domain = (domain or "").lower().strip().strip(".")
    return domain[4:] if domain.startswith("www.") else domain

def catalog_entry(domain: str):
    domain = normalize_domain(domain)
    if domain in CATALOG:
        return CATALOG[domain]
    for known, entry in CATALOG.items():
        if domain.endswith("." + known):
            return entry
    return None
