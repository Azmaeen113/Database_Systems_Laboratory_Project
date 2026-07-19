"""Admin control panel — users, refunds, overview stats."""
from flask import Blueprint, jsonify
from db.connection import fetch_all, fetch_one
from auth_utils import login_required, role_required, current_user, json_body

admin_bp = Blueprint("admin", __name__, url_prefix="/api/admin")


@admin_bp.route("/overview", methods=["GET"])
@login_required
@role_required("admin")
def overview():
    try:
        stats = {
            "users": fetch_one("SELECT COUNT(*) AS c FROM users")["c"],
            "buyers": fetch_one("SELECT COUNT(*) AS c FROM users WHERE role = 'buyer'")["c"],
            "sellers": fetch_one("SELECT COUNT(*) AS c FROM users WHERE role = 'seller'")["c"],
            "shops": fetch_one("SELECT COUNT(*) AS c FROM shops")["c"],
            "products": fetch_one("SELECT COUNT(*) AS c FROM products")["c"],
            "orders": fetch_one("SELECT COUNT(*) AS c FROM orders")["c"],
            "pending_refunds": fetch_one(
                "SELECT COUNT(*) AS c FROM refunds WHERE status = 'pending'"
            )["c"],
            "revenue": fetch_one(
                """
                SELECT NVL(SUM(total_amount), 0) AS c
                FROM orders WHERE status = 'delivered'
                """
            )["c"],
        }
        recent_orders = fetch_all(
            """
            SELECT o.order_id, o.total_amount, o.status, o.ordered_at, u.name AS buyer_name
            FROM orders o
            JOIN users u ON o.buyer_id = u.user_id
            ORDER BY o.ordered_at DESC
            FETCH FIRST 10 ROWS ONLY
            """
        )
        return jsonify({"stats": stats, "recent_orders": recent_orders})
    except Exception as exc:
        # FETCH FIRST is 12c+; fall back for XE 11g
        try:
            stats = {
                "users": fetch_one("SELECT COUNT(*) AS c FROM users")["c"],
                "buyers": fetch_one("SELECT COUNT(*) AS c FROM users WHERE role = 'buyer'")["c"],
                "sellers": fetch_one("SELECT COUNT(*) AS c FROM users WHERE role = 'seller'")["c"],
                "shops": fetch_one("SELECT COUNT(*) AS c FROM shops")["c"],
                "products": fetch_one("SELECT COUNT(*) AS c FROM products")["c"],
                "orders": fetch_one("SELECT COUNT(*) AS c FROM orders")["c"],
                "pending_refunds": fetch_one(
                    "SELECT COUNT(*) AS c FROM refunds WHERE status = 'pending'"
                )["c"],
                "revenue": fetch_one(
                    """
                    SELECT NVL(SUM(total_amount), 0) AS c
                    FROM orders WHERE status = 'delivered'
                    """
                )["c"],
            }
            recent_orders = fetch_all(
                """
                SELECT * FROM (
                    SELECT o.order_id, o.total_amount, o.status, o.ordered_at,
                           u.name AS buyer_name
                    FROM orders o
                    JOIN users u ON o.buyer_id = u.user_id
                    ORDER BY o.ordered_at DESC
                ) WHERE ROWNUM <= 10
                """
            )
            return jsonify({"stats": stats, "recent_orders": recent_orders})
        except Exception as exc2:
            return jsonify({"error": str(exc2)}), 500


@admin_bp.route("/users", methods=["GET"])
@login_required
@role_required("admin")
def list_users():
    rows = fetch_all(
        """
        SELECT user_id, name, email, phone, role, is_active, created_at
        FROM users
        ORDER BY user_id
        """
    )
    return jsonify({"users": rows})


@admin_bp.route("/users/<int:user_id>/toggle", methods=["POST"])
@login_required
@role_required("admin")
def toggle_user(user_id):
    me = current_user()
    from db.plsql import call_pkg, out_str, out_num

    is_active, status, message = call_pkg(
        "toggle_user_active",
        [me["user_id"], user_id, out_num(), out_str(), out_str()],
    )
    if status != "OK":
        return jsonify({"error": message, "via": "pkg_marketplace.toggle_user_active"}), 400
    return jsonify(
        {
            "message": message,
            "is_active": int(is_active) if is_active is not None else None,
            "via": "pkg_marketplace.toggle_user_active",
        }
    )


@admin_bp.route("/refunds", methods=["GET"])
@login_required
@role_required("admin")
def list_refunds():
    rows = fetch_all(
        """
        SELECT r.refund_id, r.order_item_id, r.buyer_id, r.reason, r.status,
               r.refund_amount, r.requested_at,
               u.name AS buyer_name,
               p.name AS product_name,
               oi.order_id
        FROM refunds r
        JOIN users u ON r.buyer_id = u.user_id
        JOIN order_items oi ON r.order_item_id = oi.item_id
        JOIN products p ON oi.product_id = p.product_id
        ORDER BY
          CASE r.status WHEN 'pending' THEN 0 ELSE 1 END,
          r.requested_at DESC
        """
    )
    return jsonify({"refunds": rows})


@admin_bp.route("/refunds/<int:refund_id>", methods=["POST"])
@login_required
@role_required("admin")
def decide_refund(refund_id):
    """Calls pkg_marketplace.decide_refund (stock restock + inventory_log)."""
    data = json_body()
    decision = (data.get("status") or "").lower()
    from db.plsql import call_pkg, out_str

    status, message = call_pkg(
        "decide_refund",
        [refund_id, decision, out_str(), out_str()],
    )
    if status != "OK":
        return jsonify({"error": message, "via": "pkg_marketplace.decide_refund"}), 400
    return jsonify(
        {
            "message": message,
            "refund_id": refund_id,
            "via": "pkg_marketplace.decide_refund",
        }
    )
