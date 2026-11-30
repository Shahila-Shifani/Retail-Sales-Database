-- 05_data_quality_checks.sql
-- Data quality checks for retail_data_warehouse.
--
-- DQ00 is a one-query summary of every check. DQ01 onwards return the actual
-- offending rows for each check, which is what you would look at after the
-- summary flags something.
--
-- Two kinds of check:
--   INTEGRITY - a problem if the count is not 0. Several of these are already
--               blocked by table constraints; they are repeated here so the
--               same script can be pointed at data loaded by an ETL job that
--               bypassed or disabled constraints.
--   WARNING   - worth a look but not necessarily wrong (stale open orders,
--               customers who never ordered, and similar).

USE retail_data_warehouse;


-- DQ00. Summary of all checks.
SELECT 'DQ01' AS check_id, 'INTEGRITY' AS severity, 'Duplicate customer emails (case/whitespace-insensitive)' AS check_name,
       COUNT(*) AS issues
FROM (SELECT LOWER(TRIM(email)) FROM customers GROUP BY LOWER(TRIM(email)) HAVING COUNT(*) > 1) AS x
UNION ALL
SELECT 'DQ02', 'WARNING', 'Possible duplicate customers (same name and city, different email)',
       COUNT(*)
FROM (SELECT 1 FROM customers
      GROUP BY LOWER(TRIM(first_name)), LOWER(TRIM(last_name)), LOWER(TRIM(city))
      HAVING COUNT(*) > 1) AS x
UNION ALL
SELECT 'DQ03', 'INTEGRITY', 'Duplicate product names (case/whitespace-insensitive)',
       COUNT(*)
FROM (SELECT 1 FROM products GROUP BY LOWER(TRIM(product_name)) HAVING COUNT(*) > 1) AS x
UNION ALL
SELECT 'DQ04', 'INTEGRITY', 'Customers with blank or malformed fields',
       COUNT(*)
FROM customers
WHERE TRIM(first_name) = '' OR TRIM(last_name) = '' OR TRIM(city) = ''
   OR email NOT REGEXP '^[^@ ]+@[^@ ]+\\.[A-Za-z]{2,}$'
UNION ALL
SELECT 'DQ05', 'INTEGRITY', 'Products with blank name/category or non-positive price',
       COUNT(*)
FROM products
WHERE TRIM(product_name) = '' OR TRIM(category) = '' OR price <= 0
UNION ALL
SELECT 'DQ06', 'INTEGRITY', 'Orders pointing at a missing customer',
       COUNT(*)
FROM orders AS o LEFT JOIN customers AS c ON c.customer_id = o.customer_id
WHERE c.customer_id IS NULL
UNION ALL
SELECT 'DQ07', 'INTEGRITY', 'Order lines pointing at a missing order or product',
       COUNT(*)
FROM order_details AS od
LEFT JOIN orders   AS o ON o.order_id = od.order_id
LEFT JOIN products AS p ON p.product_id = od.product_id
WHERE o.order_id IS NULL OR p.product_id IS NULL
UNION ALL
SELECT 'DQ08', 'INTEGRITY', 'Orders with no order lines',
       COUNT(*)
FROM orders AS o LEFT JOIN order_details AS od ON od.order_id = o.order_id
WHERE od.order_detail_id IS NULL
UNION ALL
SELECT 'DQ09', 'INTEGRITY', 'Order lines with non-positive quantity or price',
       COUNT(*)
FROM order_details
WHERE quantity <= 0 OR unit_price <= 0
UNION ALL
SELECT 'DQ10', 'INTEGRITY', 'Order lines charged above the current list price',
       COUNT(*)
FROM order_details AS od JOIN products AS p ON p.product_id = od.product_id
WHERE od.unit_price > p.price
UNION ALL
SELECT 'DQ11', 'WARNING', 'Order lines discounted by more than 30% from list price',
       COUNT(*)
FROM order_details AS od JOIN products AS p ON p.product_id = od.product_id
WHERE od.unit_price < p.price * 0.70
UNION ALL
SELECT 'DQ12', 'INTEGRITY', 'Orders placed before the customer registered',
       COUNT(*)
FROM orders AS o JOIN customers AS c ON c.customer_id = o.customer_id
WHERE o.order_date < c.registration_date
UNION ALL
SELECT 'DQ13', 'INTEGRITY', 'Dates in the future (orders or registrations)',
       (SELECT COUNT(*) FROM orders WHERE order_date > CURRENT_DATE)
     + (SELECT COUNT(*) FROM customers WHERE registration_date > CURRENT_DATE)
