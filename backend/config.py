"""Flask application configuration."""
import os
from dotenv import load_dotenv

load_dotenv()


class Config:
    SECRET_KEY = os.getenv("SECRET_KEY", "dev-secret-change-in-production")
    ORACLE_USER = os.getenv("ORACLE_USER", "marketplace")
    ORACLE_PASSWORD = os.getenv("ORACLE_PASSWORD", "marketplace")
    # Oracle XE 11g uses SERVICE_NAME XE (not XEPDB1)
    ORACLE_DSN = os.getenv("ORACLE_DSN", "localhost:1521/XE")
    ORACLE_CLIENT_LIB = os.getenv(
        "ORACLE_CLIENT_LIB",
        r"C:\Users\sajin\scoop\apps\oracle-instant-client\current",
    )
    SESSION_COOKIE_HTTPONLY = True
    SESSION_COOKIE_SAMESITE = "Lax"
