import os, psycopg, pytest

PW = os.getenv("POSTGRES_PASSWORD", "postgres")
USER = os.getenv("POSTGRES_USER", "smartrecruit")
DBS = [
    ("identity", "127.0.0.1", 15433, "identity_db"),
    ("recruitment", "127.0.0.1", 5434, "recruitment_db"),
    ("candidate", "127.0.0.1", 5435, "candidate_db"),
    ("subscription", "127.0.0.1", 5436, "subscription_db"),
    ("interview", "127.0.0.1", 5437, "interview_db"),
    ("notification", "127.0.0.1", 5438, "notification_db"),
    ("analytics", "127.0.0.1", 5439, "analytics_db"),
]

@pytest.mark.parametrize("name,host,port,db", DBS)
def test_postgres_flyway_schema_history(name, host, port, db):
    conn = psycopg.connect(host=host, port=port, dbname=db, user=USER, password=PW, connect_timeout=5)
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT version();")
            version = cur.fetchone()[0]
            assert "PostgreSQL" in version
            cur.execute("SELECT COUNT(*) FROM flyway_schema_history WHERE success = true;")
            count = cur.fetchone()[0]
            assert count >= 1, f"{name} has no successful Flyway migrations"
    finally:
        conn.close()
