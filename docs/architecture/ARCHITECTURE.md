# Digital Footprint Cleaner — Architettura v1

## 1. Obiettivo
Evolvere il prototipo Windows v3 in un prodotto multipiattaforma per Android, iOS, Windows, macOS e Web, senza interrompere né sovrascrivere il programma Windows esistente.

## 2. Principi architetturali
- **Local-first:** scansione, classificazione e archivio delle evidenze restano sul dispositivo per impostazione predefinita.
- **Privacy by design:** il backend non riceve il contenuto delle email né i risultati dettagliati delle scansioni.
- **Least privilege:** autorizzazioni OAuth minime e revocabili; inizialmente Gmail in sola lettura.
- **Mailbox ownership:** un indirizzo email non è associabile né scansionabile finché il provider non ne conferma il controllo tramite autenticazione OAuth; l'app non raccoglie mai password email.
- **User in control:** nessuna cancellazione automatica di account, nessun invio automatico di richieste.
- **Portable core:** logica di dominio separata da UI, API Google, database e servizi cloud.
- **Testabilità:** classificatore, risolutore dei servizi e regole di scoring con test indipendenti.
- **Compatibilità legacy:** il progetto Windows v3 resta disponibile e testabile durante la migrazione.

## 3. Piattaforme e stack proposto
| Livello | Tecnologia | Ruolo |
|---|---|---|
| Client | Flutter / Dart | Android, iOS, Windows, macOS, Web |
| Domain core | Dart | Modelli, classificazione, scoring, regole |
| Gmail connector | Gmail API + OAuth 2.0 | Lettura autorizzata dei messaggi |
| Local persistence | SQLite (Drift o equivalente) | Servizi, evidenze, stato scansione |
| Secure storage | Keychain / Keystore / credenziali protette desktop | Token e segreti locali |
| Backend | Python / FastAPI | Account, licenze, catalogo e API pubbliche |
| Cloud database | PostgreSQL | Solo dati account/licenza e metadati strettamente necessari |
| CI | GitHub Actions | Test, analisi statica e build |

La scelta definitiva dei pacchetti Flutter sarà fatta durante un proof of concept per ciascuna piattaforma.

## 4. Componenti client
- **Presentation:** schermate, navigazione, accessibilità e design system.
- **Application:** casi d'uso (collega casella, avvia scansione, rivedi risultati, esporta).
- **Domain:** entità, regole di classificazione, confidence score e interfacce repository.
- **Infrastructure:** Gmail API, OAuth, SQLite, secure storage, esportazione.
- **Catalog client:** scarica cataloghi firmati/versionati; mantiene una copia locale.

Il dominio non deve dipendere da Flutter UI, Gmail API o database.

## 5. Flusso di scansione
1. L'utente inserisce l'indirizzo e avvia esplicitamente la connessione al provider.
2. Il provider autentica l'utente con OAuth 2.0 / OpenID Connect; il client verifica l'identificativo stabile del soggetto e l'indirizzo restituito come verificato dal provider, confrontandolo con quello inserito.
3. Se gli indirizzi non coincidono o il provider non attesta l'email come verificata, l'associazione e la scansione vengono bloccate.
4. Solo dopo la verifica dell'identità il client richiede, con consenso separato e solo quando serve, gli scope Gmail minimi per la scansione in sola lettura.
5. Il client recupera solo i messaggi necessari alla scansione.
6. L'analisi avviene localmente: mittente, intestazioni, oggetto, testo utile e link.
7. Il risultato viene salvato nel database locale con provenienza, motivazioni e livello di affidabilità.
8. L'utente verifica i risultati e decide se aprire una procedura ufficiale o preparare una richiesta.

Non salvare il corpo integrale delle email se non è indispensabile. Preferire evidenze minimizzate e configurabili.

## 6. Backend
Il backend FastAPI è un servizio ausiliario, non un proxy Gmail:
- registrazione/login e gestione sessione;
- stato licenza e abbonamento;
- catalogo pubblico dei servizi e delle procedure;
- metadati di versione e aggiornamento;
- supporto e telemetria solo opt-in e minimizzata.

Non deve ricevere token Gmail, contenuto email, mittenti, oggetti o risultati di scansione nella configurazione standard.

## 7. Modello dati
### Locale
- MailboxConnection: provider, account label opzionale, scope, data collegamento, stato.
- Service: dominio servizio, nome, sito, categoria stimata.
- Evidence: tipo evidenza, data, oggetto minimizzato/opzionale, message reference locale, motivazioni.
- Classification: categoria, score, versione motore, motivazioni.
- DeletionGuide: URL, metodo, fonte, data verifica, livello attendibilità.
- UserAction: stato scelto dall'utente e timestamp.

### Cloud
- UserAccount: identificativo interno e dati account strettamente necessari.
- Entitlement: piano, stato, scadenze e limiti.
- CatalogRelease: versione e metadati di pubblicazione.

Non sincronizzare le tabelle locali per impostazione predefinita.

## 8. Piattaforma Web
Il browser introduce limiti diversi rispetto alle app native: storage, gestione token, redirect OAuth e disponibilità API. La versione Web sarà un target separato da validare con un proof of concept. Preferire sessioni brevi, PKCE ove supportato, nessun token persistente in localStorage e scansione nel browser solo dopo verifica delle limitazioni e del consenso Google.

## 9. Distribuzione e ambienti
- development: dati di test, OAuth client dedicati.
- staging: backend e catalogo di pre-produzione.
- production: ambienti isolati, monitoraggio, backup e gestione incidenti.
- Distribuzione client tramite store, installer desktop e hosting Web.
- Firma delle build e processo di aggiornamento verificato.

## 10. Sicurezza dell'identità e collegamento email
La procedura dettagliata è definita in [ADR-002 — Verifica proprietà casella email](ADR-002-email-ownership-verification.md). In sintesi: mai raccogliere password del provider; verificare l'identità tramite OAuth/OIDC e il claim email verificato; separare gli scope di identità da quelli Gmail; mantenere token e dati della casella sul dispositivo; consentire disconnessione e revoca.

La selezione e i vincoli degli adapter OAuth per piattaforma sono definiti in [ADR-003 — Strategia di integrazione OAuth/OIDC multipiattaforma](ADR-003-oauth-platform-strategy.md). Nessun SDK è considerato approvato per la produzione prima del proof of concept richiesto da tale decisione.

## 11. Decisioni ancora aperte
- Supporto iniziale a Gmail soltanto o anche Microsoft Outlook.
- Se la scansione Web sarà inclusa nel primo rilascio o successiva.
- Strategia di account: uso locale senza registrazione e account opzionale per Premium.
- Scelta e validazione degli SDK OAuth/OIDC per Android, iOS, macOS, Windows e Web.
- Modello di telemetria e diagnostica opt-in.

## 12. Migrazione dalla v3
La v3 Windows rimane intatta su `main`. Il lavoro multipiattaforma si sviluppa su un branch dedicato. Il classificatore e il catalogo Python sono la baseline funzionale: si documentano gli input/output, si creano casi di test condivisi e si migra la logica in Dart verificando risultati equivalenti. Nessuna riscrittura distruttiva del progetto Windows.
