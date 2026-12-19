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

## 9. P1 — Discovery multi-fonte dell'impronta digitale (approvato per roadmap)

### 9.1 Visione
Estendere la ricostruzione dei servizi online oltre le sole evidenze Gmail, attraverso connettori indipendenti e attivabili separatamente. La funzione deve produrre un inventario di **servizi candidati**, con provenienza, data, motivazione e livello di affidabilità; non deve promettere di trovare ogni account né dichiarare attivo un account sulla sola base di una traccia.

### 9.2 Fonti previste
- **Gmail (fonte già in sviluppo):** conferme di registrazione, messaggi di benvenuto, verifiche, ricevute e notifiche. Conservare il perimetro metadata-only e i limiti di scansione già definiti.
- **App e servizi collegati a Google:** valutare le interfacce ufficiali disponibili per mostrare applicazioni/servizi collegati o autorizzati. Non presumere che tutte le connessioni siano accessibili via API; se non esiste un'interfaccia supportata, offrire istruzioni o importazione volontaria di un'esportazione ufficiale.
- **Ricerca Web pubblica:** ricerca di occorrenze pubblicamente indicizzate dell'indirizzo o di identificatori scelti dall'utente, tramite provider/API conformi ai termini d'uso. Prima di ogni ricerca mostrare chiaramente che l'identificatore può essere comunicato al motore/provider esterno; richiedere consenso specifico. Nessuna enumerazione aggressiva o scraping contrario ai termini.
- **Data breach conosciuti:** integrazione opzionale con servizi reputabili (es. Have I Been Pwned), subordinata a verifica di API, condizioni, costi e trattamento dati. Spiegare che una corrispondenza segnala un'esposizione nota, non prova una registrazione attiva né una compromissione attuale. Nessuna ricerca di password o credenziali.
- **Browser e password manager:** analisi locale e volontaria di esportazioni fornite dall'utente (es. cronologia o elenco siti/password salvate). Non leggere archivi protetti del browser né estrarre password in chiaro; preferire parsing locale dei soli domini e metadati necessari. Eliminare o non importare campi segreti.

### 9.3 Requisiti di privacy e sicurezza
- Ogni fonte deve essere un connettore separato, disattivabile e con consenso granulare; nessuna fonte aggiuntiva viene interrogata automaticamente dopo il collegamento Gmail.
- Preferire elaborazione locale. Prima di inviare email, hash, domini o altri identificatori a terzi, mostrare quali dati vengono trasmessi, a chi, per quale scopo e ottenere consenso esplicito.
- Non inviare password, token OAuth, contenuti email, oggetti o corpi dei messaggi ai motori di ricerca o ai provider di verifica.
- Non effettuare scansioni di porte/reti, tentativi di login, reset password, registrazioni di prova o enumerazione di account presso siti terzi.
- Rispettare termini d'uso, limiti API, minimizzazione, retention e cancellazione dei dati. Non memorizzare risultati grezzi non necessari.
- Deduplicare le evidenze e mantenere la provenienza per ogni servizio candidato; separare chiaramente evidenza diretta, corrispondenza pubblica, esposizione in breach e inferenza.
- L'utente deve poter correggere, ignorare o cancellare ogni candidato e revocare ogni connettore.

### 9.4 Risultati e classificazione
Ogni risultato multi-fonte deve includere almeno: nome/dominio candidato, fonte, data di rilevazione, descrizione dell'evidenza, livello di affidabilità e stato di revisione. Stati suggeriti: **confermato dall'utente**, **probabile**, **da verificare**, **non pertinente**. La presenza in una fonte non dimostra che l'account sia ancora attivo.

### 9.5 Sequenza di realizzazione proposta
1. Stabilizzare e verificare la scansione Gmail e la relativa diagnostica.
2. Progettare il modello comune delle evidenze e l'interfaccia dei connettori, mantenendo Gmail come prima implementazione.
3. Valutare e prototipare il connettore Google per app/servizi collegati, verificando prima le API ufficiali effettivamente disponibili.
4. Aggiungere una ricerca Web pubblica solo dopo aver progettato consenso, trasparenza sulla condivisione dell'identificatore e limiti del provider.
5. Valutare l'integrazione breach con API e condizioni verificate.
6. Aggiungere importazione locale e facoltativa dei dati browser, senza acquisire password.

Questa sezione è una roadmap approvata; non implica che i connettori siano già implementati o che siano disponibili API per ogni fonte.

## 10. Ricerca web assistita e gestione account — stato implementativo

- La scheda Account può avviare una ricerca web manuale per singolo servizio usando esclusivamente nome e dominio del servizio.
- La ricerca non invia l'indirizzo email, token, contenuti o identificatori personali al motore di ricerca.
- La ricerca di istruzioni di eliminazione è una ricerca di supporto, non un collegamento già verificato: l'utente deve controllare dominio, titolare del sito e autenticità della procedura prima di seguire istruzioni.
- I comandi Conferma ed Escludi modificano soltanto lo stato locale del risultato. Non cancellano account, non revocano OAuth e non modificano dati presso servizi terzi.
- Non è implementata alcuna cancellazione automatica di account.
- Una ricerca pubblica che utilizzi indirizzi email o altri identificatori personali richiede un flusso separato con informativa sul provider destinatario, consenso specifico e scelta esplicita dell'identificatore. Non deve essere aggiunta alla ricerca per nome/dominio.
- L'importazione automatica di app collegate a Google, la consultazione automatica di breach e la ricerca cross-web tramite provider API restano connettori futuri e richiedono verifica tecnica, contrattuale e privacy prima dell'attivazione.


## 10. Primo prototipo di pulizia multi-fonte

- Gmail Android: campioni da 25, 100 o 500 messaggi degli ultimi 365 giorni; predefinito 500. Il nuovo campione è ancora basato sui messaggi più recenti, non è una scansione incrementale dell’intero archivio. Il contatore avanza per batch elaborato e i limiti di quota sono comunicati senza dichiarare una scansione completa.
- Cronologia: importazione esplicita di `BrowserHistory.json` (Google Takeout) o TXT con un URL HTTP(S) per riga. Limiti: 5 MB, 10.000 record e 1.000 domini/servizi. Solo host e provenienza sono conservati: nessun percorso, query, titolo, credenziale o chiamata ai siti visitati.
- Web: dopo verifica dell'identità, apertura volontaria della ricerca esatta dell'indirizzo su Google, previo avviso della condivisione. Inserimento manuale degli URL pubblici pertinenti dopo verifica da parte dell'utente; la app non recupera e non valida automaticamente l'elenco dei risultati. Nessuna enumerazione di login o reset password.
- Inventario: merge locale per dominio canonico di catalogo o host valido, evidenze di fonte distinte e decisioni utente conservate. La presenza di un dominio non dimostra l’esistenza di un account. Esclusione e dichiarazione di eliminazione sono stati separati; quest’ultima richiede una conferma esplicita e non attesta la cancellazione lato servizio.
- Limiti prima del rilascio: verificare Android reale e quote Gmail, browser persistence Web, OAuth Windows/Web, import su ogni piattaforma, isolamento dei profili (l’inventario corrente è unico per installazione), scansione incrementale, catalogo di procedure ufficiali e cancellazione locale. Nessuna promessa di coverage completa.
