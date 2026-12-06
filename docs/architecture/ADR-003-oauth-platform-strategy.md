# ADR-003 — Strategia di integrazione OAuth/OIDC multipiattaforma

- **Stato:** guardrail architetturali accettati; selezione degli SDK in attesa di proof of concept per piattaforma
- **Data:** 2026-12-06
- **Ambito:** autenticazione Google, verifica dell'identità e successiva autorizzazione Gmail nel client Flutter

## Contesto

Il client deve supportare Android, iOS, Windows, macOS e Web. Il collegamento della casella richiede un nonce imprevedibile e distinto per ogni tentativo, state anti-CSRF, PKCE dove previsto, redirect sicuri e verifica dell'ID token. L'identità deve restare separata dall'autorizzazione Gmail read-only.

Non è accettabile scegliere un unico plugin solo perché dichiara supporto multipiattaforma, senza verificare le differenze di flusso e le garanzie reali di ogni piattaforma.

## Valutazione delle opzioni

### `google_sign_in`

La versione 7.x supporta Android, iOS, macOS e Web e separa autenticazione e autorizzazione agli scope. Tuttavia, l'API espone il nonce come parametro di `GoogleSignIn.initialize()`, mentre richiede che il singleton venga inizializzato esattamente una volta. Non offre quindi, attraverso questa API pubblica, un modo per fornire un nonce nuovo a ogni singolo tentativo di autenticazione.

**Decisione:** non adottare questo plugin come implementazione del confine `GoogleIdentityProvider` finché il requisito di nonce per tentativo non è soddisfatto in modo verificabile. Non inizializzare ripetutamente il singleton e non riutilizzare un nonce statico.

### `flutter_appauth`

Il plugin espone richieste OAuth/OIDC con PKCE e parametro nonce per richiesta e supporta Android, iOS e macOS. Non fornisce un adapter Web o Windows.

È un candidato per il proof of concept nativo, ma la scelta per Android deve essere confrontata con le linee guida Google correnti, che raccomandano Credential Manager per Sign in with Google. Il comportamento di nonce, validazione dell'ID token, redirect, annullamento e ripresa dell'app va provato su dispositivi reali.

### Web

La documentazione Google Identity Services espone il parametro nonce nella configurazione web e prevede un pulsante di accesso fornito dall'SDK. Il Web dovrà avere un adapter dedicato, con origine e client ID registrati, gestione del callback e protezione del token adeguate al browser.

Non si deve riutilizzare automaticamente il flusso mobile nel browser né conservare token in localStorage.

### Windows e macOS desktop

Google documenta per le applicazioni desktop il flusso Authorization Code con browser di sistema e redirect loopback su interfaccia locale. Per Windows e macOS il loopback resta supportato per client OAuth di tipo Desktop; non va confuso con i client Android/iOS, per i quali il flusso è deprecato.

L'implementazione dovrà usare porta effimera, listener limitato a loopback, state monouso, PKCE, timeout breve, controllo rigoroso del redirect e chiusura del listener dopo il callback. Nessun browser incorporato e nessun flusso manuale OOB.

## Decisioni e guardrail

1. Mantenere le interfacce di dominio `GoogleIdentityProvider`, `GoogleIdTokenVerifier` e `MailboxNonceGenerator` indipendenti dagli SDK.
2. Generare un nonce crittograficamente sicuro nuovo per ogni tentativo; legarlo alla richiesta e rifiutare token con nonce assente, errato o già consumato.
3. Usare Authorization Code Flow con PKCE e browser esterno dove applicabile; usare gli SDK ufficialmente raccomandati per la piattaforma quando offrono le garanzie richieste.
4. Implementare adapter separati per piattaforma dietro la stessa interfaccia di dominio. Non simulare il supporto di una piattaforma non verificata.
5. Validare l'ID token prima di usare i claim: firma con chiavi pubbliche ottenute dal documento OIDC discovery/JWKS su HTTPS, issuer Google ammesso, audience corrispondente al client ID della piattaforma, scadenza, nonce, subject stabile, email presente ed `email_verified=true`.
6. Non usare il solo decode del JWT e non usare l'endpoint `tokeninfo` come validatore di produzione.
7. Il client può verificare localmente l'ID token senza inviarlo al backend; la gestione delle chiavi JWKS deve rispettare cache e rotazione delle chiavi. Se la verifica non è possibile, il collegamento fallisce in modo chiuso.
8. Richiedere soltanto gli scope OIDC minimi per autenticare e verificare l'indirizzo. Gli scope Gmail read-only restano una seconda autorizzazione esplicita, richiesta solo all'avvio della scansione.
9. Conservare eventuali token soltanto nel secure storage appropriato alla piattaforma. Non scrivere token, claim sensibili o contenuti email nei log o nel backend.

