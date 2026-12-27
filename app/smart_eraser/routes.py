"""Local legacy-Windows UI. No external mutations or email access."""
import secrets
from pathlib import Path
from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import HTMLResponse
from pydantic import BaseModel

from .engine import Store, load_catalog, privacy_draft, classify_subject

router = APIRouter(prefix="/eraser")
TOKEN = secrets.token_urlsafe(32)
HTML = Path(__file__).with_name("page.html")


def guard(request: Request, write=False):
    if request.url.hostname not in {"127.0.0.1", "localhost", "::1"}:
        raise HTTPException(403, "Local access only")
    if write:
        if not secrets.compare_digest(request.headers.get("x-dfc-csrf", ""), TOKEN):
            raise HTTPException(403, "Missing local authorization")
        origin = request.headers.get("origin")
        expected = f"{request.url.scheme}://{request.url.netloc}"
        if origin is not None and origin != expected:
            raise HTTPException(403, "Foreign origin")


class Prepare(BaseModel):
    domain: str
    label: str
    ownership: bool
    impact: bool


class Transition(BaseModel):
    expected: str
    target: str
    attested: bool


class Subject(BaseModel):
    subject: str


@router.get("", response_class=HTMLResponse)
def index(request: Request):
    guard(request)
    return HTMLResponse(HTML.read_text(encoding="utf-8").replace("__LOCAL_TOKEN__", TOKEN),
                        headers={"Cache-Control": "no-store",
                                 "Referrer-Policy": "no-referrer",
                                 "X-Frame-Options": "DENY",
                                 "Content-Security-Policy": "default-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"})


@router.get("/catalog")
def catalog(request: Request):
    guard(request)
    return list(load_catalog().values())


@router.get("/jobs")
def jobs(request: Request):
    guard(request)
    return Store().list()


@router.post("/jobs")
def prepare(request: Request, payload: Prepare):
    guard(request, True)
    try:
        job = Store().prepare(payload.domain, payload.label, payload.ownership, payload.impact)
    except (ValueError, KeyError) as exc:
        raise HTTPException(400, "Invalid catalog account or missing confirmations") from exc
    return {"id": job}


@router.post("/jobs/{job_id}/state")
def transition(request: Request, job_id: int, payload: Transition):
    guard(request, True)
    try:
        Store().transition(job_id, payload.expected, payload.target, payload.attested)
    except (ValueError, KeyError) as exc:
        raise HTTPException(409, "Invalid transition or changed recipe") from exc
    return {"ok": True}


@router.get("/jobs/{job_id}/history")
def history(request: Request, job_id: int):
    guard(request)
    return Store().history(job_id)


@router.delete("/jobs/{job_id}")
def forget(request: Request, job_id: int):
    guard(request, True)
    Store().forget(job_id)
    return {"ok": True}


@router.get("/draft/{domain}")
def draft(request: Request, domain: str):
    guard(request)
    recipe = load_catalog().get(domain)
    if not recipe:
        raise HTTPException(404, "Service not found")
    return {"draft": privacy_draft(recipe)}


@router.post("/email-hint")
def hint(request: Request, payload: Subject):
    guard(request, True)
    if len(payload.subject) > 500:
        raise HTTPException(400, "Subject too long")
    return {"hint": classify_subject(payload.subject), "verified": False}
