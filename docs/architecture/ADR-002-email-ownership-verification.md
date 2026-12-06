# ADR-002 — Verifica della proprietà della casella email

- **Stato:** accettato come requisito architetturale; implementazione OAuth non ancora iniziata
- **Data:** 2026-12-06
- **Ambito:** collegamento di caselle email nel client Flutter

## Contesto

L'utente può digitare qualsiasi indirizzo email, anche appartenente a terzi. Il semplice inserimento non dimostra che abbia il controllo della casella. Consentire scansioni sulla sola base dell'indirizzo inserito esporrebbe dati di terzi e renderebbe ambiguo il consenso.

## Decisione

**Nessun indirizzo può essere associato o sottoposto a scansione finché il provider non ha autenticato l'utente e attestato che l'indirizzo email restituito è verificato e corrisponde a quello richiesto.**

Per la prima integrazione Gmail:

1. L'utente inserisce l'indirizzo che intende collegare e sceglie esplicitamente "Collega Google".
2. L'autenticazione avviene nel flusso ufficiale Google OAuth 2.0 / OpenID Connect. L'app non mostra campi per la password Google e non riceve né memorizza la password.
3. Il client valida il risultato dell'autenticazione: issuer, audience/client ID, scadenza, nonce e firma secondo il flusso/libreria adottati; richiede un identificativo stabile del soggetto (sub), l'indirizzo email e email_verified=true.
4. L'indirizzo attestato dal provider viene confrontato con quello inserito, usando una normalizzazione conservativa documentata. Se manca l'attestazione, il controllo fallisce o gli indirizzi non corrispondono, il collegamento è rifiutato. Non è ammesso un override manuale.
5. Il collegamento è identificato dal provider e dal suo subject stabile, non dall'indirizzo email come chiave primaria. Un successivo cambio di indirizzo richiede una nuova verifica.
6. L'autenticazione/identità e l'autorizzazione Gmail sono fasi distinte. Gli scope di identità minimi (OpenID Connect, email e profilo solo se indispensabile) non concedono accesso ai messaggi. Lo scope Gmail in sola lettura viene richiesto solo quando l'utente avvia esplicitamente la funzione di scansione, con consenso chiaro.
7. I token sono conservati esclusivamente nel secure storage del dispositivo; non vengono scritti nel database applicativo, nei log, negli analytics o inviati al backend. Il backend non riceve token, indirizzi collegati, messaggi o risultati di scansione.
8. L'utente può disconnettere la casella: il client elimina i token locali e spiega come revocare il consenso presso il provider. La revoca o l'invalidità del token blocca ogni ulteriore accesso.

## Requisiti di sicurezza per l'implementazione

- Usare Authorization Code Flow con PKCE dove supportato, state anti-CSRF e nonce OIDC; redirect URI registrati e verificati per ogni piattaforma.
- Non implementare un flusso proprietario di raccolta password, password-app o autenticazione tramite credenziali copiate dall'utente.
- Non dedurre la proprietà da DNS/MX, formato valido, email digitata, nome visualizzato o semplice esistenza dell'indirizzo.
- Non usare l'indirizzo email come unico identificatore dell'account provider.
- Applicare scadenza, refresh e revoca dei token secondo le linee guida del provider; gestire in modo sicuro il rinnovo e cancellare i token quando l'utente scollega la casella.
- Non richiedere scope di invio, modifica o cancellazione Gmail: la prima versione è strettamente read-only.
- Testare mismatch, email_verified=false, claim assente, token scaduto, issuer/audience/nonce errati, revoca, disconnessione e tentativi di scansione senza collegamento verificato.
- Verificare separatamente il comportamento di ogni piattaforma, in particolare Web; non presumere che secure storage e redirect OAuth abbiano identiche garanzie su tutti i target.

## Conseguenze

- L'inserimento dell'indirizzo da solo non attiva alcuna scansione.
- La proprietà è attestata dal provider nel contesto dell'autenticazione, non dalla password comunicata all'app.
- Per provider diversi da Google servirà un connettore OAuth/OIDC specifico e una verifica equivalente; non si presume supporto universale.
- L'implementazione è bloccata finché configurazione OAuth, consenso, gestione token e test di sicurezza non sono completati.
- Questa decisione non autorizza ancora l'accesso a Gmail: l'integrazione e la scansione restano da implementare e sottoporre a verifica.