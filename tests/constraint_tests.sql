-- constraint_tests.sql
-- Each statement below is expected to FAIL. The expected MySQL error number is
-- in the comment above it. Run through tests/run_tests.sh, which uses
-- `mysql --force` so one failure does not stop the script.
--
-- Everything runs inside a transaction that is rolled back at the end, so the
-- data is not changed even if a statement unexpectedly succeeds.

USE retail_data_warehouse;
START TRANSACTION;

-- expect 1062: duplicate email
INSERT INTO customers (first_name, last_name, email, city) VALUES ('Test', 'User', 'lakshmi.liyanage@outlook.com', 'Galle');

-- expect 3819: malformed email violates chk_customers_email_format
INSERT INTO customers (first_name, last_name, email, city) VALUES ('Test', 'User', 'not-an-email', 'Galle');

-- expect 3819: blank city violates chk_customers_city_not_blank
INSERT INTO customers (first_name, last_name, email, city) VALUES ('Test', 'User', 'blank.city@example.com', '   ');

-- expect 1048: NULL in NOT NULL column
INSERT INTO customers (first_name, last_name, email, city) VALUES (NULL, 'User', 'null.name@example.com', 'Galle');

-- expect 1062: duplicate product name
INSERT INTO products (product_name, category, price, stock_quantity) VALUES ('Wireless Mouse', 'Electronics', 1000, 5);

-- expect 3819: zero price
INSERT INTO products (product_name, category, price, stock_quantity) VALUES ('Free Item', 'Electronics', 0, 5);

-- expect 3819: negative price
INSERT INTO products (product_name, category, price, stock_quantity) VALUES ('Negative Item', 'Electronics', -50, 5);

-- expect 1264: negative stock (stock_quantity is UNSIGNED)
INSERT INTO products (product_name, category, price, stock_quantity) VALUES ('Negative Stock', 'Electronics', 100, -1);

-- expect 3819: status not in allowed list
INSERT INTO orders (customer_id, order_date, order_status) VALUES (1, '2026-01-01', 'Delivered');

-- expect 1452: order for a customer that does not exist
INSERT INTO orders (customer_id, order_date, order_status) VALUES (999999, '2026-01-01', 'Pending');

-- expect 1452: order line for an order that does not exist
INSERT INTO order_details (order_id, product_id, quantity, unit_price) VALUES (999999, 1, 1, 100);

-- expect 1452: order line for a product that does not exist
INSERT INTO order_details (order_id, product_id, quantity, unit_price) VALUES (1, 999999, 1, 100);

-- expect 3819: zero quantity
INSERT INTO order_details (order_id, product_id, quantity, unit_price) VALUES (1, 1, 0, 100);

-- expect 3819: zero unit price
INSERT INTO order_details (order_id, product_id, quantity, unit_price) VALUES (1, 1, 1, 0);

-- expect 1062: same product twice on one order
INSERT INTO order_details (order_id, product_id, quantity, unit_price)
SELECT order_id, product_id, quantity, unit_price FROM order_details WHERE order_detail_id = 5;

-- expect 1451: cannot delete a customer who has orders (ON DELETE RESTRICT)
DELETE FROM customers WHERE customer_id = (SELECT customer_id FROM orders WHERE order_id = 3);

-- expect 1451: cannot delete a product that has been sold (ON DELETE RESTRICT)
DELETE FROM products WHERE product_id = 44;

-- Positive test: deleting an order removes its lines (ON DELETE CASCADE).
SELECT COUNT(*) AS lines_before_delete FROM order_details WHERE order_id = 3;
DELETE FROM orders WHERE order_id = 3;
SELECT COUNT(*) AS lines_after_delete FROM order_details WHERE order_id = 3;

ROLLBACK;

-- Confirm the rollback left the data untouched.
SELECT COUNT(*) AS orders_after_rollback FROM orders;
SELECT COUNT(*) AS order_lines_after_rollback FROM order_details;
