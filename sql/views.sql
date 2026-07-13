
-- Run AFTER tables.sql + data.sql
-- ============================================================
-- Note: Oracle 11g cannot GROUP BY CLOB columns, so ratings use
-- scalar subqueries instead of JOIN + GROUP BY.

CREATE OR REPLACE VIEW vw_product_catalog AS
SELECT p.product_id,
       p.name,
       DBMS_LOB.SUBSTR(p.description, 4000, 1) AS description,
       p.price,
       p.stock_qty,
       p.discount_pct,
       DBMS_LOB.SUBSTR(p.images, 4000, 1) AS images,
       p.created_at,
       s.shop_id,
       s.shop_name,
       c.category_id,
       c.name AS category_name,
       NVL((SELECT ROUND(AVG(r.rating), 2)
            FROM reviews r
            WHERE r.product_id = p.product_id), 0) AS avg_rating,
       (SELECT COUNT(*)
        FROM reviews r
        WHERE r.product_id = p.product_id) AS review_count
FROM   products p
JOIN   shops s ON p.shop_id = s.shop_id
JOIN   categories c ON p.category_id = c.category_id
WHERE  p.is_active = 1;

CREATE OR REPLACE VIEW vw_seller_dashboard AS
SELECT s.shop_id, s.shop_name, u.name AS seller_name,
       COUNT(DISTINCT p.product_id) AS product_count,
       SUM(CASE WHEN p.stock_qty <= 10 THEN 1 ELSE 0 END) AS low_stock_count
FROM   shops s
JOIN   users u ON s.seller_id = u.user_id
LEFT JOIN products p ON s.shop_id = p.shop_id AND p.is_active = 1
GROUP  BY s.shop_id, s.shop_name, u.name;