UNION ALL
SELECT 'DQ14', 'INTEGRITY', 'Order status outside the allowed list',
       COUNT(*)
FROM orders
WHERE order_status NOT IN ('Pending', 'Shipped', 'Completed', 'Cancelled', 'Returned')
UNION ALL
SELECT 'DQ15', 'WARNING', 'Pending orders more than 14 days older than the latest order',
       COUNT(*)
FROM orders
WHERE order_status = 'Pending'
  AND order_date < DATE_SUB((SELECT MAX(order_date) FROM orders), INTERVAL 14 DAY)
UNION ALL
SELECT 'DQ16', 'WARNING', 'City names spelled more than one way',
       COUNT(*)
FROM (SELECT LOWER(TRIM(city)) FROM customers
      GROUP BY LOWER(TRIM(city))
      HAVING COUNT(DISTINCT BINARY city) > 1) AS x
UNION ALL
SELECT 'DQ17', 'WARNING', 'Customers who have never placed an order',
       COUNT(*)
FROM customers AS c LEFT JOIN orders AS o ON o.customer_id = c.customer_id
WHERE o.order_id IS NULL
UNION ALL
SELECT 'DQ18', 'WARNING', 'Products that have never been sold',
       COUNT(*)
FROM products AS p LEFT JOIN order_details AS od ON od.product_id = p.product_id
WHERE od.order_detail_id IS NULL
UNION ALL
SELECT 'DQ19', 'WARNING', 'Products out of stock',
       COUNT(*)
FROM products
WHERE stock_quantity = 0;


-- ---------------------------------------------------------------------------
-- Detail queries. Each returns the rows behind the matching DQ00 line.
-- ---------------------------------------------------------------------------

-- DQ01. Duplicate emails once case and surrounding spaces are ignored.
SELECT LOWER(TRIM(email)) AS normalised_email,
       COUNT(*)           AS occurrences,
       GROUP_CONCAT(customer_id ORDER BY customer_id) AS customer_ids
FROM customers
GROUP BY LOWER(TRIM(email))
HAVING COUNT(*) > 1;

-- DQ02. Customers sharing a name and city but with different email addresses.
SELECT c.customer_id, c.first_name, c.last_name, c.city, c.email, c.registration_date
FROM customers AS c
JOIN (SELECT LOWER(TRIM(first_name)) AS fn, LOWER(TRIM(last_name)) AS ln, LOWER(TRIM(city)) AS ct
      FROM customers
      GROUP BY LOWER(TRIM(first_name)), LOWER(TRIM(last_name)), LOWER(TRIM(city))
      HAVING COUNT(*) > 1) AS d
  ON d.fn = LOWER(TRIM(c.first_name))
 AND d.ln = LOWER(TRIM(c.last_name))
 AND d.ct = LOWER(TRIM(c.city))
ORDER BY c.last_name, c.first_name, c.customer_id;

-- DQ03. Product names that collide after normalising case and spaces.
SELECT LOWER(TRIM(product_name)) AS normalised_name,
       COUNT(*)                  AS occurrences,
       GROUP_CONCAT(product_id ORDER BY product_id) AS product_ids
FROM products
GROUP BY LOWER(TRIM(product_name))
HAVING COUNT(*) > 1;

-- DQ04. Customers with blank names, blank city or a malformed email.
SELECT customer_id, first_name, last_name, email, city
FROM customers
WHERE TRIM(first_name) = '' OR TRIM(last_name) = '' OR TRIM(city) = ''
   OR email NOT REGEXP '^[^@ ]+@[^@ ]+\\.[A-Za-z]{2,}$';

-- DQ05. Products with blank name or category, or a price that is not positive.
SELECT product_id, product_name, category, price
FROM products
WHERE TRIM(product_name) = '' OR TRIM(category) = '' OR price <= 0;

-- DQ06. Orders whose customer_id does not exist in customers.
SELECT o.order_id, o.customer_id, o.order_date
FROM orders AS o
LEFT JOIN customers AS c ON c.customer_id = o.customer_id
WHERE c.customer_id IS NULL;

-- DQ07. Order lines whose order or product does not exist.
SELECT od.order_detail_id, od.order_id, od.product_id,
       o.order_id   IS NULL AS missing_order,
       p.product_id IS NULL AS missing_product
