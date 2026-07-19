"""Oracle database connection helper using oracledb (thick mode for XE 11g)."""
import os
import oracledb
from config import Config

_client_ready = False


def _ensure_client():
    """Initialize Instant Client once — required for Oracle 11g."""
    global _client_ready
    if _client_ready:
        return
    lib_dir = Config.ORACLE_CLIENT_LIB or os.environ.get("ORACLE_CLIENT_LIB")
    try:
        if lib_dir and os.path.isdir(lib_dir):
            oracledb.init_oracle_client(lib_dir=lib_dir)
        else:
            oracledb.init_oracle_client()
    except oracledb.ProgrammingError as exc:
        # Already initialized in this process
        if "already been initialized" not in str(exc).lower():
            raise
    _client_ready = True


def get_connection():
    """Return a new Oracle connection. Caller must close it."""
    _ensure_client()
    return oracledb.connect(
        user=Config.ORACLE_USER,
        password=Config.ORACLE_PASSWORD,
        dsn=Config.ORACLE_DSN,
    )


def fetch_all(query, params=None):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(query, params or {})
            cols = [d[0].lower() for d in cur.description]
            rows = []
            for row in cur.fetchall():
                item = {}
                for col, val in zip(cols, row):
                    if hasattr(val, "read"):  # LOB / CLOB
                        val = val.read()
                    item[col] = val
                rows.append(item)
            return rows
    finally:
        conn.close()


def fetch_one(query, params=None):
    rows = fetch_all(query, params)
    return rows[0] if rows else None


def execute_dml(query, params=None):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(query, params or {})
        conn.commit()
    finally:
        conn.close()


def execute_returning(query, params=None, out_vars=None):
    """Execute DML with OUT binds. Returns dict of out var values."""
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            binds = dict(params or {})
            if out_vars:
                for name, typ in out_vars.items():
                    binds[name] = cur.var(typ)
            cur.execute(query, binds)
            conn.commit()
            if not out_vars:
                return {}
            return {name: binds[name].getvalue() for name in out_vars}
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()
