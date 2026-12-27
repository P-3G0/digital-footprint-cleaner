from fastapi import FastAPI, Form, HTTPException, Request
from fastapi.responses import HTMLResponse, FileResponse
from fastapi.templating import Jinja2Templates
from pathlib import Path
from urllib.parse import quote
from .storage import init_db, list_services, update_status
from .gmail_scan import scan_gmail
from .exporter import make_xlsx

from .smart_eraser.routes import router as eraser_router

app = FastAPI(title="Digital Footprint Cleaner")
app.include_router(eraser_router)
BASE = Path(__file__).resolve().parent.parent
templates = Jinja2Templates(directory=str(Path(__file__).parent / "templates"))
init_db()

@app.get("/", response_class=HTMLResponse)
def home(request: Request):
    services = list_services()
    stats = {
        "total": len(services),
        "newsletter": sum(x["category"] == "Newsletter" for x in services),
        "pending": sum(x["status"] == "Da verificare" for x in services),
        "accounts": sum(x["category"] == "Possibile account" for x in services),
        "commercial": sum(x["category"] == "Comunicazione commerciale" for x in services)
    }
    return templates.TemplateResponse("index.html", {"request": request, "services": services, "stats": stats})

@app.post("/scan")
def scan():
    try:
        return scan_gmail()
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@app.post("/status/{service_id}")
def status(service_id: int, value: str = Form(...)):
    try:
        update_status(service_id, value)
        return {"ok": True}
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))

@app.get("/gdpr/{service_id}")
def gdpr(service_id: int):
    item = next((x for x in list_services() if x["id"] == service_id), None)
    if not item:
        raise HTTPException(status_code=404, detail="Servizio non trovato")
    subject = f"Richiesta cancellazione dati personali - {item['service_name']}"
    body = f'''Spett.le {item['service_name']},

desidero esercitare il diritto alla cancellazione dei miei dati personali ai sensi dell'art. 17 del Regolamento (UE) 2016/679 (GDPR), nei limiti e alle condizioni previste dalla normativa.

Chiedo di cancellare i dati personali associati al mio indirizzo email e di confermarmi l'esito della richiesta. Qualora sussistano obblighi legali di conservazione o altri motivi che impediscano la cancellazione integrale, vi chiedo di indicarne la base giuridica e i dati eventualmente conservati.

Indirizzo email interessato: [INSERIRE IL PROPRIO INDIRIZZO]

Cordiali saluti'''
    return {"subject": subject, "body": body, "note": "Bozza generica: verifica il titolare del trattamento e adatta la richiesta. Non è stata inviata."}

@app.get("/search-delete/{service_id}")
def search_delete(service_id: int):
    item = next((x for x in list_services() if x["id"] == service_id), None)
    if not item:
        raise HTTPException(status_code=404, detail="Servizio non trovato")
    if item.get("deletion_url"):
        from fastapi.responses import RedirectResponse
        return RedirectResponse(item["deletion_url"])
    q = quote(f"{item['service_name']} {item['domain']} delete account official")
    from fastapi.responses import RedirectResponse
    return RedirectResponse(f"https://www.google.com/search?q={q}")

@app.get("/export")
def export():
    path = BASE / "digital_footprint_report.xlsx"
    make_xlsx(path)
    return FileResponse(path, filename="digital_footprint_report.xlsx",
                        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")