FROM order_details AS od
LEFT JOIN orders   AS o ON o.order_id = od.order_id
LEFT JOIN products AS p ON p.product_id = od.product_id
WHERE o.order_id IS NULL OR p.product_id IS NULL;

-- DQ08. Orders that have no order lines.
SELECT o.order_id, o.customer_id, o.order_date, o.order_status
FROM orders AS o
LEFT JOIN order_details AS od ON od.order_id = o.order_id
WHERE od.order_detail_id IS NULL;

-- DQ09. Order lines with a zero or negative quantity or price.
SELECT order_detail_id, order_id, product_id, quantity, unit_price
FROM order_details
WHERE quantity <= 0 OR unit_price <= 0;

-- DQ10. Order lines charged above the product's current list price.
SELECT od.order_detail_id, od.order_id, p.product_name, p.price AS list_price, od.unit_price
FROM order_details AS od
JOIN products AS p ON p.product_id = od.product_id
WHERE od.unit_price > p.price
ORDER BY od.order_detail_id;

-- DQ11. Order lines discounted by more than 30% from list price.
SELECT od.order_detail_id, od.order_id, p.product_name, p.price AS list_price, od.unit_price,
       ROUND(100 * (1 - od.unit_price / p.price), 1) AS discount_pct
FROM order_details AS od
JOIN products AS p ON p.product_id = od.product_id
WHERE od.unit_price < p.price * 0.70
ORDER BY discount_pct DESC;

-- DQ12. Orders dated before the customer's registration date.
SELECT o.order_id, o.order_date, c.customer_id, c.registration_date
FROM orders AS o
JOIN customers AS c ON c.customer_id = o.customer_id
WHERE o.order_date < c.registration_date
ORDER BY o.order_date;

-- DQ13. Orders or registrations dated in the future.
SELECT 'orders' AS source_table, order_id AS record_id, order_date AS date_value
FROM orders WHERE order_date > CURRENT_DATE
UNION ALL
SELECT 'customers', customer_id, registration_date
FROM customers WHERE registration_date > CURRENT_DATE;

-- DQ14. Orders with a status that is not in the allowed list.
SELECT order_id, order_status
FROM orders
WHERE order_status NOT IN ('Pending', 'Shipped', 'Completed', 'Cancelled', 'Returned');

-- DQ15. Pending orders that have been open for more than 14 days, measured
--       against the latest order date in the data.
SELECT o.order_id, o.customer_id, o.order_date,
       DATEDIFF((SELECT MAX(order_date) FROM orders), o.order_date) AS days_open
FROM orders AS o
WHERE o.order_status = 'Pending'
  AND o.order_date < DATE_SUB((SELECT MAX(order_date) FROM orders), INTERVAL 14 DAY)
ORDER BY o.order_date;

-- DQ16. Cities that appear with more than one spelling, capitalisation or
--       stray spaces. The database collation is case-insensitive, so the
--       comparison is made with a case-sensitive collation to expose variants.
WITH spellings AS (
    SELECT city COLLATE utf8mb4_0900_as_cs AS city_spelling,
           LOWER(TRIM(city))               AS normalised_city,
           COUNT(*)                        AS customers
    FROM customers
    GROUP BY city COLLATE utf8mb4_0900_as_cs, LOWER(TRIM(city))
),
ambiguous AS (
    SELECT normalised_city
    FROM spellings
    GROUP BY normalised_city
    HAVING COUNT(*) > 1
)
SELECT s.city_spelling, s.customers
FROM spellings AS s
JOIN ambiguous AS a ON a.normalised_city = s.normalised_city
ORDER BY s.normalised_city, s.city_spelling;

-- DQ17. Customers with no orders (count only; the full list is Q13 in 04).
SELECT COUNT(*) AS customers_without_orders,
       MIN(c.registration_date) AS earliest_registration,
       MAX(c.registration_date) AS latest_registration
FROM customers AS c
LEFT JOIN orders AS o ON o.customer_id = c.customer_id
WHERE o.order_id IS NULL;

-- DQ18. Products with no sales (full detail is Q14 in 04).
SELECT p.product_id, p.product_name, p.stock_quantity
FROM products AS p
LEFT JOIN order_details AS od ON od.product_id = p.product_id
WHERE od.order_detail_id IS NULL;

-- DQ19. Products with zero stock.
SELECT product_id, product_name, category
FROM products
WHERE stock_quantity = 0;
