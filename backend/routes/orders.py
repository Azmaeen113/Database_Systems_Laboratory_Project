"""Order routes — checkout / refund / status via Oracle PL/SQL package."""
import json
from flask import Blueprint, jsonify
from db.connection import fetch_all, fetch_one
from db.plsql import call_pkg, out_str, out_num
from auth_utils import login_required, role_required, current_user, json_body

orders_bp = Blueprint("orders", __name__, url_prefix="/api/orders")


@orders_bp.route("/checkout", methods=["POST"])
@login_required
@role_required("buyer")
def checkout():
    """Calls pkg_marketplace.do_checkout (SAVEPOINT / COMMIT / ROLLBACK)."""
    data = json_body()
    user = current_user()
    payment_method = (data.get("payment_method") or "bkash").strip()
    shipping_address = data.get("shipping_address") or {"city": "Khulna", "address": "KUET Campus"}
    coupon_code = (data.get("coupon_code") or "").strip().upper() or None

    if isinstance(shipping_address, dict):
        shipping_json = json.dumps(shipping_address)
    else:
        shipping_json = str(shipping_address)

    try:
        order_id, total, discount, status, message = call_pkg(
            "do_checkout",
            [
                user["user_id"],
                payment_method,
                shipping_json,
                coupon_code,
                out_num(),
                out_num(),
                out_num(),
                out_str(),
                out_str(),
            ],
        )
    except Exception as exc:
        return jsonify({"error": f"Checkout failed: {exc}"}), 400

    if status != "OK":
        return jsonify({"error": message or "Checkout failed", "via": "pkg_marketplace.do_checkout"}), 400

    return jsonify(
        {
            "message": message,
            "order_id": int(order_id),
            "total": float(total or 0),
            "discount": float(discount or 0),
            "status": "pending",
            "via": "pkg_marketplace.do_checkout",
        }
    ), 201


@orders_bp.route("/buyer", methods=["GET"])
@login_required
def my_orders():
    user = current_user()
    if user["role"] not in ("buyer", "admin"):
        return jsonify({"error": "Buyers only"}), 403
    try:
        orders = fetch_all(
            """
            SELECT order_id, total_amount, discount_amount, status,
                   payment_method, payment_status, ordered_at
            FROM orders
            WHERE buyer_id = :id
            ORDER BY ordered_at DESC
            """,
            {"id": user["user_id"]},
        )
        for order in orders:
            order["items"] = fetch_all(
                """
                SELECT oi.item_id, oi.product_id, oi.quantity, oi.unit_price, oi.subtotal,
                       p.name AS product_name
                FROM order_items oi
                JOIN products p ON oi.product_id = p.product_id
                WHERE oi.order_id = :oid
                """,
                {"oid": order["order_id"]},
            )
        return jsonify({"orders": orders})
    except Exception as exc:
        return jsonify({"error": str(exc)}), 500


@orders_bp.route("/buyer/<int:buyer_id>", methods=["GET"])
@login_required
def order_history(buyer_id):
    user = current_user()
    if user["role"] != "admin" and user["user_id"] != buyer_id:
        return jsonify({"error": "Forbidden"}), 403
    orders = fetch_all(
        """
        SELECT order_id, total_amount, discount_amount, status,
               payment_method, payment_status, ordered_at
        FROM orders WHERE buyer_id = :id ORDER BY ordered_at DESC
        """,
        {"id": buyer_id},
    )
    return jsonify({"buyer_id": buyer_id, "orders": orders})


@orders_bp.route("/<int:order_id>/status", methods=["POST"])
@login_required
@role_required("seller", "admin")
def update_status(order_id):
    data = json_body()
    status_new = (data.get("status") or "").lower()
    user = current_user()
    is_admin = 1 if user["role"] == "admin" else 0

    status, message = call_pkg(
        "update_order_status",
        [
            order_id,
            user["user_id"],
            is_admin,
            status_new,
            out_str(),
            out_str(),
        ],
    )
    if status != "OK":
        return jsonify({"error": message, "via": "pkg_marketplace.update_order_status"}), 400
    return jsonify(
        {
            "message": message,
            "order_id": order_id,
            "status": status_new,
            "via": "pkg_marketplace.update_order_status",
        }
    )


@orders_bp.route("/refund", methods=["POST"])
@login_required
@role_required("buyer")
def request_refund():
    data = json_body()
    user = current_user()
    item_id = int(data.get("order_item_id") or 0)
    reason = (data.get("reason") or "").strip()
    if not item_id or not reason:
        return jsonify({"error": "order_item_id and reason required"}), 400

    refund_id, status, message = call_pkg(
        "request_refund",
        [user["user_id"], item_id, reason, out_num(), out_str(), out_str()],
    )
    if status != "OK":
        code = 409 if "already" in (message or "").lower() else 400
        return jsonify({"error": message, "via": "pkg_marketplace.request_refund"}), code
    return jsonify(
        {
            "message": message,
            "refund_id": int(refund_id) if refund_id is not None else None,
            "via": "pkg_marketplace.request_refund",
        }
    ), 201
