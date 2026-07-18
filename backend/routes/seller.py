"""Seller shop / product / analytics routes."""
import oracledb
from flask import Blueprint, jsonify, request
from db.connection import fetch_all, fetch_one, execute_dml, get_connection
from auth_utils import login_required, role_required, current_user, json_body

seller_bp = Blueprint("seller", __name__, url_prefix="/api/seller")


@seller_bp.route("/dashboard", methods=["GET"])
@login_required
@role_required("seller", "admin")
def dashboard():
    user = current_user()
    seller_id = user["user_id"] if user["role"] == "seller" else request.args.get("seller_id", type=int)
    if user["role"] == "admin" and not seller_id:
        shops = fetch_all("SELECT * FROM vw_seller_dashboard ORDER BY shop_name")
        return jsonify({"shops": shops})

    try:
        shops = fetch_all(
            """
            SELECT d.*
            FROM vw_seller_dashboard d
            JOIN shops s ON d.shop_id = s.shop_id
            WHERE s.seller_id = :sid
            ORDER BY d.shop_name
            """,
            {"sid": seller_id or user["user_id"]},
        )

        monthly = fetch_all(
            """
            SELECT m.shop_id, m.shop_name, m.sales_month, m.order_count, m.monthly_revenue
            FROM mv_shop_monthly_sales m
            JOIN shops s ON m.shop_id = s.shop_id
            WHERE s.seller_id = :sid
            ORDER BY m.sales_month DESC
            """,
            {"sid": seller_id or user["user_id"]},
        )

        # Refresh MV so new delivered orders appear (ON DEMAND)
        try:
            conn = get_connection()
            try:
                with conn.cursor() as cur:
                    cur.execute("BEGIN DBMS_MVIEW.REFRESH('MV_SHOP_MONTHLY_SALES'); END;")
                conn.commit()
            finally:
                conn.close()
            monthly = fetch_all(
                """
                SELECT m.shop_id, m.shop_name, m.sales_month, m.order_count, m.monthly_revenue
                FROM mv_shop_monthly_sales m
                JOIN shops s ON m.shop_id = s.shop_id
                WHERE s.seller_id = :sid
                ORDER BY m.sales_month DESC
                """,
                {"sid": seller_id or user["user_id"]},
            )
        except Exception:
            pass

        revenues = []
        for shop in shops:
            rev = _call_shop_revenue(shop["shop_id"])
            revenues.append({"shop_id": shop["shop_id"], "revenue": rev})

        products = fetch_all(
            """
            SELECT p.product_id, p.name, p.price, p.stock_qty, p.is_active,
                   p.images, s.shop_name
            FROM products p
            JOIN shops s ON p.shop_id = s.shop_id
            WHERE s.seller_id = :sid
            ORDER BY p.created_at DESC
            """,
            {"sid": seller_id or user["user_id"]},
        )

        low_stock = [p for p in products if int(p["stock_qty"] or 0) <= 10 and p.get("is_active")]

        orders = fetch_all(
            """
            SELECT DISTINCT o.order_id, o.total_amount, o.status, o.ordered_at,
                   u.name AS buyer_name
            FROM orders o
            JOIN order_items oi ON o.order_id = oi.order_id
            JOIN products p ON oi.product_id = p.product_id
            JOIN shops s ON p.shop_id = s.shop_id
            JOIN users u ON o.buyer_id = u.user_id
            WHERE s.seller_id = :sid
            ORDER BY o.ordered_at DESC
            """,
            {"sid": seller_id or user["user_id"]},
        )

        return jsonify(
            {
                "shops": shops,
                "monthly_sales": monthly,
                "revenues": revenues,
                "products": products,
                "low_stock": low_stock,
                "orders": orders,
            }
        )
    except Exception as exc:
        return jsonify({"error": str(exc)}), 500


def _call_shop_revenue(shop_id):
    """Call PL/SQL get_shop_revenue for delivered orders in a wide date range."""
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            rev = cur.var(oracledb.NUMBER)
            cur.execute(
                """
                BEGIN
                    get_shop_revenue(
                        :sid,
                        DATE '2020-01-01',
                        DATE '2030-12-31',
                        :rev
                    );
                END;
                """,
                {"sid": shop_id, "rev": rev},
            )
            val = rev.getvalue()
            return float(val if val is not None else 0)
    except Exception:
        return 0.0
    finally:
        conn.close()


