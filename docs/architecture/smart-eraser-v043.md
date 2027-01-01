# Smart Eraser 0.4.3 (build 12) — decisioni esplicite per servizio

## Flusso
- I miei servizi: Mantieni / Elimina / Non è mio, con annullamento della decisione.
- Gli alias noti si aggregano tramite il catalogo esistente, non tramite somiglianza generica. Una decisione aggiorna atomicamente tutti i riscontri del servizio.
- Home e lista usano lo stesso modello di raggruppamento; Google è protetto. Indizi deboli non sono prove di registrazione.
- Smart Eraser mostra solo decisioni esplicite Elimina, deduplicate per servizio e non già in coda. Nessuna seconda selezione. Una conferma riepiloga servizi e rischi prima della preparazione locale.
- Le procedure esistenti senza autorizzazione attuale rimangono nello storico ma non possono aprire canali esterni o predisporre messaggi privacy. Un cambio di decisione non annulla una richiesta già inviata al titolare.
- Per le procedure ufficiali disponibili si apre il percorso verificato; non vengono effettuate cancellazioni esterne automatiche. CAPTCHA, credenziali, conferme e altri passaggi obbligatori restano al titolare. Nessuno stato di avvenuta cancellazione viene inferito dalla sola apertura di una pagina.

## Compatibilità dati
Il campo status resta TEXT, con schema SQLite invariato. Si aggiungono kept, eraseRequested, notMine. confirmed identifica un riconoscimento storico, mai un'intenzione di cancellazione; dismissed resta escluso se tutti i riscontri del gruppo erano esclusi; stati sconosciuti o conflitti richiedono revisione. Una decisione esplicita coerente prevale sui nuovi indizi non revisionati. Le evidenze e le procedure precedenti non vengono cancellate nella migrazione.

## Collaudo
Test di dominio, repository, widget e persistenza Android: alias, vecchi stati, protezione Google, domini anomali, decisioni discordanti, cambi di scelta, conferma unica, esclusione delle procedure sospese. La pipeline firma e verifica la versione dell'APK e riproduce il database storico su emulatore CI. Nessun account reale coinvolto.
