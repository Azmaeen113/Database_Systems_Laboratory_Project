-- ============================================================
-- CSE 3110 | Multi-Vendor E-Commerce Marketplace — schema
-- Author: Azmaeen Nur Sajin (2207113, B2)
-- Run this file FIRST in Oracle SQL Developer / SQL*Plus
-- ============================================================

-- ---------- SEQUENCES (auto-increment PKs) ----------
CREATE SEQUENCE seq_users        START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_shops        START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_categories   START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_products     START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_orders       START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_order_items  START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_cart_items   START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_reviews      START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_coupons      START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_wishlist     START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_refunds      START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_inventory_log START WITH 1 INCREMENT BY 1 NOCACHE;

-- ---------- TABLE 1: USERS ----------
CREATE TABLE users (
    user_id       NUMBER          PRIMARY KEY,
    name          VARCHAR2(100)   NOT NULL,
    email         VARCHAR2(150)   UNIQUE NOT NULL,
    password_hash VARCHAR2(255)   NOT NULL,
    phone         VARCHAR2(20),
    role          VARCHAR2(10)    NOT NULL
                  CHECK (role IN ('buyer', 'seller', 'admin')),
    is_active     NUMBER(1)       DEFAULT 1,
    created_at    TIMESTAMP       DEFAULT SYSTIMESTAMP
);

-- ---------- TABLE 2: SHOPS ----------
CREATE TABLE shops (
    shop_id     NUMBER          PRIMARY KEY,
    seller_id   NUMBER          NOT NULL,
    shop_name   VARCHAR2(150)   NOT NULL,
    description VARCHAR2(1000),
    logo_url    VARCHAR2(300),
    rating      NUMBER(3,2)     DEFAULT 0,
    created_at  TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT fk_shops_seller FOREIGN KEY (seller_id) REFERENCES users(user_id)
);

-- ---------- TABLE 3: CATEGORIES ----------
CREATE TABLE categories (
    category_id NUMBER          PRIMARY KEY,
    parent_id   NUMBER,
    name        VARCHAR2(100)   NOT NULL,
    slug        VARCHAR2(120)   UNIQUE,
    icon_url    VARCHAR2(300),
    CONSTRAINT fk_cat_parent FOREIGN KEY (parent_id) REFERENCES categories(category_id)
);

-- ---------- TABLE 4: PRODUCTS ----------
CREATE TABLE products (
    product_id   NUMBER          PRIMARY KEY,
    shop_id      NUMBER          NOT NULL,
    category_id  NUMBER          NOT NULL,
    name         VARCHAR2(200)   NOT NULL,
    description  CLOB,
    price        NUMBER(10,2)    NOT NULL,
    stock_qty    NUMBER          DEFAULT 0,
    discount_pct NUMBER(5,2)     DEFAULT 0,
    images       CLOB,
    is_active    NUMBER(1)       DEFAULT 1,
    created_at   TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT fk_prod_shop     FOREIGN KEY (shop_id)     REFERENCES shops(shop_id),
    CONSTRAINT fk_prod_category FOREIGN KEY (category_id) REFERENCES categories(category_id)
);

-- ---------- TABLE 5: COUPONS ----------
CREATE TABLE coupons (
    coupon_id        NUMBER          PRIMARY KEY,
    shop_id          NUMBER          NOT NULL,
    code             VARCHAR2(30)    UNIQUE NOT NULL,
    discount_type    VARCHAR2(10)    NOT NULL
                     CHECK (discount_type IN ('flat', 'percent')),
    discount_value   NUMBER(10,2)    NOT NULL,
    min_order_amount NUMBER(10,2)    DEFAULT 0,
    expiry_date      DATE            NOT NULL,
    CONSTRAINT fk_coupon_shop FOREIGN KEY (shop_id) REFERENCES shops(shop_id)
);

-- ---------- TABLE 6: ORDERS ----------
CREATE TABLE orders (
    order_id         NUMBER          PRIMARY KEY,
    buyer_id         NUMBER          NOT NULL,
    coupon_id        NUMBER,
    total_amount     NUMBER(10,2)    NOT NULL,
    discount_amount  NUMBER(10,2)    DEFAULT 0,
    status           VARCHAR2(20)    DEFAULT 'pending'
                     CHECK (status IN ('pending','processing','shipped','delivered','cancelled')),
    payment_method   VARCHAR2(30),
    payment_status   VARCHAR2(20)    DEFAULT 'unpaid',
    shipping_address CLOB,
    ordered_at       TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT fk_order_buyer  FOREIGN KEY (buyer_id)  REFERENCES users(user_id),
    CONSTRAINT fk_order_coupon FOREIGN KEY (coupon_id) REFERENCES coupons(coupon_id)
);

