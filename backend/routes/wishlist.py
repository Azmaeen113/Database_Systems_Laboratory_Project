"""Wishlist routes — add/remove via pkg_marketplace."""
from flask import Blueprint, jsonify
from db.connection import fetch_all
from auth_utils import login_required, role_required, current_user, json_body
from db.plsql import call_pkg, out_str

wishlist_bp = Blueprint("wishlist", __name__, url_prefix="/api/wishlist")


def _wishlist_rows(user_id):
    return fetch_all(
        """
        SELECT w.wish_id, w.product_id, w.added_at,
               p.name, p.price, p.discount_pct, p.stock_qty, p.images,
               s.shop_name
        FROM wishlist w
        JOIN products p ON w.product_id = p.product_id
        JOIN shops s ON p.shop_id = s.shop_id
        WHERE w.user_id = :uid AND p.is_active = 1
        ORDER BY w.added_at DESC
        """,
        {"uid": user_id},
    )


@wishlist_bp.route("/", methods=["GET"])
@login_required
@role_required("buyer")
def list_wishlist():
    user = current_user()
    return jsonify({"items": _wishlist_rows(user["user_id"])})


@wishlist_bp.route("/add", methods=["POST"])
@login_required
@role_required("buyer")
def add_wishlist():
    data = json_body()
    user = current_user()
    product_id = int(data.get("product_id") or 0)
    if product_id < 1:
        return jsonify({"error": "product_id required"}), 400

    status, message = call_pkg(
        "wishlist_add",
        [user["user_id"], product_id, out_str(), out_str()],
    )
    if status != "OK":
        return jsonify({"error": message, "via": "pkg_marketplace.wishlist_add"}), 400
    return jsonify(
        {
            "message": message,
            "items": _wishlist_rows(user["user_id"]),
            "via": "pkg_marketplace.wishlist_add",
        }
    ), 201


@wishlist_bp.route("/remove", methods=["POST"])
@login_required
@role_required("buyer")
def remove_wishlist():
    data = json_body()
    user = current_user()
    product_id = int(data.get("product_id") or 0)
    if product_id < 1:
        return jsonify({"error": "product_id required"}), 400

    status, message = call_pkg(
        "wishlist_remove",
        [user["user_id"], product_id, out_str(), out_str()],
    )
    if status != "OK":
        return jsonify({"error": message, "via": "pkg_marketplace.wishlist_remove"}), 400
    return jsonify(
        {
            "message": message,
            "items": _wishlist_rows(user["user_id"]),
            "via": "pkg_marketplace.wishlist_remove",
        }
    )
