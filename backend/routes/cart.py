"""Shopping cart routes — business logic in pkg_marketplace (PL/SQL)."""
from flask import Blueprint, jsonify
from db.connection import fetch_all
from db.plsql import call_pkg, out_str
from auth_utils import login_required, role_required, current_user, json_body

cart_bp = Blueprint("cart", __name__, url_prefix="/api/cart")


def _cart_rows(user_id):
    return fetch_all(
        """
        SELECT ci.cart_id, ci.product_id, ci.quantity, ci.added_at,
               p.name, p.price, p.stock_qty, p.discount_pct, p.images,
               s.shop_name,
               ROUND(p.price * (1 - NVL(p.discount_pct, 0) / 100), 2) AS unit_price
        FROM cart_items ci
        JOIN products p ON ci.product_id = p.product_id
        JOIN shops s ON p.shop_id = s.shop_id
        WHERE ci.user_id = :user_id
        ORDER BY ci.added_at DESC
        """,
        {"user_id": user_id},
    )


@cart_bp.route("/", methods=["GET"])
@login_required
def get_cart():
    user = current_user()
    try:
        items = _cart_rows(user["user_id"])
        total = sum(float(i["unit_price"]) * int(i["quantity"]) for i in items)
        return jsonify({"user_id": user["user_id"], "items": items, "total": total})
    except Exception as exc:
        return jsonify({"error": str(exc)}), 500


@cart_bp.route("/add", methods=["POST"])
@login_required
@role_required("buyer")
def add_to_cart():
    data = json_body()
    user = current_user()
    product_id = data.get("product_id")
    quantity = int(data.get("quantity") or 1)
    if not product_id:
        return jsonify({"error": "product_id required"}), 400

    status, message = call_pkg(
        "cart_add",
        [user["user_id"], int(product_id), quantity, out_str(), out_str()],
    )
    if status != "OK":
        return jsonify({"error": message}), 400
    items = _cart_rows(user["user_id"])
    return jsonify({"message": message, "items": items, "via": "pkg_marketplace.cart_add"}), 201


@cart_bp.route("/update", methods=["POST"])
@login_required
@role_required("buyer")
def update_cart():
    data = json_body()
    user = current_user()
    product_id = int(data.get("product_id") or 0)
    quantity = int(data.get("quantity") or 0)
    if not product_id:
        return jsonify({"error": "product_id required"}), 400

    status, message = call_pkg(
        "cart_update",
        [user["user_id"], product_id, quantity, out_str(), out_str()],
    )
    if status != "OK":
        return jsonify({"error": message}), 400
    items = _cart_rows(user["user_id"])
    total = sum(float(i["unit_price"]) * int(i["quantity"]) for i in items)
    return jsonify({"items": items, "total": total, "via": "pkg_marketplace.cart_update"})


@cart_bp.route("/remove", methods=["POST"])
@login_required
@role_required("buyer")
def remove_from_cart():
    data = json_body()
    user = current_user()
    product_id = int(data.get("product_id") or 0)
    status, message = call_pkg(
        "cart_remove",
        [user["user_id"], product_id, out_str(), out_str()],
    )
    if status != "OK":
        return jsonify({"error": message}), 400
    items = _cart_rows(user["user_id"])
    return jsonify({"message": message, "items": items, "via": "pkg_marketplace.cart_remove"})
