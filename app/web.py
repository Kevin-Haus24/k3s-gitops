import logging

import psycopg
from fastapi import FastAPI, Request
from fastapi.responses import PlainTextResponse
from fastapi.templating import Jinja2Templates

import db

log = logging.getLogger("uvicorn.error")
app = FastAPI(title="Status page")
templates = Jinja2Templates(directory="templates")


@app.exception_handler(psycopg.Error)
def database_error(request: Request, error: psycopg.Error):
    log.error("database error: %s", error)
    return PlainTextResponse("Database is unavailable", status_code=503)


@app.get("/healthz")
def healthz():
    return {"status": "ok"}


@app.get("/api/status")
def api_status():
    return db.status()


@app.get("/")
def index(request: Request):
    return templates.TemplateResponse(request, "index.html", {"sites": db.status()})
