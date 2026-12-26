import os

import psycopg

DATABASE_URL = os.environ["DATABASE_URL"]


def connect():
    return psycopg.connect(DATABASE_URL, connect_timeout=5)


def init():
    with connect() as conn:
        conn.execute("""
            CREATE TABLE IF NOT EXISTS checks (
                id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                url        text        NOT NULL,
                up         boolean     NOT NULL,
                detail     text        NOT NULL,
                ms         integer     NOT NULL,
                checked_at timestamptz NOT NULL DEFAULT now()
            )
        """)
        conn.execute("CREATE INDEX IF NOT EXISTS checks_url_time ON checks (url, checked_at DESC)")


def save(url, up, detail, ms):
    with connect() as conn:
        conn.execute(
            "INSERT INTO checks (url, up, detail, ms) VALUES (%s, %s, %s, %s)",
            (url, up, detail, ms),
        )
