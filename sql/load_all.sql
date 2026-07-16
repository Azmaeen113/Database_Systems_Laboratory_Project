-- Load full schema into marketplace user
-- Run from marketplace/sql:
--   sqlplus marketplace/marketplace@localhost/XE @load_all.sql

SET DEFINE OFF
SET ECHO ON

PROMPT === tables ===
@@tables.sql

PROMPT === data ===
@@data.sql

PROMPT === views ===
@@views.sql

PROMPT === triggers ===
@@triggers.sql

PROMPT === procedures ===
@@procedures.sql

PROMPT === materialized views ===
BEGIN
  EXECUTE IMMEDIATE 'DROP MATERIALIZED VIEW mv_shop_monthly_sales';
EXCEPTION
  WHEN OTHERS THEN NULL;
END;
/
CREATE MATERIALIZED VIEW mv_shop_monthly_sales
BUILD IMMEDIATE
REFRESH COMPLETE ON DEMAND
AS
SELECT s.shop_id,
       s.shop_name,
       TRUNC(o.ordered_at, 'MM') AS sales_month,
       COUNT(DISTINCT o.order_id) AS order_count,
       SUM(oi.subtotal)           AS monthly_revenue
FROM   shops s
JOIN   products p    ON s.shop_id = p.shop_id
JOIN   order_items oi ON p.product_id = oi.product_id
JOIN   orders o      ON oi.order_id = o.order_id
WHERE  o.status = 'delivered'
GROUP  BY s.shop_id, s.shop_name, TRUNC(o.ordered_at, 'MM');

PROMPT === package ===
@@pkg_marketplace.sql

PROMPT === verify ===
SELECT table_name FROM user_tables ORDER BY 1;
SELECT COUNT(*) AS user_count FROM users;
SELECT COUNT(*) AS product_count FROM products;
SELECT view_name FROM user_views;
SELECT object_name FROM user_objects WHERE object_type = 'PACKAGE';

PROMPT Done.
EXIT;
