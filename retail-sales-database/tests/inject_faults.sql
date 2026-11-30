-- inject_faults.sql
-- Runs against the scratch copy only (retail_dq_scratch). It switches off the
-- constraints that would normally reject bad rows, then inserts one or more
-- deliberately faulty rows for each data quality check so we can see the checks
-- report them.

USE retail_dq_scratch;

ALTER TABLE customers DROP INDEX uq_customers_email;
ALTER TABLE customers DROP CHECK chk_customers_email_format;
ALTER TABLE customers DROP CHECK chk_customers_city_not_blank;
ALTER TABLE customers DROP CHECK chk_customers_first_name_not_blank;
ALTER TABLE products  DROP INDEX uq_products_product_name;
ALTER TABLE products  DROP CHECK chk_products_price_positive;
ALTER TABLE products  DROP CHECK chk_products_category_not_blank;
ALTER TABLE orders DROP FOREIGN KEY fk_orders_customer;
ALTER TABLE orders DROP CHECK chk_orders_status;
ALTER TABLE order_details DROP FOREIGN KEY fk_order_details_order;
ALTER TABLE order_details DROP FOREIGN KEY fk_order_details_product;
ALTER TABLE order_details DROP CHECK chk_order_details_quantity;
ALTER TABLE order_details DROP CHECK chk_order_details_unit_price;
ALTER TABLE order_details DROP INDEX uq_order_details_order_product;

-- DQ01: same email, different case and trailing space
INSERT INTO customers (customer_id, first_name, last_name, email, city, registration_date)
VALUES (9001, 'Dup', 'Email', 'Lakshmi.Liyanage@outlook.com ', 'Galle', '2025-01-01');
-- DQ02: same name and city as customer 1, different email
INSERT INTO customers (customer_id, first_name, last_name, email, city, registration_date)
VALUES (9002, 'Lakshmi', 'Liyanage', 'lakshmi.l2@gmail.com', 'galle', '2025-01-01');
-- DQ04 / DQ16: blank city and malformed email
INSERT INTO customers (customer_id, first_name, last_name, email, city, registration_date)
VALUES (9003, 'Blank', 'City', 'blank-city-email', ' ', '2025-01-01');
-- DQ03: product name duplicate by case
INSERT INTO products (product_id, product_name, category, price, stock_quantity)
VALUES (9001, 'wireless mouse', 'Electronics', 3490, 10);
-- DQ05: zero price and blank category
INSERT INTO products (product_id, product_name, category, price, stock_quantity)
VALUES (9002, 'Broken Product', '', 0, 10);
-- DQ06 / DQ08: order for a missing customer, with no lines
INSERT INTO orders (order_id, customer_id, order_date, order_status) VALUES (9001, 88888, '2026-01-10', 'Completed');
-- DQ12: order before the customer registered (customer 9001 registered 2025-01-01)
INSERT INTO orders (order_id, customer_id, order_date, order_status) VALUES (9002, 9001, '2024-12-01', 'Completed');
-- DQ13: future-dated order
INSERT INTO orders (order_id, customer_id, order_date, order_status) VALUES (9003, 1, DATE_ADD(CURRENT_DATE, INTERVAL 30 DAY), 'Pending');
-- DQ14: invalid status
INSERT INTO orders (order_id, customer_id, order_date, order_status) VALUES (9004, 1, '2026-01-10', 'Delivered');
-- DQ07: order line for a missing order and a missing product
INSERT INTO order_details (order_detail_id, order_id, product_id, quantity, unit_price) VALUES (9001, 77777, 1, 1, 100);
INSERT INTO order_details (order_detail_id, order_id, product_id, quantity, unit_price) VALUES (9002, 9002, 66666, 1, 100);
-- DQ09: zero quantity and negative price
INSERT INTO order_details (order_detail_id, order_id, product_id, quantity, unit_price) VALUES (9003, 9003, 1, 0, 100);
INSERT INTO order_details (order_detail_id, order_id, product_id, quantity, unit_price) VALUES (9004, 9004, 2, 1, -5);
-- DQ10: charged above list price (product 1 lists at 3490)
INSERT INTO order_details (order_detail_id, order_id, product_id, quantity, unit_price) VALUES (9005, 9003, 1, 1, 5000);
-- DQ11: 50% discount
INSERT INTO order_details (order_detail_id, order_id, product_id, quantity, unit_price) VALUES (9006, 9004, 1, 1, 1745);
