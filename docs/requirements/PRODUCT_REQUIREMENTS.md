# Digital Footprint Cleaner — Requisiti di prodotto v1

## 1. Visione
Aiutare una persona a comprendere quali servizi online compaiono nella propria posta elettronica, distinguendo possibili registrazioni, newsletter, comunicazioni commerciali e messaggi transazionali, e guidarla nella gestione della propria impronta digitale.

## 2. Utenti
- Utente individuale che vuole fare ordine nella propria presenza digitale.
- Utente attento alla privacy che desidera analisi locale e trasparenza.
- In una fase successiva, utenti professionali o famiglie con profili separati.

## 3. Obiettivi
- Individuare servizi e possibili account sulla base di evidenze email.
- Spiegare perché ogni elemento è stato classificato in un certo modo.
- Ridurre falsi positivi e riconoscimenti errati di provider di invio come servizi effettivi.
- Fornire collegamenti a procedure di cancellazione con fonti verificabili.
- Lasciare all'utente il controllo di ogni azione.

## 4. Non-obiettivi
- Non dimostrare con certezza che un account sia ancora attivo.
- Non accedere a password o credenziali dei servizi individuati.
- Non cancellare account automaticamente.
- Non inviare richieste GDPR automaticamente.
- Non vendere, condividere o usare contenuti email per pubblicità.
- Non trasferire il contenuto della casella al backend nella configurazione standard.

## 5. Requisiti funzionali
### P0 — MVP multipiattaforma
- Onboarding con spiegazione chiara dei dati richiesti.
- Collegamento Gmail con consenso OAuth e scope in sola lettura.
- Disconnessione e istruzioni per revocare il consenso.
- Scansione avviata dall'utente, con stato e possibilità di interrompere.
- Classificazione: possibile account, newsletter, comunicazione commerciale, servizio transazionale, da verificare.
- Riconoscimento dominio servizio separato dal dominio del mittente/provider.
- Evidenze, motivazioni e livello di affidabilità visibili.
- Ricerca, filtri, ordinamento e revisione manuale.
- Stato utente: da verificare, da gestire, richiesta preparata, cancellazione confermata, non pertinente.
- Link di cancellazione solo se supportati da fonte attendibile; altrimenti ricerca guidata chiaramente indicata.
- Esportazione CSV e XLSX.
- Database locale e cancellazione dei dati locali da impostazioni.

### P1 — Versione successiva
- Scansioni incrementali e pianificate configurabili.
- Più caselle email.
- Catalogo aggiornabile e versionato.
- Report PDF e storico delle scansioni.
- Modelli di richieste privacy/GDPR modificabili dall'utente.
- Backup locale cifrato e ripristino controllato.

### P2 — Evoluzione commerciale
- Account e licenze Premium.
- Sincronizzazione multi-dispositivo esplicitamente attivata.
- Supporto provider aggiuntivi, ad esempio Microsoft.
- Funzioni Professional e gestione di più profili, previa valutazione privacy.

## 6. Requisiti non funzionali
- Interfaccia accessibile e responsive.
- Nessun segreto o token inserito nel repository.
- Cifratura dei token a riposo tramite storage sicuro della piattaforma.
- Minimizzazione dei dati e retention configurabile.
- Log senza contenuti email, token o dati personali non necessari.
- Test unitari per le regole e test d'integrazione per connettori e database.
- Errori OAuth e API comprensibili e recuperabili.
- Localizzazione iniziale italiana, predisposizione inglese.
- Prestazioni progressive: risultati consultabili senza attendere l'intera scansione.

## 7. Criteri di accettazione MVP
- L'utente comprende quali permessi concede prima di collegare Gmail.
- La scansione parte solo dopo un'azione esplicita.
- Ogni classificazione mostra almeno una motivazione verificabile.
- I provider email intermedi non vengono automaticamente scambiati per il servizio registrato.
- L'utente può correggere categoria e stato.
- Il report esportato corrisponde ai dati visibili.
- Disconnessione e cancellazione dati locali sono disponibili.
- Nessuna azione irreversibile viene eseguita automaticamente.

## 8. Metriche di qualità
- Precisione del riconoscimento su dataset di test etichettato.
- Tasso di falsi positivi per categoria.
- Copertura dei test del dominio.
- Percentuale di link catalogo con fonte e data di verifica.
- Tempo medio di scansione e tasso di errori API.

Le metriche saranno misurate su dataset sintetici o dati di test autorizzati, non su email personali raccolte senza consenso.
