import os

import psycopg
from psycopg.rows import dict_row

DATABASE_URL = os.environ["DATABASE_URL"]


def connect():
    return psycopg.connect(DATABASE_URL, connect_timeout=5, options="-c timezone=UTC")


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


def status():
    with connect() as conn:
        return conn.cursor(row_factory=dict_row).execute("""
            WITH last AS (
                SELECT DISTINCT ON (url) url, up, detail, ms, checked_at
                FROM checks
                ORDER BY url, checked_at DESC
            ),
            day AS (
                SELECT url, round(100.0 * count(*) FILTER (WHERE up) / count(*), 1)::float AS uptime
                FROM checks
                WHERE checked_at > now() - interval '24 hours'
                GROUP BY url
            )
            SELECT url, up, detail, ms, checked_at, uptime,
                   checked_at < now() - interval '5 minutes' AS stale
            FROM last JOIN day USING (url)
            ORDER BY url
        """).fetchall()