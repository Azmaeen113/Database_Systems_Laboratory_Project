-- ============================================================
-- CSE 3110 | Stored Procedure: get_shop_revenue
-- ============================================================

CREATE OR REPLACE PROCEDURE get_shop_revenue (
    p_shop_id   IN  NUMBER,
    p_start_dt  IN  DATE,
    p_end_dt    IN  DATE,
    p_revenue   OUT NUMBER
) AS
BEGIN
    SELECT NVL(SUM(oi.subtotal), 0)
    INTO   p_revenue
    FROM   order_items oi
    JOIN   products p  ON oi.product_id = p.product_id
    JOIN   orders o    ON oi.order_id = o.order_id
    WHERE  p.shop_id = p_shop_id
      AND  o.status = 'delivered'
      AND  TRUNC(o.ordered_at) BETWEEN p_start_dt AND p_end_dt;
END get_shop_revenue;
/

-- Demo call:
-- DECLARE v_rev NUMBER;
-- BEGIN get_shop_revenue(1, DATE '2026-01-01', DATE '2026-12-31', v_rev);
--       DBMS_OUTPUT.PUT_LINE('Revenue: ' || v_rev); END;
-- /
