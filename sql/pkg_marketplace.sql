-- ============================================================
-- CSE 3110 | Oracle 11g PL/SQL package — marketplace business logic
-- Run as marketplace user AFTER tables/views/triggers/procedures
-- ============================================================
-- Flask only calls these procedures — logic lives in Oracle.

CREATE OR REPLACE PACKAGE pkg_marketplace AS

    PROCEDURE register_user (
        p_name          IN  VARCHAR2,
        p_email         IN  VARCHAR2,
        p_password_hash IN  VARCHAR2,
        p_phone         IN  VARCHAR2,
        p_role          IN  VARCHAR2,
        p_user_id       OUT NUMBER,
        p_status        OUT VARCHAR2,
        p_message       OUT VARCHAR2
    );

    PROCEDURE cart_add (
        p_user_id    IN  NUMBER,
        p_product_id IN  NUMBER,
        p_quantity   IN  NUMBER,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    );

    PROCEDURE cart_update (
        p_user_id    IN  NUMBER,
        p_product_id IN  NUMBER,
        p_quantity   IN  NUMBER,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    );

    PROCEDURE cart_remove (
        p_user_id    IN  NUMBER,
        p_product_id IN  NUMBER,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    );

    -- Full-cart checkout with SAVEPOINT / COMMIT / ROLLBACK
    -- Stock deduction via trg_deduct_stock on order_items INSERT
    PROCEDURE do_checkout (
        p_buyer_id         IN  NUMBER,
        p_payment_method   IN  VARCHAR2,
        p_shipping_address IN  VARCHAR2,
        p_coupon_code      IN  VARCHAR2,
        p_order_id         OUT NUMBER,
        p_total            OUT NUMBER,
        p_discount         OUT NUMBER,
        p_status           OUT VARCHAR2,
        p_message          OUT VARCHAR2
    );

    PROCEDURE request_refund (
        p_buyer_id      IN  NUMBER,
        p_order_item_id IN  NUMBER,
        p_reason        IN  VARCHAR2,
        p_refund_id     OUT NUMBER,
        p_status        OUT VARCHAR2,
        p_message       OUT VARCHAR2
    );

    -- Admin: approve / reject; approved restores stock + inventory_log
    PROCEDURE decide_refund (
        p_refund_id IN  NUMBER,
        p_decision  IN  VARCHAR2,  -- approved | rejected
        p_status    OUT VARCHAR2,
        p_message   OUT VARCHAR2
    );

    PROCEDURE update_order_status (
        p_order_id  IN  NUMBER,
        p_seller_id IN  NUMBER,    -- NULL for admin
        p_is_admin  IN  NUMBER,    -- 1 = admin
        p_new_status IN VARCHAR2,
        p_status    OUT VARCHAR2,
        p_message   OUT VARCHAR2
    );

    PROCEDURE add_product (
        p_seller_id    IN  NUMBER,
        p_shop_id      IN  NUMBER,
        p_category_id  IN  NUMBER,
        p_name         IN  VARCHAR2,
        p_description  IN  VARCHAR2,
        p_price        IN  NUMBER,
        p_stock_qty    IN  NUMBER,
        p_discount_pct IN  NUMBER,
        p_images       IN  VARCHAR2,
        p_product_id   OUT NUMBER,
        p_status       OUT VARCHAR2,
        p_message      OUT VARCHAR2
    );

    PROCEDURE update_product_stock (
        p_seller_id  IN  NUMBER,
        p_product_id IN  NUMBER,
        p_stock_qty  IN  NUMBER,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    );

    PROCEDURE toggle_user_active (
        p_admin_id IN  NUMBER,
        p_user_id  IN  NUMBER,
        p_is_active OUT NUMBER,
        p_status   OUT VARCHAR2,
        p_message  OUT VARCHAR2
    );

    PROCEDURE wishlist_add (
        p_user_id    IN  NUMBER,
        p_product_id IN  NUMBER,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    );

    PROCEDURE wishlist_remove (
        p_user_id    IN  NUMBER,
        p_product_id IN  NUMBER,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    );

    PROCEDURE create_coupon (
        p_seller_id        IN  NUMBER,
        p_shop_id          IN  NUMBER,
        p_code             IN  VARCHAR2,
        p_discount_type    IN  VARCHAR2,
        p_discount_value   IN  NUMBER,
        p_min_order_amount IN  NUMBER,
        p_expiry_date      IN  DATE,
        p_coupon_id        OUT NUMBER,
        p_status           OUT VARCHAR2,
        p_message          OUT VARCHAR2
    );

