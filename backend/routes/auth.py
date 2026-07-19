"""Authentication routes — login, register, session profile."""
from flask import Blueprint, jsonify
from db.connection import fetch_one, execute_dml
from auth_utils import (
    hash_password,
    verify_password,
    login_user,
    logout_user,
    current_user,
    login_required,
    json_body,
)

auth_bp = Blueprint("auth", __name__, url_prefix="/api/auth")


@auth_bp.route("/register", methods=["POST"])
def register():
    data = json_body()
    name = (data.get("name") or "").strip()
    email = (data.get("email") or "").strip().lower()
    password = data.get("password") or ""
    phone = (data.get("phone") or "").strip() or None
    role = data.get("role", "buyer")

    if role not in ("buyer", "seller"):
        return jsonify({"error": "Role must be buyer or seller"}), 400
    if not name or not email or len(password) < 4:
        return jsonify({"error": "Name, email, and password (min 4 chars) required"}), 400

    existing = fetch_one("SELECT user_id FROM users WHERE LOWER(email) = :email", {"email": email})
    if existing:
        return jsonify({"error": "Email already registered"}), 409

    try:
        execute_dml(
            """
            INSERT INTO users (name, email, password_hash, phone, role)
            VALUES (:name, :email, :password_hash, :phone, :role)
            """,
            {
                "name": name,
                "email": email,
                "password_hash": hash_password(password),
                "phone": phone,
                "role": role,
            },
        )
    except Exception as exc:
        return jsonify({"error": f"Registration failed: {exc}"}), 500

    user = fetch_one(
        """
        SELECT user_id, name, email, role, phone
        FROM users WHERE LOWER(email) = :email
        """,
        {"email": email},
    )
    login_user(user)
    return jsonify({"message": "Registered", "user": current_user()}), 201


@auth_bp.route("/login", methods=["POST"])
def login():
    data = json_body()
    email = (data.get("email") or "").strip().lower()
    password = data.get("password") or ""

    if not email or not password:
        return jsonify({"error": "Email and password required"}), 400

    try:
        user = fetch_one(
            """
            SELECT user_id, name, email, role, phone, password_hash, is_active
            FROM users WHERE LOWER(email) = :email
            """,
            {"email": email},
        )
    except Exception as exc:
        return jsonify({"error": f"Database error: {exc}"}), 500

    if not user or not user.get("is_active"):
        return jsonify({"error": "Invalid email or password"}), 401
    if not verify_password(user["password_hash"], password):
        return jsonify({"error": "Invalid email or password"}), 401

    login_user(user)
    return jsonify({"message": "Logged in", "user": current_user()})


@auth_bp.route("/logout", methods=["POST"])
def logout():
    logout_user()
    return jsonify({"message": "Logged out"})


@auth_bp.route("/me", methods=["GET"])
def me():
    user = current_user()
    if not user:
        return jsonify({"user": None})
    return jsonify({"user": user})


@auth_bp.route("/demo-accounts", methods=["GET"])
def demo_accounts():
    """Helper for local testing — lists seed emails (password: password)."""
    return jsonify(
        {
            "password": "password",
            "accounts": [
                {"email": "admin@marketplace.kuet", "role": "admin"},
                {"email": "rahim.seller@kuet.ac.bd", "role": "seller"},
                {"email": "karim.seller@kuet.ac.bd", "role": "seller"},
                {"email": "sajin.buyer@kuet.ac.bd", "role": "buyer"},
                {"email": "nadia.buyer@kuet.ac.bd", "role": "buyer"},
                {"email": "tanvir.buyer@kuet.ac.bd", "role": "buyer"},
            ],
        }
    )
