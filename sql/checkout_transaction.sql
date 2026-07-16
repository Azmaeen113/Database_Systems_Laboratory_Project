-- ============================================================
-- CSE 3110 | Checkout transaction — SAVEPOINT / COMMIT / ROLLBACK
-- ============================================================

DECLARE
    v_buyer_id      NUMBER := 4;
    v_product_id    NUMBER := 2;
    v_qty           NUMBER := 1;
    v_unit_price    NUMBER;
    v_subtotal      NUMBER;
    v_order_id      NUMBER;
    v_coupon_code   VARCHAR2(30) := 'TECH10';
    v_discount      NUMBER := 0;
    v_total         NUMBER;
BEGIN
    SAVEPOINT sp_checkout_start;

    SELECT price INTO v_unit_price
    FROM   products
    WHERE  product_id = v_product_id AND is_active = 1;

    v_subtotal := v_unit_price * v_qty;

    -- Apply coupon if valid
    BEGIN
        SELECT CASE
                 WHEN c.discount_type = 'percent'
                 THEN v_subtotal * c.discount_value / 100
                 ELSE c.discount_value
               END
        INTO   v_discount
        FROM   coupons c
        JOIN   products p ON c.shop_id = p.shop_id
        WHERE  c.code = v_coupon_code
          AND  p.product_id = v_product_id
          AND  c.expiry_date >= TRUNC(SYSDATE)
          AND  v_subtotal >= c.min_order_amount;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN v_discount := 0;
    END;

    v_total := v_subtotal - v_discount;

    INSERT INTO orders (buyer_id, total_amount, discount_amount, status,
                        payment_method, payment_status, shipping_address)
    VALUES (v_buyer_id, v_total, v_discount, 'pending',
            'bkash', 'paid', '{"city":"Khulna"}')
    RETURNING order_id INTO v_order_id;

    INSERT INTO order_items (order_id, product_id, quantity, unit_price, subtotal)
    VALUES (v_order_id, v_product_id, v_qty, v_unit_price, v_subtotal);

    DELETE FROM cart_items
    WHERE  user_id = v_buyer_id AND product_id = v_product_id;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Checkout OK. Order ID: ' || v_order_id);

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO sp_checkout_start;
        DBMS_OUTPUT.PUT_LINE('Checkout FAILED: ' || SQLERRM);
        RAISE;
END;
/
