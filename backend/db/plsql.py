"""Thin helpers to call Oracle 11g PL/SQL package pkg_marketplace."""
import oracledb
from db.connection import get_connection


def call_proc(name, params):
    """
    Call a procedure with IN/OUT binds.
    params: list of values or ('OUT', type) tuples.
    Returns list of OUT values in order.
    """
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            binds = []
            out_vars = []
            for p in params:
                if isinstance(p, tuple) and len(p) == 2 and p[0] == "OUT":
                    var = cur.var(p[1])
                    binds.append(var)
                    out_vars.append(var)
                else:
                    binds.append(p)
            cur.callproc(name, binds)
            conn.commit()
            return [v.getvalue() for v in out_vars]
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def call_pkg(proc, params):
    """Call pkg_marketplace.<proc>."""
    return call_proc(f"pkg_marketplace.{proc}", params)


def out_str():
    return ("OUT", str)


def out_num():
    return ("OUT", oracledb.NUMBER)
