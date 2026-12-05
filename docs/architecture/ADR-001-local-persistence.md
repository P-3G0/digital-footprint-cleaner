# ADR-001 — Persistenza locale multipiattaforma

- **Stato:** proposta approvata per proof of concept; adozione in produzione non ancora confermata
- **Data:** 2026-12-05
- **Ambito:** client Flutter in `apps/digital_footprint_cleaner/`

## Contesto

Il progetto deve conservare localmente account individuati, evidenze minimizzate, classificazioni e decisioni dell'utente. La persistenza deve coprire Android, iOS, Windows, macOS e Web senza trasferire i dati delle scansioni al backend.

L'interfaccia `AccountFindingRepository` è già separata dalla UI, ma l'implementazione attuale è in memoria e i metodi sono sincroni. Un database reale richiede operazioni asincrone e test di persistenza.

## Valutazione

### Opzione preferita: Drift su SQLite

Drift offre un modello relazionale tipizzato, migrazioni dello schema, transazioni e query reattive. La documentazione dichiara supporto per Android, iOS, Windows, macOS e Web.

- **Android/iOS/macOS:** backend SQLite nativo disponibile.
- **Windows:** backend nativo tramite SQLite/FFI.
- **Web:** backend WebAssembly con worker; usa le API browser disponibili e può ricorrere a IndexedDB quando il File System Access API non è disponibile.
- **Codice condiviso:** il modello e le query possono restare comuni; cambia il modo in cui viene aperta la connessione secondo la piattaforma.

Documentazione di riferimento:
- https://drift.simonbinder.eu/platforms/
- https://drift.simonbinder.eu/platforms/web/
- https://pub.dev/packages/drift_flutter

### Alternativa: sqflite

Sqflite è maturo per mobile e desktop, ma la copertura richiede pacchetti/factory differenti. Il supporto Web tramite `sqflite_common_ffi_web` è indicato come sperimentale; per questo progetto multipiattaforma non è la prima scelta.

Documentazione:
- https://pub.dev/documentation/sqflite/latest/
- https://pub.dev/documentation/sqflite_common/latest/

## Decisione proposta

Usare **Drift come prima opzione da validare** per la persistenza locale. Non aggiungere ancora dipendenze né generare codice database finché il proof of concept non ha verificato:

1. build e apertura database su Android, iOS, Windows e macOS;
2. build Web, caricamento dei file WASM/worker e persistenza tra riavvii;
3. CRUD, transazioni e migrazione da schema v1 a v2;
4. comportamento in modalità offline e gestione errori/quota/storage del browser;
5. test automatici su CI per ogni backend;
6. strategia di backup, esportazione e cancellazione locale;
7. protezione dei dati sensibili e dei token: il database non sostituisce il secure storage del sistema operativo e non deve contenere token OAuth in chiaro.

## Conseguenze e vincoli

- L'interfaccia repository dovrà diventare asincrona (ad esempio `Future<List<AccountFinding>>` e `Future<void>`).
- La UI dovrà gestire caricamento, errore e aggiornamento dopo le operazioni.
- Il database resterà locale: nessuna sincronizzazione automatica delle evidenze verso PostgreSQL.
- WebAssembly e worker saranno asset di build versionati e verificati nella pipeline.
- La scelta finale resta subordinata al proof of concept. Se un target non supera i test, si rivaluta il backend senza cambiare il dominio o il contratto repository.
- La versione Windows v3 esistente resta separata e intatta.
