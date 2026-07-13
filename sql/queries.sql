-- ============================================================
-- CSE 3110 | Demo SQL queries: JOINs, aggregates, search, filter, sort
-- ============================================================

-- Q1: List all products with shop name and category
SELECT p.product_id, p.name, p.price, p.stock_qty,
       s.shop_name, c.name AS category_name
FROM   products p
JOIN   shops s      ON p.shop_id = s.shop_id
JOIN   categories c ON p.category_id = c.category_id
WHERE  p.is_active = 1
ORDER  BY p.created_at DESC;

-- Q2: Search products by name or description (LIKE)
SELECT product_id, name, price, stock_qty
FROM   products
WHERE  is_active = 1
  AND  (UPPER(name) LIKE UPPER('%laptop%')
        OR UPPER(description) LIKE UPPER('%laptop%'));

-- Q3: Filter by category and price range
SELECT p.name, p.price, c.name AS category
FROM   products p
JOIN   categories c ON p.category_id = c.category_id
WHERE  c.slug = 'electronics'
  AND  p.price BETWEEN 10000 AND 60000;

-- Q4: Average rating per product (with review count)
SELECT p.product_id, p.name,
       ROUND(AVG(r.rating), 2) AS avg_rating,
       COUNT(r.review_id)      AS review_count
FROM   products p
LEFT JOIN reviews r ON p.product_id = r.product_id
GROUP  BY p.product_id, p.name
ORDER  BY avg_rating DESC NULLS LAST;

-- Q5: Seller order summary (multi-table JOIN)
SELECT u.name AS seller_name, s.shop_name,
       COUNT(DISTINCT o.order_id) AS total_orders,
       SUM(oi.subtotal)           AS total_revenue
FROM   users u
JOIN   shops s       ON u.user_id = s.seller_id
JOIN   products p    ON s.shop_id = p.shop_id
JOIN   order_items oi ON p.product_id = oi.product_id
JOIN   orders o      ON oi.order_id = o.order_id
WHERE  o.status = 'delivered'
GROUP  BY u.name, s.shop_name;

-- Q6: Cart contents for a buyer
SELECT ci.cart_id, p.name, p.price, ci.quantity,
       (p.price * ci.quantity) AS line_total
FROM   cart_items ci
JOIN   products p ON ci.product_id = p.product_id
WHERE  ci.user_id = 4;

-- Q7: Low stock alert (stock <= 10)
SELECT p.product_id, p.name, p.stock_qty, s.shop_name
FROM   products p
JOIN   shops s ON p.shop_id = s.shop_id
WHERE  p.stock_qty <= 10
  AND  p.is_active = 1
ORDER  BY p.stock_qty ASC;

-- Q8: Top 5 best-selling products
SELECT * FROM (
    SELECT p.product_id, p.name, SUM(oi.quantity) AS units_sold
    FROM   products p
    JOIN   order_items oi ON p.product_id = oi.product_id
    JOIN   orders o ON oi.order_id = o.order_id
    WHERE  o.status IN ('delivered', 'shipped')
    GROUP  BY p.product_id, p.name
    ORDER  BY units_sold DESC
) WHERE ROWNUM <= 5;

-- Q9: Verify buyer can review (delivered order check)
SELECT p.product_id, p.name
FROM   products p
JOIN   order_items oi ON p.product_id = oi.product_id
JOIN   orders o ON oi.order_id = o.order_id
WHERE  o.buyer_id = 4
  AND  o.status = 'delivered'
  AND  p.product_id = 3;

-- Q10: Pending refund requests for admin
SELECT r.refund_id, u.name AS buyer_name, p.name AS product_name,
       r.reason, r.refund_amount, r.status
FROM   refunds r
JOIN   order_items oi ON r.order_item_id = oi.item_id
JOIN   products p ON oi.product_id = p.product_id
JOIN   users u ON r.buyer_id = u.user_id
WHERE  r.status = 'pending';
