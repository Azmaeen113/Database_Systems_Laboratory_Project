"""Flask REST API entry point — Multi-Vendor E-Commerce Marketplace."""
from datetime import timedelta
from flask import Flask, send_from_directory
from routes.auth import auth_bp
from routes.products import products_bp
from routes.cart import cart_bp
from routes.orders import orders_bp
from routes.seller import seller_bp
from routes.admin import admin_bp
from routes.wishlist import wishlist_bp

app = Flask(__name__, static_folder="../frontend", static_url_path="")
app.config.from_object("config.Config")
app.permanent_session_lifetime = timedelta(days=7)

app.register_blueprint(auth_bp)
app.register_blueprint(products_bp)
app.register_blueprint(cart_bp)
app.register_blueprint(orders_bp)
app.register_blueprint(seller_bp)
app.register_blueprint(admin_bp)
app.register_blueprint(wishlist_bp)


@app.route("/")
def index():
    return send_from_directory(app.static_folder, "index.html")


@app.route("/admin")
@app.route("/admin.html")
def admin_page():
    return send_from_directory(app.static_folder, "admin.html")


@app.route("/seller")
@app.route("/seller.html")
def seller_page():
    return send_from_directory(app.static_folder, "seller.html")


@app.route("/api/health")
def health():
    db_ok = False
    db_note = None
    try:
        from db.connection import fetch_one

        row = fetch_one("SELECT COUNT(*) AS c FROM users")
        db_ok = True
        db_note = f"users={row['c']}"
    except Exception as exc:
        db_note = str(exc)
    return {
        "status": "ok",
        "project": "Multi-Vendor E-Commerce Marketplace",
        "database": "connected" if db_ok else "disconnected",
        "detail": db_note,
    }


if __name__ == "__main__":
    app.run(debug=True, host="0.0.0.0", port=5000)
