-- ============================================================
-- CSE 3110 | Inventory trigger (trg_deduct_stock)
-- ============================================================

CREATE OR REPLACE TRIGGER trg_deduct_stock
BEFORE INSERT ON order_items
FOR EACH ROW
DECLARE
    v_stock NUMBER;
BEGIN
    SELECT stock_qty INTO v_stock
    FROM   products
    WHERE  product_id = :NEW.product_id
    FOR UPDATE;

    IF v_stock < :NEW.quantity THEN
        RAISE_APPLICATION_ERROR(-20001,
            'Insufficient stock for product ID ' || :NEW.product_id);
    END IF;

    UPDATE products
    SET    stock_qty = stock_qty - :NEW.quantity
    WHERE  product_id = :NEW.product_id;

    INSERT INTO inventory_log (product_id, change_qty, change_type, notes)
    VALUES (:NEW.product_id, -:NEW.quantity, 'sale',
            'Auto-deducted on order item insert');
END;
/
