-- ============================================================
-- CSE 3110 | Sample demo data — run AFTER tables.sql
-- Author: Azmaeen Nur Sajin (2207113, B2)
-- Demo login password for all seed users: password
-- ============================================================

-- USERS (1 admin, 2 sellers, 3 buyers)
INSERT INTO users (name, email, password_hash, phone, role)
VALUES ('Admin User', 'admin@marketplace.kuet', 'hash_admin', '01700000001', 'admin');

INSERT INTO users (name, email, password_hash, phone, role)
VALUES ('Rahim Seller', 'rahim.seller@kuet.ac.bd', 'hash_seller1', '01700000002', 'seller');

INSERT INTO users (name, email, password_hash, phone, role)
VALUES ('Karim Seller', 'karim.seller@kuet.ac.bd', 'hash_seller2', '01700000003', 'seller');

INSERT INTO users (name, email, password_hash, phone, role)
VALUES ('Sajin Buyer', 'sajin.buyer@kuet.ac.bd', 'hash_buyer1', '01700000004', 'buyer');

INSERT INTO users (name, email, password_hash, phone, role)
VALUES ('Nadia Buyer', 'nadia.buyer@kuet.ac.bd', 'hash_buyer2', '01700000005', 'buyer');

INSERT INTO users (name, email, password_hash, phone, role)
VALUES ('Tanvir Buyer', 'tanvir.buyer@kuet.ac.bd', 'hash_buyer3', '01700000006', 'buyer');

-- SHOPS
INSERT INTO shops (seller_id, shop_name, description, rating)
VALUES (2, 'TechZone KUET', 'Electronics and gadgets for students', 4.50);

INSERT INTO shops (seller_id, shop_name, description, rating)
VALUES (2, 'BookNest', 'Academic books and stationery', 4.20);

INSERT INTO shops (seller_id, shop_name, description, rating)
VALUES (3, 'FashionHub BD', 'Clothing and accessories', 4.00);

-- CATEGORIES
INSERT INTO categories (name, slug) VALUES ('Electronics', 'electronics');
INSERT INTO categories (parent_id, name, slug) VALUES (1, 'Laptops', 'laptops');
INSERT INTO categories (parent_id, name, slug) VALUES (1, 'Mobile Phones', 'mobile-phones');
INSERT INTO categories (name, slug) VALUES ('Books', 'books');
INSERT INTO categories (name, slug) VALUES ('Fashion', 'fashion');
INSERT INTO categories (name, slug) VALUES ('Stationery', 'stationery');

-- PRODUCTS
INSERT INTO products (shop_id, category_id, name, description, price, stock_qty, discount_pct, images)
VALUES (1, 2, 'ASUS VivoBook 15', 'Lightweight laptop for CSE students', 52000, 10, 5,
        '["/images/products/asus-vivobook.png"]');

INSERT INTO products (shop_id, category_id, name, description, price, stock_qty, discount_pct, images)
VALUES (1, 3, 'Samsung Galaxy A54', 'Mid-range smartphone with good camera', 35000, 25, 10,
        '["/images/products/samsung-a54.png"]');

INSERT INTO products (shop_id, category_id, name, description, price, stock_qty, discount_pct, images)
VALUES (2, 4, 'Database System Concepts', 'Silberschatz - DB textbook', 850, 50, 0,
        '["/images/products/book-db.png"]');

INSERT INTO products (shop_id, category_id, name, description, price, stock_qty, discount_pct, images)
VALUES (3, 5, 'Casual Cotton T-Shirt', 'Comfortable daily wear', 450, 100, 15,
        '["/images/products/tshirt.png"]');

INSERT INTO products (shop_id, category_id, name, description, price, stock_qty, discount_pct, images)
VALUES (1, 2, 'HP Pavilion 14', 'Budget laptop for programming', 48000, 8, 0,
        '["/images/products/hp-pavilion-14.png"]');

INSERT INTO products (shop_id, category_id, name, description, price, stock_qty, discount_pct, images)
VALUES (2, 6, 'A4 Spiral Notebook', '200-page ruled notebook for lectures and lab notes',
        120, 80, 0, '["/images/products/notebook.png"]');

INSERT INTO products (shop_id, category_id, name, description, price, stock_qty, discount_pct, images)
VALUES (2, 6, 'Ballpoint Pen Set (10 pcs)',
        'Pentonic matte black ballpoint pens - pack of 10 assorted ink colors',
        180, 120, 5, '["/images/products/pens.png"]');

INSERT INTO products (shop_id, category_id, name, description, price, stock_qty, discount_pct, images)
VALUES (2, 6, 'Fluorescent Highlighter Pack',
        'EXTRIC fluorescent highlighters - pink, orange, yellow, green, blue, purple',
        150, 90, 10, '["/images/products/highlighters.png"]');

INSERT INTO products (shop_id, category_id, name, description, price, stock_qty, discount_pct, images)
VALUES (2, 6, 'Student Geometry Set',
        'Camel Scholar mathematical drawing instruments - compass, divider, set squares, protractor',
        250, 60, 0, '["/images/products/geometry-set.png"]');

-- COUPONS
INSERT INTO coupons (shop_id, code, discount_type, discount_value, min_order_amount, expiry_date)
VALUES (1, 'TECH10', 'percent', 10, 5000, DATE '2026-12-31');

INSERT INTO coupons (shop_id, code, discount_type, discount_value, min_order_amount, expiry_date)
VALUES (3, 'FLAT100', 'flat', 100, 500, DATE '2026-08-31');

-- CART & WISHLIST
INSERT INTO cart_items (user_id, product_id, quantity) VALUES (4, 1, 1);
INSERT INTO cart_items (user_id, product_id, quantity) VALUES (4, 3, 2);
INSERT INTO wishlist (user_id, product_id) VALUES (4, 2);
INSERT INTO wishlist (user_id, product_id) VALUES (5, 4);

-- SAMPLE ORDER, REVIEW, REFUND
INSERT INTO orders (buyer_id, total_amount, status, payment_method, payment_status, shipping_address)
VALUES (4, 850, 'delivered', 'bkash', 'paid', '{"city":"Khulna","address":"KUET Campus"}');

INSERT INTO order_items (order_id, product_id, quantity, unit_price, subtotal)
VALUES (1, 3, 1, 850, 850);

INSERT INTO reviews (product_id, buyer_id, rating, review_comment)
VALUES (3, 4, 5, 'Excellent textbook, very helpful for CSE3110!');

INSERT INTO refunds (order_item_id, buyer_id, reason, refund_amount)
VALUES (1, 4, 'Wrong edition received', 850);

COMMIT;
