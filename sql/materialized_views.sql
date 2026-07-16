-- ============================================================
-- CSE 3110 | Materialized View: MV_SHOP_MONTHLY_SALES
-- ============================================================

CREATE MATERIALIZED VIEW mv_shop_monthly_sales
BUILD IMMEDIATE
REFRESH ON COMMIT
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

-- Query the materialized view for seller dashboard
-- SELECT * FROM mv_shop_monthly_sales ORDER BY sales_month DESC;