END pkg_marketplace;
/

CREATE OR REPLACE PACKAGE BODY pkg_marketplace AS

    PROCEDURE register_user (
        p_name          IN  VARCHAR2,
        p_email         IN  VARCHAR2,
        p_password_hash IN  VARCHAR2,
        p_phone         IN  VARCHAR2,
        p_role          IN  VARCHAR2,
        p_user_id       OUT NUMBER,
        p_status        OUT VARCHAR2,
        p_message       OUT VARCHAR2
    ) IS
        v_cnt NUMBER;
    BEGIN
        IF p_role NOT IN ('buyer', 'seller') THEN
            p_status := 'ERR';
            p_message := 'Role must be buyer or seller';
            RETURN;
        END IF;

        SELECT COUNT(*) INTO v_cnt
        FROM   users
        WHERE  LOWER(email) = LOWER(p_email);

        IF v_cnt > 0 THEN
            p_status := 'ERR';
            p_message := 'Email already registered';
            RETURN;
        END IF;

        INSERT INTO users (name, email, password_hash, phone, role)
        VALUES (p_name, LOWER(p_email), p_password_hash, p_phone, p_role)
        RETURNING user_id INTO p_user_id;

        COMMIT;
        p_status := 'OK';
        p_message := 'Registered';
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END register_user;

    PROCEDURE cart_add (
        p_user_id    IN  NUMBER,
        p_product_id IN  NUMBER,
        p_quantity   IN  NUMBER,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    ) IS
        v_stock   NUMBER;
        v_active  NUMBER;
        v_cart_id NUMBER;
        v_qty     NUMBER;
    BEGIN
        IF p_quantity IS NULL OR p_quantity < 1 THEN
            p_status := 'ERR';
            p_message := 'quantity >= 1 required';
            RETURN;
        END IF;

        SELECT stock_qty, is_active
        INTO   v_stock, v_active
        FROM   products
        WHERE  product_id = p_product_id;

        IF v_active <> 1 THEN
            p_status := 'ERR';
            p_message := 'Product not found';
            RETURN;
        END IF;

        BEGIN
            SELECT cart_id, quantity
            INTO   v_cart_id, v_qty
            FROM   cart_items
            WHERE  user_id = p_user_id AND product_id = p_product_id;

            IF v_qty + p_quantity > v_stock THEN
                p_status := 'ERR';
                p_message := 'Insufficient stock';
                RETURN;
            END IF;

            UPDATE cart_items
            SET    quantity = v_qty + p_quantity
            WHERE  cart_id = v_cart_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                IF p_quantity > v_stock THEN
                    p_status := 'ERR';
                    p_message := 'Insufficient stock';
                    RETURN;
                END IF;
                INSERT INTO cart_items (user_id, product_id, quantity)
                VALUES (p_user_id, p_product_id, p_quantity);
        END;

        COMMIT;
        p_status := 'OK';
        p_message := 'Added to cart';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_status := 'ERR';
            p_message := 'Product not found';
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END cart_add;

    PROCEDURE cart_update (
        p_user_id    IN  NUMBER,
        p_product_id IN  NUMBER,
        p_quantity   IN  NUMBER,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    ) IS
    BEGIN
        IF p_quantity IS NULL OR p_quantity <= 0 THEN
            DELETE FROM cart_items
            WHERE  user_id = p_user_id AND product_id = p_product_id;
        ELSE
            UPDATE cart_items
            SET    quantity = p_quantity
            WHERE  user_id = p_user_id AND product_id = p_product_id;
        END IF;
        COMMIT;
        p_status := 'OK';
        p_message := 'Cart updated';
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END cart_update;

    PROCEDURE cart_remove (
        p_user_id    IN  NUMBER,
        p_product_id IN  NUMBER,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    ) IS
    BEGIN
        DELETE FROM cart_items
        WHERE  user_id = p_user_id AND product_id = p_product_id;
        COMMIT;
        p_status := 'OK';
        p_message := 'Removed';
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END cart_remove;

    PROCEDURE do_checkout (
        p_buyer_id         IN  NUMBER,
        p_payment_method   IN  VARCHAR2,
        p_shipping_address IN  VARCHAR2,
        p_coupon_code      IN  VARCHAR2,
        p_order_id         OUT NUMBER,
        p_total            OUT NUMBER,
        p_discount         OUT NUMBER,
        p_status           OUT VARCHAR2,
        p_message          OUT VARCHAR2
    ) IS
        v_subtotal   NUMBER := 0;
        v_discount   NUMBER := 0;
        v_total      NUMBER;
        v_coupon_id  NUMBER := NULL;
        v_dtype      VARCHAR2(10);
        v_dval       NUMBER;
        v_min_amt    NUMBER;
        v_c_shop     NUMBER;
        v_item_count NUMBER := 0;
        v_shop_match NUMBER;

        CURSOR c_cart IS
            SELECT ci.product_id,
                   ci.quantity,
                   p.price,
                   NVL(p.discount_pct, 0) AS discount_pct,
                   p.shop_id,
                   p.stock_qty
            FROM   cart_items ci
            JOIN   products p ON ci.product_id = p.product_id
            WHERE  ci.user_id = p_buyer_id
              AND  p.is_active = 1;
    BEGIN
        SAVEPOINT sp_checkout_start;

        FOR rec IN c_cart LOOP
            v_item_count := v_item_count + 1;
            IF rec.stock_qty < rec.quantity THEN
                RAISE_APPLICATION_ERROR(-20010,
                    'Insufficient stock for product ID ' || rec.product_id);
            END IF;
            v_subtotal := v_subtotal
                + ROUND(rec.price * (1 - rec.discount_pct / 100) * rec.quantity, 2);
        END LOOP;

        IF v_item_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20011, 'Cart is empty');
        END IF;

        IF p_coupon_code IS NOT NULL AND LENGTH(TRIM(p_coupon_code)) > 0 THEN
            BEGIN
                SELECT c.coupon_id, c.discount_type, c.discount_value,
                       c.min_order_amount, c.shop_id
                INTO   v_coupon_id, v_dtype, v_dval, v_min_amt, v_c_shop
                FROM   coupons c
                WHERE  UPPER(c.code) = UPPER(TRIM(p_coupon_code))
                  AND  c.expiry_date >= TRUNC(SYSDATE);

                SELECT COUNT(*)
                INTO   v_shop_match
                FROM   cart_items ci
                JOIN   products p ON ci.product_id = p.product_id
                WHERE  ci.user_id = p_buyer_id
                  AND  p.shop_id = v_c_shop;

                IF v_shop_match > 0 AND v_subtotal >= NVL(v_min_amt, 0) THEN
                    IF v_dtype = 'percent' THEN
                        v_discount := ROUND(v_subtotal * v_dval / 100, 2);
                    ELSE
                        v_discount := v_dval;
                    END IF;
                ELSE
                    v_coupon_id := NULL;
                    v_discount := 0;
                END IF;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_coupon_id := NULL;
                    v_discount := 0;
            END;
        END IF;

        v_total := GREATEST(ROUND(v_subtotal - v_discount, 2), 0);

        INSERT INTO orders (
            buyer_id, coupon_id, total_amount, discount_amount,
            status, payment_method, payment_status, shipping_address
        ) VALUES (
            p_buyer_id, v_coupon_id, v_total, v_discount,
            'pending', NVL(p_payment_method, 'bkash'), 'paid',
            NVL(p_shipping_address, '{"city":"Khulna"}')
        ) RETURNING order_id INTO p_order_id;

        FOR rec IN c_cart LOOP
            INSERT INTO order_items (
                order_id, product_id, quantity, unit_price, subtotal
            ) VALUES (
                p_order_id,
                rec.product_id,
                rec.quantity,
                ROUND(rec.price * (1 - rec.discount_pct / 100), 2),
                ROUND(rec.price * (1 - rec.discount_pct / 100) * rec.quantity, 2)
            );
        END LOOP;

        DELETE FROM cart_items WHERE user_id = p_buyer_id;

        COMMIT;
        p_total := v_total;
        p_discount := v_discount;
        p_status := 'OK';
        p_message := 'Checkout OK';

    EXCEPTION
        WHEN OTHERS THEN
            BEGIN
                ROLLBACK TO SAVEPOINT sp_checkout_start;
            EXCEPTION
                WHEN OTHERS THEN ROLLBACK;
            END;
            p_order_id := NULL;
            p_total := NULL;
            p_discount := NULL;
            p_status := 'ERR';
            p_message := SQLERRM;
    END do_checkout;

    PROCEDURE request_refund (
        p_buyer_id      IN  NUMBER,
        p_order_item_id IN  NUMBER,
        p_reason        IN  VARCHAR2,
        p_refund_id     OUT NUMBER,
        p_status        OUT VARCHAR2,
        p_message       OUT VARCHAR2
    ) IS
        v_buyer   NUMBER;
        v_ostatus VARCHAR2(20);
        v_sub     NUMBER;
        v_cnt     NUMBER;
    BEGIN
        SELECT o.buyer_id, o.status, oi.subtotal
        INTO   v_buyer, v_ostatus, v_sub
        FROM   order_items oi
        JOIN   orders o ON oi.order_id = o.order_id
        WHERE  oi.item_id = p_order_item_id;

        IF v_buyer <> p_buyer_id THEN
            p_status := 'ERR';
            p_message := 'Order item not found';
            RETURN;
        END IF;

        IF v_ostatus <> 'delivered' THEN
            p_status := 'ERR';
            p_message := 'Refunds only for delivered orders';
            RETURN;
        END IF;

        SELECT COUNT(*) INTO v_cnt
        FROM   refunds WHERE order_item_id = p_order_item_id;

        IF v_cnt > 0 THEN
            p_status := 'ERR';
            p_message := 'Refund already requested';
            RETURN;
        END IF;

        INSERT INTO refunds (order_item_id, buyer_id, reason, refund_amount, status)
        VALUES (p_order_item_id, p_buyer_id, p_reason, v_sub, 'pending')
        RETURNING refund_id INTO p_refund_id;

        COMMIT;
        p_status := 'OK';
        p_message := 'Refund requested';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_status := 'ERR';
            p_message := 'Order item not found';
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END request_refund;

    PROCEDURE decide_refund (
        p_refund_id IN  NUMBER,
        p_decision  IN  VARCHAR2,
        p_status    OUT VARCHAR2,
        p_message   OUT VARCHAR2
    ) IS
        v_status VARCHAR2(20);
        v_pid    NUMBER;
        v_qty    NUMBER;
    BEGIN
        IF LOWER(p_decision) NOT IN ('approved', 'rejected') THEN
            p_status := 'ERR';
            p_message := 'status must be approved or rejected';
            RETURN;
        END IF;

        SELECT r.status, oi.product_id, oi.quantity
        INTO   v_status, v_pid, v_qty
        FROM   refunds r
        JOIN   order_items oi ON r.order_item_id = oi.item_id
        WHERE  r.refund_id = p_refund_id
        FOR UPDATE OF r.status;

        IF v_status <> 'pending' THEN
            p_status := 'ERR';
            p_message := 'Refund already decided';
            RETURN;
        END IF;

        UPDATE refunds
        SET    status = LOWER(p_decision)
        WHERE  refund_id = p_refund_id;

        IF LOWER(p_decision) = 'approved' THEN
            UPDATE products
            SET    stock_qty = stock_qty + v_qty
            WHERE  product_id = v_pid;

            INSERT INTO inventory_log (product_id, change_qty, change_type, notes)
            VALUES (v_pid, v_qty, 'restock',
                    'Refund #' || p_refund_id || ' approved');
        END IF;

        COMMIT;
        p_status := 'OK';
        p_message := 'Refund ' || LOWER(p_decision);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_status := 'ERR';
            p_message := 'Refund not found';
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END decide_refund;

    PROCEDURE update_order_status (
        p_order_id   IN  NUMBER,
        p_seller_id  IN  NUMBER,
        p_is_admin   IN  NUMBER,
        p_new_status IN  VARCHAR2,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    ) IS
        v_cnt NUMBER;
    BEGIN
        IF LOWER(p_new_status) NOT IN
           ('pending', 'processing', 'shipped', 'delivered', 'cancelled') THEN
            p_status := 'ERR';
            p_message := 'Invalid status';
            RETURN;
        END IF;

        IF NVL(p_is_admin, 0) <> 1 THEN
            SELECT COUNT(*)
            INTO   v_cnt
            FROM   orders o
            JOIN   order_items oi ON o.order_id = oi.order_id
            JOIN   products p ON oi.product_id = p.product_id
            JOIN   shops s ON p.shop_id = s.shop_id
            WHERE  o.order_id = p_order_id
              AND  s.seller_id = p_seller_id
              AND  ROWNUM = 1;

            IF v_cnt = 0 THEN
                p_status := 'ERR';
                p_message := 'Order not in your shops';
                RETURN;
            END IF;
        END IF;

        UPDATE orders
        SET    status = LOWER(p_new_status)
        WHERE  order_id = p_order_id;

        IF SQL%ROWCOUNT = 0 THEN
            p_status := 'ERR';
            p_message := 'Order not found';
            RETURN;
        END IF;

        COMMIT;
        p_status := 'OK';
        p_message := 'Status updated';
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END update_order_status;

    PROCEDURE add_product (
        p_seller_id    IN  NUMBER,
        p_shop_id      IN  NUMBER,
        p_category_id  IN  NUMBER,
        p_name         IN  VARCHAR2,
        p_description  IN  VARCHAR2,
        p_price        IN  NUMBER,
        p_stock_qty    IN  NUMBER,
        p_discount_pct IN  NUMBER,
        p_images       IN  VARCHAR2,
        p_product_id   OUT NUMBER,
        p_status       OUT VARCHAR2,
        p_message      OUT VARCHAR2
    ) IS
        v_own NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_own
        FROM   shops
        WHERE  shop_id = p_shop_id AND seller_id = p_seller_id;

        IF v_own = 0 THEN
            p_status := 'ERR';
            p_message := 'Shop not found';
            RETURN;
        END IF;

        IF p_name IS NULL OR p_price IS NULL OR p_price <= 0 OR p_category_id IS NULL THEN
            p_status := 'ERR';
            p_message := 'name, price, category_id required';
            RETURN;
        END IF;

        INSERT INTO products (
            shop_id, category_id, name, description,
            price, stock_qty, discount_pct, images
        ) VALUES (
            p_shop_id, p_category_id, p_name, p_description,
            p_price, NVL(p_stock_qty, 0), NVL(p_discount_pct, 0),
            NVL(p_images, '["/images/products/notebook.png"]')
        ) RETURNING product_id INTO p_product_id;

        COMMIT;
        p_status := 'OK';
        p_message := 'Product created';
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END add_product;

    PROCEDURE update_product_stock (
        p_seller_id  IN  NUMBER,
        p_product_id IN  NUMBER,
        p_stock_qty  IN  NUMBER,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    ) IS
        v_own NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_own
        FROM   products p
        JOIN   shops s ON p.shop_id = s.shop_id
        WHERE  p.product_id = p_product_id
          AND  s.seller_id = p_seller_id;

        IF v_own = 0 THEN
            p_status := 'ERR';
            p_message := 'Product not found';
            RETURN;
        END IF;

        UPDATE products
        SET    stock_qty = p_stock_qty
        WHERE  product_id = p_product_id;

        COMMIT;
        p_status := 'OK';
        p_message := 'Product updated';
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END update_product_stock;

    PROCEDURE toggle_user_active (
        p_admin_id IN  NUMBER,
        p_user_id  IN  NUMBER,
        p_is_active OUT NUMBER,
        p_status   OUT VARCHAR2,
        p_message  OUT VARCHAR2
    ) IS
        v_cur NUMBER;
    BEGIN
        IF p_admin_id = p_user_id THEN
            p_status := 'ERR';
            p_message := 'Cannot deactivate yourself';
            RETURN;
        END IF;

        SELECT is_active INTO v_cur FROM users WHERE user_id = p_user_id;

        IF v_cur = 1 THEN
            p_is_active := 0;
        ELSE
            p_is_active := 1;
        END IF;

        UPDATE users SET is_active = p_is_active WHERE user_id = p_user_id;
        COMMIT;
        p_status := 'OK';
        p_message := 'Updated';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_status := 'ERR';
            p_message := 'User not found';
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END toggle_user_active;

    PROCEDURE wishlist_add (
        p_user_id    IN  NUMBER,
        p_product_id IN  NUMBER,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    ) IS
        v_active NUMBER;
        v_cnt    NUMBER;
    BEGIN
        SELECT is_active INTO v_active
        FROM   products
        WHERE  product_id = p_product_id;

        IF v_active <> 1 THEN
            p_status := 'ERR';
            p_message := 'Product not found';
            RETURN;
        END IF;

        SELECT COUNT(*) INTO v_cnt
        FROM   wishlist
        WHERE  user_id = p_user_id AND product_id = p_product_id;

        IF v_cnt > 0 THEN
            p_status := 'OK';
            p_message := 'Already in wishlist';
            RETURN;
        END IF;

        INSERT INTO wishlist (user_id, product_id)
        VALUES (p_user_id, p_product_id);

        COMMIT;
        p_status := 'OK';
        p_message := 'Added to wishlist';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_status := 'ERR';
            p_message := 'Product not found';
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END wishlist_add;

    PROCEDURE wishlist_remove (
        p_user_id    IN  NUMBER,
        p_product_id IN  NUMBER,
        p_status     OUT VARCHAR2,
        p_message    OUT VARCHAR2
    ) IS
    BEGIN
        DELETE FROM wishlist
        WHERE  user_id = p_user_id AND product_id = p_product_id;

        COMMIT;
        p_status := 'OK';
        p_message := 'Removed from wishlist';
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END wishlist_remove;

    PROCEDURE create_coupon (
        p_seller_id        IN  NUMBER,
        p_shop_id          IN  NUMBER,
        p_code             IN  VARCHAR2,
        p_discount_type    IN  VARCHAR2,
        p_discount_value   IN  NUMBER,
        p_min_order_amount IN  NUMBER,
        p_expiry_date      IN  DATE,
        p_coupon_id        OUT NUMBER,
        p_status           OUT VARCHAR2,
        p_message          OUT VARCHAR2
    ) IS
        v_own NUMBER;
        v_code VARCHAR2(30);
    BEGIN
        SELECT COUNT(*) INTO v_own
        FROM   shops
        WHERE  shop_id = p_shop_id AND seller_id = p_seller_id;

        IF v_own = 0 THEN
            p_status := 'ERR';
            p_message := 'Shop not found';
            RETURN;
        END IF;

        v_code := UPPER(TRIM(p_code));
        IF v_code IS NULL OR LENGTH(v_code) < 3 THEN
            p_status := 'ERR';
            p_message := 'Coupon code required (min 3 chars)';
            RETURN;
        END IF;

        IF LOWER(p_discount_type) NOT IN ('flat', 'percent') THEN
            p_status := 'ERR';
            p_message := 'discount_type must be flat or percent';
            RETURN;
        END IF;

        IF p_discount_value IS NULL OR p_discount_value <= 0 THEN
            p_status := 'ERR';
            p_message := 'discount_value must be > 0';
            RETURN;
        END IF;

        IF LOWER(p_discount_type) = 'percent' AND p_discount_value > 90 THEN
            p_status := 'ERR';
            p_message := 'percent discount max 90';
            RETURN;
        END IF;

        IF p_expiry_date IS NULL OR p_expiry_date < TRUNC(SYSDATE) THEN
            p_status := 'ERR';
            p_message := 'expiry_date must be today or later';
            RETURN;
        END IF;

        INSERT INTO coupons (
            shop_id, code, discount_type, discount_value,
            min_order_amount, expiry_date
        ) VALUES (
            p_shop_id, v_code, LOWER(p_discount_type), p_discount_value,
            NVL(p_min_order_amount, 0), p_expiry_date
        ) RETURNING coupon_id INTO p_coupon_id;

        COMMIT;
        p_status := 'OK';
        p_message := 'Coupon created';
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := 'Coupon code already exists';
        WHEN OTHERS THEN
            ROLLBACK;
            p_status := 'ERR';
            p_message := SQLERRM;
    END create_coupon;

END pkg_marketplace;
/

-- Standalone revenue procedure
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

PROMPT pkg_marketplace + get_shop_revenue ready.
