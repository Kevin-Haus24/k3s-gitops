import logging
import os
import signal
import threading
import time

import httpx
import psycopg
from prometheus_client import Gauge, start_http_server

import db

SITES = os.environ["SITES"].split()
INTERVAL = int(os.getenv("CHECK_INTERVAL", "60"))
TIMEOUT = 10

METRICS_PORT = 8001

SITE_UP = Gauge("site_up", "1 if the last check succeeded, 0 if it failed", ["url"])
SITE_SECONDS = Gauge("site_response_seconds", "Duration of the last check", ["url"])

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
logging.getLogger("httpx").setLevel(logging.WARNING)
log = logging.getLogger("checker")

stop = threading.Event()


def check(url):
    start = time.monotonic()
    try:
        response = httpx.get(url, timeout=TIMEOUT, follow_redirects=True)
        up = response.status_code < 400
        detail = str(response.status_code)
    except (httpx.HTTPError, httpx.InvalidURL) as error:
        up = False
        detail = type(error).__name__
    ms = round((time.monotonic() - start) * 1000)
    return up, detail, ms

def wait_for_database():
    while not stop.is_set():
        try:
            db.init()
            return
        except psycopg.OperationalError as error:
            log.warning("database is not ready: %s", error)
            stop.wait(5)


def main():
    signal.signal(signal.SIGTERM, lambda *_: stop.set())
    signal.signal(signal.SIGINT, lambda *_: stop.set())
    start_http_server(METRICS_PORT)
    wait_for_database()
    log.info("started: %d sites, every %d s", len(SITES), INTERVAL)

    while not stop.is_set():
        for url in SITES:
            if stop.is_set():
                break
            up, detail, ms = check(url)
            SITE_UP.labels(url).set(up)
            SITE_SECONDS.labels(url).set(ms / 1000)
            log.info("%s %s %s %d ms", "UP" if up else "DOWN", url, detail, ms)
            try:
                db.save(url, up, detail, ms)
            except psycopg.Error as error:
                log.error("not saved: %s", error)
        stop.wait(INTERVAL)

    log.info("stopped")


if __name__ == "__main__":
    main()