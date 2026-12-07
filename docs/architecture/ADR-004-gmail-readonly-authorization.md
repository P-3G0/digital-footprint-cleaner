# ADR-004 — Autorizzazione Gmail read-only separata dall'identità

- **Stato:** decisione accettata; POC Android implementato, test CI e verifica manuale del consenso ancora da eseguire
- **Data:** 2026-12-07
- **Ambito:** richiesta del consenso Gmail e accesso locale ai messaggi per la scansione

## Contesto

Il POC Android identity-only ha superato il test manuale su un dispositivo fisico: Credential Manager restituisce un ID token che il client verifica localmente e l'indirizzo attestato coincide con quello richiesto. Questa fase usa soltanto gli scope OIDC di identità e non concede accesso ai messaggi Gmail.

L'applicazione deve poter leggere messaggi per identificare servizi, registrazioni, newsletter e comunicazioni transazionali. La lettura dei messaggi richiede un'autorizzazione distinta, comprensibile e revocabile. Google raccomanda di separare autenticazione e autorizzazione e di richiedere gli scope aggiuntivi solo quando l'utente esegue l'azione che li richiede.

## Decisioni

1. **Non richiedere Gmail durante il login.** Il login Google continua a verificare soltanto l'identità.
2. **Richiedere l'autorizzazione soltanto dopo un'azione esplicita dell'utente**, ad esempio il pulsante "Autorizza lettura Gmail e avvia scansione", accompagnato da una spiegazione dei dati letti e del trattamento locale.
3. Per la prima scansione che deve analizzare intestazioni, oggetti, contenuto e link dei messaggi, richiedere esclusivamente lo scope:
   - `https://www.googleapis.com/auth/gmail.readonly`
4. Non richiedere scope di modifica, invio, cancellazione, impostazioni o accesso completo `https://mail.google.com/`.
5. Lo scope `gmail.readonly` è classificato da Google come **restricted**. L'uso in produzione richiede la verifica applicabile di Google, salvo eccezioni ammesse. Il progetto deve documentare il caso d'uso e completare il processo prima della distribuzione pubblica.
6. Il client Android usa Google Identity Services `AuthorizationClient.authorize()` con la sola lista di scope approvata. Il flusso deve essere avviato da un'azione utente, gestire l'eventuale `PendingIntent` di consenso e verificare che lo scope richiesto sia effettivamente concesso.
7. Il POC è **online/local-first**: l'app ottiene un access token breve per chiamare Gmail API direttamente dal dispositivo. Non richiedere `requestOfflineAccess`, non ottenere refresh token o authorization code per il backend e non inviare token o messaggi al backend.
8. Non salvare l'access token nel database Drift, nei file, nei log o nel backend. Riutilizzare soltanto il token breve restituito dall'API di autorizzazione per la richiesta corrente; l'API Google gestisce la propria cache locale e l'app deve riottenere un token tramite `authorize()` quando serve.
9. L'access token viene passato in memoria al client Gmail API e mai inserito in URL, query string, crash report o telemetria.
10. L'app deve poter funzionare senza autorizzazione Gmail: identità verificata e casella collegata non equivalgono a consenso alla lettura. Rifiuto o annullamento non devono essere trattati come errore di autenticazione.
11. La disconnessione deve cancellare la credenziale applicativa e offrire istruzioni chiare per revocare l'accesso Google. L'eventuale revoca programmatica deve seguire la semantica documentata da Google, perché `revokeAccess()` può revocare tutti gli scope concessi all'app e cancellare i token in cache.

## Limiti e conformità

- Lo scope Gmail read-only è ristretto anche se l'app non modifica i messaggi.
- Per la pubblicazione, verificare gli scope nella schermata Data Access, l'idoneità del caso d'uso, le policy Gmail, la privacy policy pubblica e l'eventuale necessità di una valutazione di sicurezza.
- La decisione local-first riduce l'esposizione: il client chiama direttamente Gmail e il backend non riceve dati Google. Non dichiarare automaticamente esenzione da verifica OAuth; la classificazione restricted e i requisiti di verifica vanno rispettati.
- Nessun messaggio deve essere scaricato o analizzato durante il semplice collegamento dell'identità. La lettura parte solo dopo consenso Gmail e comando esplicito di scansione.

## POC Android — criteri di accettazione

- La schermata spiega in linguaggio semplice che l'app leggerà email per trovare servizi online e che non invierà, modificherà o cancellerà messaggi.
- La richiesta contiene soltanto `gmail.readonly`; test automatico che impedisce scope aggiuntivi.
- Il consenso viene richiesto solo su azione utente, mai al login.
- Gestione corretta di consenso già concesso, consenso richiesto, annullamento, rifiuto, account diverso, errore di rete, token non valido e autorizzazione revocata.
- La risposta viene verificata per scope effettivamente concessi prima di abilitare la scansione.
- Nessun token o contenuto email nei log, nel database applicativo o nelle chiamate al backend.
- Test con account di sviluppo autorizzato; nessuna scansione automatica durante il test di autorizzazione.
- Test di revoca e successiva nuova richiesta di consenso.
- Solo dopo il POC di autorizzazione si implementano le chiamate read-only Gmail API e il parsing locale dei messaggi.

## Conseguenze

Il prodotto mantiene una separazione verificabile tra autenticazione e accesso ai dati. Il consenso Gmail può essere rifiutato senza perdere l'identità verificata. La scansione resta bloccata finché il consenso non è stato concesso e controllato.

Il POC Android ora invoca `AuthorizationClient.authorize()` soltanto dal pulsante esplicito, richiedendo unicamente `gmail.readonly` e senza offline access. Verifica che lo scope sia presente, che esista un access token e che `users.getProfile` restituisca l'indirizzo già verificato. Il token resta nella memoria nativa per la sola richiesta di profilo e non viene restituito a Dart, registrato o persistito. Il POC non elenca né legge messaggi. La verifica manuale sul dispositivo e l'eventuale successiva implementazione della scansione restano da fare.
