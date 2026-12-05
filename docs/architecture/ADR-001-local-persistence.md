# ADR-001 — Persistenza locale multipiattaforma

- **Stato:** proof of concept in corso; adozione in produzione non ancora confermata
- **Data:** 2026-12-05
- **Ambito:** client Flutter in `apps/digital_footprint_cleaner/`

## Contesto

Il progetto deve conservare localmente account individuati, evidenze minimizzate, classificazioni e decisioni dell'utente. La persistenza deve coprire Android, iOS, Windows, macOS e Web senza trasferire i dati delle scansioni al backend.

L'interfaccia repository è separata dalla UI. Il proof of concept ha introdotto un database Drift/SQLite, un repository persistente asincrono e test automatici per le operazioni principali.

## Valutazione

### Opzione selezionata per il proof of concept: Drift su SQLite

Drift offre un modello relazionale tipizzato, migrazioni dello schema, transazioni e query reattive. La documentazione dichiara supporto per Android, iOS, Windows, macOS e Web, ma il supporto dichiarato non equivale a una verifica completata su tutti i target di questo progetto.

- **Android/iOS/macOS:** configurazione basata sul backend SQLite nativo.
- **Windows:** configurazione basata sul backend SQLite/FFI.
- **Web:** richiede backend WebAssembly e worker; build, caricamento degli asset e persistenza nel browser non sono ancora validati in questo progetto.
- **Codice condiviso:** modello e query restano condivisi; l'apertura della connessione dipende dalla piattaforma.

Documentazione di riferimento:
- https://drift.simonbinder.eu/platforms/
- https://drift.simonbinder.eu/platforms/web/
- https://pub.dev/packages/drift_flutter

### Alternativa valutata: sqflite

Sqflite è maturo per mobile e desktop, ma la copertura richiede pacchetti/factory differenti. Il supporto Web tramite `sqflite_common_ffi_web` è indicato come sperimentale; per questo progetto multipiattaforma non è la prima scelta.

Documentazione:
- https://pub.dev/documentation/sqflite/latest/
- https://pub.dev/documentation/sqflite_common/latest/

## Decisione

Adottare **Drift come tecnologia del proof of concept**, senza considerare ancora conclusa la validazione multipiattaforma o approvata l'adozione in produzione.

Nel codice sono già presenti:
1. dipendenze Drift e configurazione del database;
2. schema iniziale per gli account individuati;
3. factory `AppDatabase.defaults()` con selezione del backend per le piattaforme native supportate;
4. repository persistente asincrono;
5. test per CRUD, rollback transazionale e persistenza dopo chiusura e riapertura del database;
6. controlli di CI Flutter e Python.

La validazione ancora necessaria comprende:
1. build e apertura database su Android, iOS, Windows e macOS;
2. build Web, caricamento dei file WASM/worker e persistenza tra riavvii;
3. CRUD e transazioni sui backend di ogni piattaforma;
4. migrazioni dello schema, inclusa una migrazione reale dalla versione iniziale;
5. comportamento offline e gestione errori/quota/storage del browser;
6. strategia di backup, esportazione e cancellazione locale;
7. test automatici in CI per ogni backend effettivamente supportato.

## Conseguenze e vincoli

- Il repository espone operazioni asincrone; la UI deve gestire caricamento, errore e aggiornamento dopo le operazioni.
- Il database resta locale: nessuna sincronizzazione automatica delle evidenze verso PostgreSQL.
- WebAssembly e worker saranno asset di build versionati e verificati nella pipeline prima di dichiarare il supporto Web.
- Il database non sostituisce il secure storage del sistema operativo: i token OAuth non devono essere salvati in chiaro nel database.
- La scelta finale resta subordinata al completamento del proof of concept. Se un target non supera i test, si rivaluta il backend senza cambiare il dominio o il contratto repository.
- La versione Windows v3 esistente resta separata e intatta.


## Identità stabile dei record (2026-12-05)

Il modello di dominio espone ora l'identificativo numerico locale assegnato dal repository. Il repository in memoria assegna identificativi deterministici per i record iniziali e progressivi per i nuovi inserimenti; Drift riutilizza la chiave primaria già presente nella tabella.

Gli aggiornamenti dello stato si basano esclusivamente su questo identificativo, non più sulla combinazione modificabile o non univoca di nome servizio e dominio. Non è richiesta una migrazione SQL perché la chiave primaria esisteva già nello schema. Un record privo di identificativo persistito o non più presente viene rifiutato esplicitamente.