@seller_bp.route("/shops", methods=["GET", "POST"])
@login_required
@role_required("seller")
def shops():
    user = current_user()
    if request.method == "GET":
        rows = fetch_all(
            """
            SELECT shop_id, shop_name, description, rating, created_at
            FROM shops WHERE seller_id = :sid ORDER BY shop_id
            """,
            {"sid": user["user_id"]},
        )
        return jsonify({"shops": rows})

    data = json_body()
    name = (data.get("shop_name") or "").strip()
    desc = (data.get("description") or "").strip()
    if not name:
        return jsonify({"error": "shop_name required"}), 400
    execute_dml(
        """
        INSERT INTO shops (seller_id, shop_name, description)
        VALUES (:sid, :name, :desc)
        """,
        {"sid": user["user_id"], "name": name, "desc": desc or None},
    )
    return jsonify({"message": "Shop created"}), 201


@seller_bp.route("/products", methods=["POST"])
@login_required
@role_required("seller")
def add_product():
    data = json_body()
    user = current_user()
    from db.plsql import call_pkg, out_str, out_num

    images = (data.get("images") or '["/images/products/notebook.png"]').strip()
    product_id, status, message = call_pkg(
        "add_product",
        [
            user["user_id"],
            int(data.get("shop_id") or 0),
            int(data.get("category_id") or 0),
            (data.get("name") or "").strip(),
            (data.get("description") or "").strip() or None,
            float(data.get("price") or 0),
            int(data.get("stock_qty") or 0),
            float(data.get("discount_pct") or 0),
            images,
            out_num(),
            out_str(),
            out_str(),
        ],
    )
    if status != "OK":
        return jsonify({"error": message, "via": "pkg_marketplace.add_product"}), 400
    return jsonify(
        {
            "message": message,
            "product_id": int(product_id) if product_id is not None else None,
            "via": "pkg_marketplace.add_product",
        }
    ), 201


@seller_bp.route("/products/<int:product_id>", methods=["POST"])
@login_required
@role_required("seller")
def update_product(product_id):
    data = json_body()
    user = current_user()
    from db.plsql import call_pkg, out_str

    if "stock_qty" in data:
        status, message = call_pkg(
            "update_product_stock",
            [
                user["user_id"],
                product_id,
                int(data["stock_qty"]),
                out_str(),
                out_str(),
            ],
        )
        if status != "OK":
            return jsonify({"error": message, "via": "pkg_marketplace.update_product_stock"}), 400
        return jsonify({"message": message, "via": "pkg_marketplace.update_product_stock"})

    return jsonify({"error": "Only stock_qty updates via PL/SQL in this build"}), 400


@seller_bp.route("/coupons", methods=["GET", "POST"])
@login_required
@role_required("seller")
def coupons():
    user = current_user()
    if request.method == "GET":
        rows = fetch_all(
            """
            SELECT c.coupon_id, c.shop_id, s.shop_name, c.code,
                   c.discount_type, c.discount_value, c.min_order_amount,
                   c.expiry_date
            FROM coupons c
            JOIN shops s ON c.shop_id = s.shop_id
            WHERE s.seller_id = :sid
            ORDER BY c.expiry_date DESC, c.coupon_id DESC
            """,
            {"sid": user["user_id"]},
        )
        return jsonify({"coupons": rows})

    data = json_body()
    from db.plsql import call_pkg, out_str, out_num
    from datetime import datetime

    expiry_raw = (data.get("expiry_date") or "").strip()
    try:
        expiry = datetime.strptime(expiry_raw[:10], "%Y-%m-%d").date()
    except ValueError:
        return jsonify({"error": "expiry_date required as YYYY-MM-DD"}), 400

    coupon_id, status, message = call_pkg(
        "create_coupon",
        [
            user["user_id"],
            int(data.get("shop_id") or 0),
            (data.get("code") or "").strip(),
            (data.get("discount_type") or "").strip(),
            float(data.get("discount_value") or 0),
            float(data.get("min_order_amount") or 0),
            expiry,
            out_num(),
            out_str(),
            out_str(),
        ],
    )
    if status != "OK":
        return jsonify({"error": message, "via": "pkg_marketplace.create_coupon"}), 400
    return jsonify(
        {
            "message": message,
            "coupon_id": int(coupon_id) if coupon_id is not None else None,
            "via": "pkg_marketplace.create_coupon",
        }
    ), 201