## Proof of concept obbligatori prima dell'integrazione

Per ogni piattaforma supportata verificare:
- nonce fresco e corrispondente nel token restituito;
- PKCE/state e protezione contro callback non richiesti;
- issuer, audience, firma, scadenza, subject ed email verificata;
- annullamento, errore di rete, token assente, token scaduto e revoca;
- cambio account durante il flusso e mismatch tra indirizzo richiesto e attestato;
- nessuno scope Gmail durante la sola autenticazione;
- comportamento su installazione pulita e su dispositivo fisico, oltre ai test CI;
- nessuna trasmissione di ID token, access token, refresh token o dati email al backend.

## Configurazione esterna necessaria

Prima di una prova end-to-end servono client OAuth distinti e correttamente registrati per le piattaforme e gli ambienti supportati, redirect/origini autorizzati, schermata consenso Google configurata e Gmail API abilitata per la fase di autorizzazione successiva. I client ID sono configurazione pubblica; nessun client secret deve essere incorporato in un'app distribuita.

## Conseguenze

La strategia mantiene il core testabile e non vincola il dominio a un singolo SDK. L'integrazione OAuth reale non è ancora implementata e nessun account può essere collegato o scansionato. La selezione degli adapter resta subordinata ai proof of concept e alla configurazione dei client OAuth.

## Shortlist dei pacchetti da sottoporre a POC (nessuna approvazione)

La ricognizione del 6 dicembre 2026 individua questi candidati, da valutare senza considerarli già idonei alla produzione:

| Pacchetto | Possibile ruolo | Verifiche e limiti prima dell'adozione |
|---|---|---|
| `oidc` | Relying Party OIDC Flutter multipiattaforma; dichiara profili di conformità e flussi Authorization Code | Dimostrare nonce personalizzato e monouso, audience per piattaforma, nessuna persistenza automatica non controllata, nessuno scope Gmail durante il login e comportamento reale su tutte le piattaforme |
| `openidconnect` | Client OIDC multipiattaforma con Authorization Code + PKCE e superfici di autenticazione specifiche per piattaforma | Richiede Flutter >= 3.47 e Dart >= 3.13; verificare compatibilità con toolchain CI, nonce per tentativo, callback, storage Web e controllo completo dei token |
| `jose` | Primitiva crittografica per JWS/JWK/JWT, inclusa verifica RS256 | Non è un client OAuth; testare selezione chiavi tramite `kid`, allowlist esplicita RS256, gestione rotazione JWKS e vettori di firma validi/non validi. La verifica dei claim OIDC resta responsabilità dell'applicazione |

La presenza di una funzionalità dichiarata, il supporto di piattaforma su pub.dev o la conformità dichiarata dal progetto non sostituiscono i test del nostro flusso. In particolare, non si autorizza un pacchetto a conservare o rinnovare token automaticamente se ciò impedisce di applicare la politica local-first e il ciclo di vita delle credenziali definito dal progetto.

### Sequenza di valutazione

1. Verificare per prima la possibilità di fornire un nonce casuale distinto per ogni tentativo e di controllarne il claim nel token restituito.
2. Verificare che il login richieda soltanto `openid email` e non autorizzi Gmail.
3. Verificare firma RS256, `kid`, issuer, audience, expiry, nonce, subject ed email verificata con test negativi.
4. Verificare redirect, PKCE/state, cancellazione e ripresa dell'app su Android fisico; quindi ripetere il POC per le altre piattaforme.
5. Confrontare la gestione di token e secure storage con `GmailCredentialStore`; nessuna persistenza automatica viene accettata senza revisione.
6. Approvare un adapter soltanto dopo esito documentato del POC. In caso contrario mantenere adapter specifico o escludere temporaneamente la piattaforma.

**Decisione corrente:** nessun pacchetto della shortlist è selezionato. Il prossimo incremento implementativo deve essere un POC isolato e reversibile, non l'integrazione OAuth nell'app di produzione.