-- ---------- TABLE 7: ORDER_ITEMS ----------
CREATE TABLE order_items (
    item_id    NUMBER          PRIMARY KEY,
    order_id   NUMBER          NOT NULL,
    product_id NUMBER          NOT NULL,
    quantity   NUMBER          NOT NULL,
    unit_price NUMBER(10,2)    NOT NULL,
    subtotal   NUMBER(10,2)    NOT NULL,
    CONSTRAINT fk_oi_order   FOREIGN KEY (order_id)   REFERENCES orders(order_id),
    CONSTRAINT fk_oi_product FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- ---------- TABLE 8: CART_ITEMS ----------
CREATE TABLE cart_items (
    cart_id    NUMBER          PRIMARY KEY,
    user_id    NUMBER          NOT NULL,
    product_id NUMBER          NOT NULL,
    quantity   NUMBER          DEFAULT 1,
    added_at   TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT fk_cart_user    FOREIGN KEY (user_id)    REFERENCES users(user_id),
    CONSTRAINT fk_cart_product FOREIGN KEY (product_id) REFERENCES products(product_id),
    CONSTRAINT uq_cart_user_product UNIQUE (user_id, product_id)
);

-- ---------- TABLE 9: REVIEWS ----------
CREATE TABLE reviews (
    review_id   NUMBER          PRIMARY KEY,
    product_id  NUMBER          NOT NULL,
    buyer_id    NUMBER          NOT NULL,
    rating      NUMBER(1)       NOT NULL CHECK (rating BETWEEN 1 AND 5),
    review_comment VARCHAR2(1000),
    reviewed_at TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT fk_rev_product FOREIGN KEY (product_id) REFERENCES products(product_id),
    CONSTRAINT fk_rev_buyer   FOREIGN KEY (buyer_id)   REFERENCES users(user_id),
    CONSTRAINT uq_review_user_product UNIQUE (product_id, buyer_id)
);

-- ---------- TABLE 10: WISHLIST ----------
CREATE TABLE wishlist (
    wish_id    NUMBER          PRIMARY KEY,
    user_id    NUMBER          NOT NULL,
    product_id NUMBER          NOT NULL,
    added_at   TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT fk_wish_user    FOREIGN KEY (user_id)    REFERENCES users(user_id),
    CONSTRAINT fk_wish_product FOREIGN KEY (product_id) REFERENCES products(product_id),
    CONSTRAINT uq_wish_user_product UNIQUE (user_id, product_id)
);

-- ---------- TABLE 11: REFUNDS ----------
CREATE TABLE refunds (
    refund_id     NUMBER          PRIMARY KEY,
    order_item_id NUMBER          NOT NULL,
    buyer_id      NUMBER          NOT NULL,
    reason        VARCHAR2(500),
    status        VARCHAR2(20)    DEFAULT 'pending'
                  CHECK (status IN ('pending','approved','rejected')),
    refund_amount NUMBER(10,2),
    requested_at  TIMESTAMP       DEFAULT SYSTIMESTAMP,
    CONSTRAINT fk_refund_item  FOREIGN KEY (order_item_id) REFERENCES order_items(item_id),
    CONSTRAINT fk_refund_buyer FOREIGN KEY (buyer_id)      REFERENCES users(user_id)
);

-- ---------- TABLE 12: INVENTORY_LOG ----------
CREATE TABLE inventory_log (
    log_id      NUMBER          PRIMARY KEY,
    product_id  NUMBER          NOT NULL,
    change_qty  NUMBER          NOT NULL,
    change_type VARCHAR2(10)    NOT NULL
                CHECK (change_type IN ('sale','restock','cancel')),
    changed_at  TIMESTAMP       DEFAULT SYSTIMESTAMP,
    notes       VARCHAR2(300),
    CONSTRAINT fk_inv_product FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- ---------- PK TRIGGERS (sequence auto-fill on INSERT) ----------
CREATE OR REPLACE TRIGGER trg_users_pk
BEFORE INSERT ON users FOR EACH ROW
BEGIN
    IF :NEW.user_id IS NULL THEN
        SELECT seq_users.NEXTVAL INTO :NEW.user_id FROM dual;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_shops_pk
BEFORE INSERT ON shops FOR EACH ROW
BEGIN
    IF :NEW.shop_id IS NULL THEN
        SELECT seq_shops.NEXTVAL INTO :NEW.shop_id FROM dual;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_categories_pk
BEFORE INSERT ON categories FOR EACH ROW
BEGIN
    IF :NEW.category_id IS NULL THEN
        SELECT seq_categories.NEXTVAL INTO :NEW.category_id FROM dual;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_products_pk
BEFORE INSERT ON products FOR EACH ROW
BEGIN
    IF :NEW.product_id IS NULL THEN
        SELECT seq_products.NEXTVAL INTO :NEW.product_id FROM dual;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_orders_pk
BEFORE INSERT ON orders FOR EACH ROW
BEGIN
    IF :NEW.order_id IS NULL THEN
        SELECT seq_orders.NEXTVAL INTO :NEW.order_id FROM dual;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_order_items_pk
BEFORE INSERT ON order_items FOR EACH ROW
BEGIN
    IF :NEW.item_id IS NULL THEN
        SELECT seq_order_items.NEXTVAL INTO :NEW.item_id FROM dual;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_cart_items_pk
BEFORE INSERT ON cart_items FOR EACH ROW
BEGIN
    IF :NEW.cart_id IS NULL THEN
        SELECT seq_cart_items.NEXTVAL INTO :NEW.cart_id FROM dual;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_reviews_pk
BEFORE INSERT ON reviews FOR EACH ROW
BEGIN
    IF :NEW.review_id IS NULL THEN
        SELECT seq_reviews.NEXTVAL INTO :NEW.review_id FROM dual;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_coupons_pk
BEFORE INSERT ON coupons FOR EACH ROW
BEGIN
    IF :NEW.coupon_id IS NULL THEN
        SELECT seq_coupons.NEXTVAL INTO :NEW.coupon_id FROM dual;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_wishlist_pk
BEFORE INSERT ON wishlist FOR EACH ROW
BEGIN
    IF :NEW.wish_id IS NULL THEN
        SELECT seq_wishlist.NEXTVAL INTO :NEW.wish_id FROM dual;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_refunds_pk
BEFORE INSERT ON refunds FOR EACH ROW
BEGIN
    IF :NEW.refund_id IS NULL THEN
        SELECT seq_refunds.NEXTVAL INTO :NEW.refund_id FROM dual;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_inventory_log_pk
BEFORE INSERT ON inventory_log FOR EACH ROW
BEGIN
    IF :NEW.log_id IS NULL THEN
        SELECT seq_inventory_log.NEXTVAL INTO :NEW.log_id FROM dual;
    END IF;
END;
/
