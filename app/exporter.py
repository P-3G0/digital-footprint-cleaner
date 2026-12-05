from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill
from .storage import list_services

def make_xlsx(path):
    wb = Workbook()
    ws = wb.active
    ws.title = "Servizi individuati"
    headers = ["Servizio", "Dominio servizio", "Dominio mittente", "Sito", "Procedura cancellazione", "Link cancellazione", "Fonte catalogo", "Match %", "Mittente", "Categoria stimata", "Affidabilità %", "Email/evidenze", "Motivazioni", "Ultima data", "Ultimo oggetto", "Stato"]
    ws.append(headers)
    for c in ws[1]:
        c.font = Font(bold=True, color="FFFFFF")
        c.fill = PatternFill("solid", fgColor="243B53")
    for x in list_services():
        ws.append([x["service_name"], x["domain"], x.get("sender_domain"), x.get("website_url"), x.get("deletion_method"), x.get("deletion_url"), x.get("catalog_source"), x.get("match_confidence"), x["sender"], x["category"], x["confidence"], x["evidence_count"], "; ".join(x["classification_reasons_list"]), x["latest_date"], x["latest_subject"], x["status"]])
    for col, width in {"A":24,"B":28,"C":28,"D":32,"E":45,"F":50,"G":30,"H":12,"I":34,"J":28,"K":16,"L":16,"M":65,"N":28,"O":42,"P":24}.items():
        ws.column_dimensions[col].width = width
    ws.freeze_panes = "A2"
    ws.auto_filter.ref = ws.dimensions
    wb.save(path)
