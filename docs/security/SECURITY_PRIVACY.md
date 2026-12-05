# Digital Footprint Cleaner — Sicurezza e privacy v1

## 1. Principi
Il prodotto tratta dati potenzialmente molto sensibili perché la posta elettronica può rivelare abitudini, relazioni, acquisti e altri aspetti personali. La minimizzazione deve essere applicata prima della raccolta, non soltanto dopo.

## 2. Gmail e OAuth
- Richiedere inizialmente soltanto accesso Gmail in sola lettura, limitato agli usi documentati.
- Non chiedere mai password Google all'interno dell'app.
- Usare OAuth ufficiale e flussi adatti al tipo di client; non incorporare client secret in app pubbliche.
- Conservare token solo nello storage sicuro del sistema operativo.
- Prevedere disconnessione, eliminazione locale dei token e istruzioni per revocare l'accesso Google.
- Separare client OAuth di sviluppo, staging e produzione.
- Prima della distribuzione, verificare classificazione degli scope, requisiti di verifica Google, eventuale security assessment e policy applicabili. Non presumere che lo scope Gmail sia esente da verifica.

## 3. Minimizzazione e trattamento locale
- Elaborare i messaggi sul dispositivo quando tecnicamente possibile.
- Non inviare al backend email, corpi, oggetti, mittenti, link personali, token o risultati dettagliati.
- Non conservare il corpo completo se non necessario.
- Salvare soltanto le evidenze necessarie a spiegare il risultato; consentire all'utente di cancellarle.
- Non usare contenuti email per pubblicità, profilazione commerciale o addestramento.
- Telemetria disattivata per impostazione predefinita o strettamente anonima e opt-in, previa valutazione.

## 4. Storage
- SQLite locale con protezioni adeguate alla piattaforma e valutazione della cifratura del database.
- Token in Keychain, Android Keystore o equivalente sicuro desktop.
- Proteggere backup ed esportazioni: i file XLSX/CSV possono contenere dati personali e devono essere salvati solo su richiesta.
- Evitare database, token, report, file OAuth e log personali nel repository Git.

## 5. Backend e multi-tenancy
- Il backend gestisce account, licenze e catalogo; non è un proxy della posta.
- Separazione rigorosa dei dati tra utenti.
- Autorizzazione server-side su ogni risorsa, rate limiting e protezione da abuso.
- Cifratura in transito e a riposo; gestione e rotazione dei segreti.
- Nessun token Gmail lato server nella configurazione local-first.
- Backup, retention e cancellazione degli account documentati.

## 6. Sicurezza applicativa
- Threat modeling prima del rilascio.
- Dipendenze bloccate e aggiornate; scansione vulnerabilità.
- Validazione input, protezione deep link e redirect OAuth.
- Nessun URL di cancellazione non verificato presentato come ufficiale.
- Prevenire open redirect, phishing e link malevoli; mostrare dominio di destinazione prima dell'apertura.
- Logging senza token, contenuti email o identificatori non necessari.
- Gestione incidenti e divulgazione vulnerabilità.

## 7. GDPR e compliance
Questa specifica è un punto di partenza tecnico e non costituisce parere legale. Prima del lancio commerciale occorre una valutazione legale e privacy dedicata, che includa almeno:
- ruoli privacy e basi giuridiche per ogni trattamento;
- informativa trasparente e registro dei trattamenti ove applicabile;
- tempi di conservazione e procedure di cancellazione;
- diritti degli interessati e canali di contatto;
- contratti con fornitori e trasferimenti internazionali, se presenti;
- valutazione della necessità di una DPIA;
- policy store e requisiti specifici Google OAuth/Gmail API.

## 8. Rischi e mitigazioni
| Rischio | Mitigazione |
|---|---|
| Token sottratti | Storage sicuro, scope minimo, revoca e rotazione |
| Falso servizio riconosciuto | Evidenze, score spiegabile, conferma utente |
| Link di cancellazione malevolo | Catalogo con fonte, data verifica e dominio mostrato |
| Esportazione esposta | Esportazione esplicita, avviso e scelta percorso |
| Dati inviati accidentalmente al cloud | API minimali, test privacy e logging controllato |
| Uso improprio delle API | Rate limiting, consenso e rispetto policy provider |

## 9. Gate prima del rilascio
Non distribuire pubblicamente finché non sono completati:
- revisione del flusso OAuth e verifica dei requisiti Google;
- threat model e test di sicurezza;
- informativa privacy, termini e retention;
- verifica delle policy di ogni store;
- test di cancellazione account e dati;
- audit dei log, crash report e telemetria.
