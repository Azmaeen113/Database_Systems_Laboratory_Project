"""Session helpers and password verification."""
from functools import wraps
from flask import session, jsonify, request
from werkzeug.security import check_password_hash, generate_password_hash


def hash_password(password: str) -> str:
    return generate_password_hash(password)


def verify_password(stored: str, provided: str) -> bool:
    """Accept Werkzeug hashes or demo seed passwords."""
    if not stored or not provided:
        return False
    if stored.startswith(("pbkdf2:", "scrypt:")):
        return check_password_hash(stored, provided)
    # Seed data uses hash_admin / hash_seller1 / … — demo password is "password"
    if stored.startswith("hash_") and provided == "password":
        return True
    return stored == provided


def current_user():
    if "user_id" not in session:
        return None
    return {
        "user_id": session["user_id"],
        "name": session.get("name"),
        "email": session.get("email"),
        "role": session.get("role"),
    }


def login_user(user_row):
    session.clear()
    session["user_id"] = int(user_row["user_id"])
    session["name"] = user_row["name"]
    session["email"] = user_row["email"]
    session["role"] = user_row["role"]
    session.permanent = True


def logout_user():
    session.clear()


def login_required(fn):
    @wraps(fn)
    def wrapper(*args, **kwargs):
        if not current_user():
            return jsonify({"error": "Login required"}), 401
        return fn(*args, **kwargs)

    return wrapper


def role_required(*roles):
    def decorator(fn):
        @wraps(fn)
        def wrapper(*args, **kwargs):
            user = current_user()
            if not user:
                return jsonify({"error": "Login required"}), 401
            if user["role"] not in roles:
                return jsonify({"error": "Forbidden for role"}), 403
            return fn(*args, **kwargs)

        return wrapper

    return decorator


def json_body():
    return request.get_json(silent=True) or {}
