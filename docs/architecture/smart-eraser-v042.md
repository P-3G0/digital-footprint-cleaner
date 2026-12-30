# Smart Eraser 0.4.2 — sviluppo del 30 dicembre 2026

Base: 0.4.1+10 / 29813ac2e5456d776a2cff9bedea476a73063ca7. Nessuna modifica allo schema SQLite o al percorso di scansione generale.

## Flusso
- La decisione “È un mio account” è un riconoscimento locale; non chiude il servizio. “Non è mio / escludi” non cancella dal sito.
- Sottodomini sconosciuti con tre etichette identiche consecutive restano indizi anomali e non possono entrare nella coda; i job storici sono conservati ma bloccati. Un gruppo di alias noto può essere riconosciuto con una sola azione, senza modificare gli altri riscontri.
- La selezione multipla crea una coda; i domini riconosciuti come alias di un servizio con ricetta sono ricondotti al dominio ufficiale. Nessuna azione esterna è attestata dall'apertura di un sito.
- Si apre la prima pagina ufficiale; in seguito “Apri prossimo sito” consente di passare al servizio successivo. Lo stato della richiesta è aggiornato solo dopo attestazione dell'utente.
- Experteer: modulo ufficiale italiano https://www.experteer.it/docs/contact e contatto privacy documentato in https://www.experteer.it/terms/privacy_policy (30/12/2026). Il compositore mailto è facoltativo, precompila una bozza e richiede invio da parte dell'utente; non richiede scope Gmail di scrittura né promette l'eliminazione. Verificare eventuali abbonamenti prima di chiudere.
- Il controllo Gmail cerca fino a 100 messaggi candidati per le procedure aperte del catalogo, dal consenso in coda, utilizzando Gmail readonly con verifica del profilo autorizzato. Esclude spam/cestino e posta inviata; chiede soltanto gli header From e Subject e internalDate. Controlla il suffisso del dominio, la data e il tipo di segnale. Gli alias espliciti del catalogo sono riconosciuti. Non trasferisce header, contenuti, ID dei messaggi, URL o access token a Flutter. Non segue link e non modifica messaggi o stati dei job. Il report è temporaneo e può essere parziale. Un mittente apparente può essere falsificato; le indicazioni non costituiscono prova di cancellazione. Per controllare più caselle, verificare ciascuna in Scansione: lo storico preesistente non è associato in modo persistente a una singola casella.
- Riferimenti API: https://developers.google.com/workspace/gmail/api/reference/rest/v1/users.messages/list e https://developers.google.com/workspace/gmail/api/reference/rest/v1/users.messages/get .

## Limiti aperti
Nessun servizio del catalogo ha al momento un'API consumer di cancellazione autorizzata integrata. Non eseguire automazioni browser non approvate, aggiramento di protezioni, invii automatici non autorizzati o cancellazioni reali nei test. Il controllo Gmail è a richiesta, non un servizio in background. Per domini senza ricetta, nessun invio o automazione: identificare il titolare del servizio. La decisione “Mantieni” distinta dal riconoscimento resta da progettare senza rompere le decisioni già persistite. I test su smartphone restano indispensabili.

## Regressioni richieste prima della consegna
Test dei target, alias, privacy composer, convalida bridge, annullamento, segnali da dominio/data/casella errati, suggerimenti che non cambiano lo stato, classificazione JVM, test Flutter esistenti, Android SQLite e smoke APK firmato, build Windows/Web. Non distribuire un APK senza CI verde e verifica provenienza.
