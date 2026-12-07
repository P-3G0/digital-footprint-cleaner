# ADR-003 — Strategia di integrazione OAuth/OIDC multipiattaforma

- **Stato:** guardrail architetturali accettati; POC Android identity-only verificato manualmente su dispositivo fisico; autorizzazione Gmail e adapter delle altre piattaforme ancora da implementare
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

## POC 1 — Android: Credential Manager nativo

La verifica delle linee guida Google per Android aggiorna la shortlist iniziale:

- Google raccomanda Credential Manager per le normali app Android.
- L'API nativa `GetGoogleIdOption.Builder().setNonce(...)` permette di fornire un nonce per ogni singola richiesta.
- La guida Google mostra l'uso del Web OAuth client ID come `serverClientId` per ottenere l'ID token, mentre la registrazione Android deve includere package name e certificato di firma.
- Il wrapper Flutter `google_sign_in` 7.x non espone il nonce sulla singola chiamata di autenticazione: lo accetta durante `initialize()`, che deve essere eseguito una sola volta. Perciò non soddisfa da solo il requisito di nonce fresco per tentativo.

### Direzione tecnica da verificare

Il POC Android confronterà:

1. **Credential Manager nativo Kotlin**, integrato con un adapter Flutter tramite platform channel e mantenuto dietro `GoogleIdentityProvider`. Il nonce verrà passato a `GetGoogleIdOption` per ogni richiesta. Non verranno richiesti scope Gmail.
2. **flutter_appauth**, come confronto tecnico per Authorization Code + PKCE e nonce per richiesta. Il plugin apre un user-agent esterno e supporta Android/iOS/macOS, ma non è l'implementazione Android raccomandata da Google per Sign in with Google.

Non introdurre `google_sign_in` come scorciatoia per il POC: il suo adapter Android usa Credential Manager, ma la superficie Dart attuale non permette di cambiare il nonce per ogni tentativo.

### Criteri di accettazione del POC Android

- Ogni chiamata genera e passa un nonce nuovo; nessun nonce statico o riutilizzato.
- Il token restituito contiene il nonce atteso e viene rifiutato se il claim manca o non coincide.
- Il client verifica localmente firma, `kid`, issuer, audience, scadenza, nonce, `sub`, `email` ed `email_verified`; il token non viene inviato al backend.
- Richiesta limitata agli attributi di identità necessari; nessuno scope Gmail o accesso ai messaggi.
- Gestione distinta di annullamento, nessuna credenziale disponibile, errore di configurazione e errore di rete.
- Nessun token o claim sensibile nei log.
- Test CI di compilazione e test del bridge; successivamente test manuale su dispositivo Android fisico con OAuth client di sviluppo configurato.
- Verifica che il ciclo di vita del token resti sotto il controllo di `GmailCredentialStore` e che non avvenga persistenza implicita non documentata.

### Dipendenze esterne e blocchi

Il test end-to-end con Google non può iniziare finché non sono configurati in Google Cloud:
- progetto OAuth di sviluppo e schermata consenso;
- OAuth client Android con application ID e fingerprint SHA-1/SHA-256 della firma effettiva;
- OAuth client Web usato come `serverClientId` per la richiesta dell'ID token.

Non committare file `google-services.json` contenenti configurazioni non destinate al repository, segreti o credenziali private. I client ID sono identificativi pubblici, ma vanno comunque forniti tramite configurazione di ambiente/build appropriata.

**Stato aggiornato al 7 dicembre 2026:** il POC Android identity-only con Credential Manager, nonce per tentativo e verifica locale ID token/JWKS è stato compilato in CI e verificato manualmente su dispositivo fisico. Il test ha confermato l'identità Google richiesta senza richiedere scope Gmail. Questo risultato non equivale all'autorizzazione Gmail e non approva Android per produzione. L'autorizzazione Gmail read-only è definita separatamente in ADR-004; i POC delle altre piattaforme restano da eseguire. Nessuna piattaforma è ancora approvata per produzione.



### Nota di sicurezza — validazione del token e confine local-first

La guida Android ufficiale per Sign in with Google prescrive di non considerare attendibile l'ID token prima della verifica della sua autenticità e descrive la convalida sul server della relying party. Questo progetto ha scelto di non inviare token al backend per mantenere l'elaborazione locale. Si tratta quindi di una deviazione deliberata dal percorso raccomandato nella guida Android, non di una garanzia fornita da Credential Manager.

Il bridge Android di questo POC si limita a restituire il token opaco in memoria. **Non lo considera verificato e non autorizza da solo il collegamento della casella.** Prima di abilitare il collegamento reale, un componente distinto deve dimostrare con test negativi la verifica locale della firma tramite JWKS Google e di issuer, audience, expiry, nonce, subject ed email verificata. Se la verifica locale non supera una revisione di sicurezza, il collegamento resta bloccato: non si deve indebolire il controllo né introdurre un invio del token al backend senza una decisione architetturale e di privacy esplicita.
