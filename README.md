# Digital Footprint Cleaner — v3 MVP locale

Applicazione locale per Windows che analizza Gmail in sola lettura, individua evidenze di registrazioni e newsletter, riconosce servizi tramite mittente e link nelle email, conserva i risultati in SQLite ed esporta un report Excel.

## Funzionalità
- OAuth Google con scope `gmail.readonly`.
- Classificazione euristica delle email e riconoscimento del servizio.
- Catalogo locale di servizi e riferimenti per la cancellazione.
- Dashboard locale, ricerca guidata e bozza GDPR.
- Database SQLite ed esportazione XLSX.

## Sicurezza e limiti
I risultati sono evidenze da verificare: una email non dimostra che un account sia ancora attivo. Il programma non cancella account e non invia email. L'app ascolta su `127.0.0.1`.

Non committare mai `credentials.json`, `token.json`, database, report o dati personali. Il repository contiene solo codice, test e documentazione. GitHub Pages non esegue il backend Python.

## Configurazione
1. Python 3.11+ e Windows 10/11.
2. Abilitare Gmail API in Google Cloud e creare un OAuth Client ID di tipo Desktop app.
3. Salvare il JSON come `credentials.json` nella cartella del progetto.
4. Installare le dipendenze: `pip install -r requirements.txt`.
5. Avviare `run_windows.bat` oppure `python -m uvicorn app.main:app --host 127.0.0.1 --port 8000`.
6. Aprire http://127.0.0.1:8000.

## Test
`python -m unittest discover -s tests -v`

## Struttura
`app/` contiene API, scansione Gmail, classificatore, catalogo, storage SQLite, dashboard ed esportatore. `tests/` contiene i test unitari.
