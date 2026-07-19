"""Product catalog routes — search, filter, detail, reviews, categories."""
from flask import Blueprint, jsonify, request
from db.connection import fetch_all, fetch_one, execute_dml
from auth_utils import login_required, role_required, current_user, json_body

products_bp = Blueprint("products", __name__, url_prefix="/api/products")


@products_bp.route("/", methods=["GET"])
def list_products():
    search = (request.args.get("q") or "").strip()
    category = (request.args.get("category") or "").strip()
    min_price = request.args.get("min_price")
    max_price = request.args.get("max_price")
    sort = request.args.get("sort", "newest")

    query = """
        SELECT product_id, name, description, price, stock_qty, discount_pct,
               images, shop_id, shop_name, category_id, category_name,
               avg_rating, review_count, created_at
        FROM vw_product_catalog
        WHERE 1=1
    """
    params = {}

    if search:
        # Separate binds — safer across Oracle/oracledb versions
        query += """
          AND (
                UPPER(name) LIKE :s1
             OR UPPER(NVL(description, ' ')) LIKE :s2
             OR UPPER(shop_name) LIKE :s3
             OR UPPER(category_name) LIKE :s4
          )
        """
        like = f"%{search.upper()}%"
        params.update({"s1": like, "s2": like, "s3": like, "s4": like})

    if category:
        query += """
          AND (
                UPPER(category_name) = UPPER(:cat_name)
             OR TO_CHAR(category_id) = :cat_id
          )
        """
        params["cat_name"] = category
        params["cat_id"] = category

    if min_price not in (None, ""):
        try:
            query += " AND price >= :min_price"
            params["min_price"] = float(min_price)
        except ValueError:
            return jsonify({"error": "min_price must be a number"}), 400

    if max_price not in (None, ""):
        try:
            query += " AND price <= :max_price"
            params["max_price"] = float(max_price)
        except ValueError:
            return jsonify({"error": "max_price must be a number"}), 400

    sort_map = {
        "price_asc": "price ASC, name ASC",
        "price_desc": "price DESC, name ASC",
        "rating": "avg_rating DESC, name ASC",
        "newest": "created_at DESC, product_id DESC",
    }
    query += " ORDER BY " + sort_map.get(sort, "created_at DESC, product_id DESC")

    try:
        rows = fetch_all(query, params)
        return jsonify({"products": rows, "count": len(rows)})
    except Exception as exc:
        return jsonify({"products": [], "error": str(exc), "status": "db_error"}), 500


@products_bp.route("/categories", methods=["GET"])
def list_categories():
    try:
        rows = fetch_all(
            """
            SELECT category_id, parent_id, name, slug
            FROM categories
            ORDER BY name
            """
        )
        return jsonify({"categories": rows})
    except Exception as exc:
        return jsonify({"categories": [], "error": str(exc)}), 500


@products_bp.route("/<int:product_id>", methods=["GET"])
def product_detail(product_id):
    try:
        product = fetch_one(
            "SELECT * FROM vw_product_catalog WHERE product_id = :id",
            {"id": product_id},
        )
        if not product:
            return jsonify({"error": "Product not found"}), 404
        reviews = fetch_all(
            """
            SELECT r.review_id, r.rating, r.review_comment, r.reviewed_at,
                   u.name AS buyer_name
            FROM reviews r
            JOIN users u ON r.buyer_id = u.user_id
            WHERE r.product_id = :id
            ORDER BY r.reviewed_at DESC
            """,
            {"id": product_id},
        )
        product["reviews"] = reviews
        return jsonify(product)
    except Exception as exc:
        return jsonify({"error": str(exc)}), 500


@products_bp.route("/<int:product_id>/reviews", methods=["POST"])
@login_required
@role_required("buyer")
def add_review(product_id):
    data = json_body()
    rating = int(data.get("rating") or 0)
    comment = (data.get("comment") or "").strip()
    user = current_user()

    if rating < 1 or rating > 5:
        return jsonify({"error": "Rating must be 1–5"}), 400

    verified = fetch_one(
        """
        SELECT oi.item_id
        FROM order_items oi
        JOIN orders o ON oi.order_id = o.order_id
        WHERE o.buyer_id = :buyer_id
          AND oi.product_id = :product_id
          AND o.status = 'delivered'
          AND ROWNUM = 1
        """,
        {"buyer_id": user["user_id"], "product_id": product_id},
    )
    if not verified:
        return jsonify({"error": "Only buyers with a delivered order can review"}), 403

    existing = fetch_one(
        "SELECT review_id FROM reviews WHERE product_id = :p AND buyer_id = :b",
        {"p": product_id, "b": user["user_id"]},
    )
    if existing:
        return jsonify({"error": "You already reviewed this product"}), 409

    try:
        execute_dml(
            """
            INSERT INTO reviews (product_id, buyer_id, rating, review_comment)
            VALUES (:p, :b, :rating, :comment)
            """,
            {
                "p": product_id,
                "b": user["user_id"],
                "rating": rating,
                "comment": comment or None,
            },
        )
        return jsonify({"message": "Review added"}), 201
    except Exception as exc:
        return jsonify({"error": str(exc)}), 500
