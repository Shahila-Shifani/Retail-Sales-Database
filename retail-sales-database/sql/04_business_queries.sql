-- 04_business_queries.sql
-- Business and analytical queries for the retail_data_warehouse database.
--
-- Conventions used throughout:
--   * Line total  = order_details.quantity * order_details.unit_price
--   * Revenue     = line totals on orders with order_status = 'Completed'.
--                   Cancelled and Returned orders are excluded; Pending and
--                   Shipped orders are not yet recognised as revenue.
--   * "Latest date" is taken from the data (MAX(order_date)) rather than
--     CURRENT_DATE, so results do not change depending on when you run them.
--
-- Each query is separated by a blank line and ends with a semicolon, so any
-- statement can be run on its own in MySQL Workbench.

USE retail_data_warehouse;


-- ===========================================================================
-- A. BASIC RETRIEVAL, FILTERING AND SORTING
-- ===========================================================================

-- Q01. The ten earliest registered customers.
SELECT customer_id, first_name, last_name, city, registration_date
FROM customers
ORDER BY registration_date, customer_id
LIMIT 10;

-- Q02. Electronics priced above LKR 5,000, most expensive first.
SELECT product_id, product_name, price, stock_quantity
FROM products
WHERE category = 'Electronics'
  AND price > 5000
ORDER BY price DESC;

-- Q03. Colombo and Kandy customers who registered during 2025.
SELECT customer_id, first_name, last_name, city, registration_date
FROM customers
WHERE city IN ('Colombo', 'Kandy')
  AND registration_date BETWEEN '2025-01-01' AND '2025-12-31'
ORDER BY last_name, first_name;

-- Q04. Products running low on stock (fewer than 30 units).
SELECT product_id, product_name, category, stock_quantity
FROM products
WHERE stock_quantity < 30
ORDER BY stock_quantity, product_name;

-- Q05. Orders that are still open (Pending or Shipped), oldest first.
SELECT order_id, customer_id, order_date, order_status
FROM orders
WHERE order_status IN ('Pending', 'Shipped')
ORDER BY order_date, order_id;


-- ===========================================================================
-- B. AGGREGATION: GROUP BY AND HAVING
-- ===========================================================================

-- Q06. Customer count by city.
SELECT city, COUNT(*) AS customers
FROM customers
GROUP BY city
ORDER BY customers DESC, city;

-- Q07. Orders by status, with each status as a share of all orders.
SELECT order_status,
       COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / (SELECT COUNT(*) FROM orders), 1) AS pct_of_orders
FROM orders
GROUP BY order_status
ORDER BY orders DESC;

-- Q08. Price range and stock on hand per category.
SELECT category,
       COUNT(*)                 AS products,
       ROUND(AVG(price), 2)     AS avg_price,
       MIN(price)               AS min_price,
       MAX(price)               AS max_price,
       SUM(stock_quantity)      AS units_in_stock
FROM products
GROUP BY category
ORDER BY avg_price DESC;

-- Q09. Cities with at least 10 customers.
SELECT city, COUNT(*) AS customers
FROM customers
GROUP BY city
HAVING COUNT(*) >= 10
ORDER BY customers DESC;

-- Q10. Products with at least 30 units sold on completed orders.
SELECT p.product_id,
       p.product_name,
       SUM(od.quantity) AS units_sold
FROM order_details AS od
JOIN orders   AS o ON o.order_id = od.order_id
JOIN products AS p ON p.product_id = od.product_id
WHERE o.order_status = 'Completed'
GROUP BY p.product_id, p.product_name
HAVING SUM(od.quantity) >= 30
ORDER BY units_sold DESC;


-- ===========================================================================
-- C. JOINS (INNER AND LEFT)
-- ===========================================================================

-- Q11. The 15 most recent orders with the customer who placed them (INNER JOIN).
SELECT o.order_id, o.order_date, o.order_status,
       CONCAT(c.first_name, ' ', c.last_name) AS customer,
       c.city
FROM orders AS o
JOIN customers AS c ON c.customer_id = o.customer_id
ORDER BY o.order_date DESC, o.order_id DESC
LIMIT 15;

-- Q12. Line items for a single order, with line totals (order 3 as an example).
SELECT od.order_detail_id, p.product_name, p.category,
       od.quantity, od.unit_price,
       od.quantity * od.unit_price AS line_total
FROM order_details AS od
JOIN products AS p ON p.product_id = od.product_id
WHERE od.order_id = 3
ORDER BY od.order_detail_id;

-- Q13. Customers who have never placed an order (LEFT JOIN ... IS NULL).
SELECT c.customer_id, c.first_name, c.last_name, c.city, c.registration_date
FROM customers AS c
LEFT JOIN orders AS o ON o.customer_id = c.customer_id
WHERE o.order_id IS NULL
ORDER BY c.registration_date;

-- Q14. Products that have never been sold.
SELECT p.product_id, p.product_name, p.category, p.price, p.stock_quantity
FROM products AS p
LEFT JOIN order_details AS od ON od.product_id = p.product_id
WHERE od.order_detail_id IS NULL
ORDER BY p.category, p.product_name;


-- ===========================================================================
-- D. REVENUE AND BUSINESS PERFORMANCE
-- ===========================================================================

-- Q15. Headline figures: revenue, completed orders, buying customers and
--      average order value.
SELECT COUNT(DISTINCT o.order_id)    AS completed_orders,
       COUNT(DISTINCT o.customer_id) AS buying_customers,
       SUM(od.quantity * od.unit_price) AS revenue,
       ROUND(SUM(od.quantity * od.unit_price) / COUNT(DISTINCT o.order_id), 2) AS avg_order_value
FROM orders AS o
JOIN order_details AS od ON od.order_id = o.order_id
WHERE o.order_status = 'Completed';

-- Q16. Revenue by category and each category's share of the total.
SELECT p.category,
       SUM(od.quantity)                 AS units_sold,
       SUM(od.quantity * od.unit_price) AS revenue,
       ROUND(100 * SUM(od.quantity * od.unit_price)
                 / SUM(SUM(od.quantity * od.unit_price)) OVER (), 1) AS pct_of_revenue
FROM order_details AS od
JOIN orders   AS o ON o.order_id = od.order_id
JOIN products AS p ON p.product_id = od.product_id
WHERE o.order_status = 'Completed'
GROUP BY p.category
ORDER BY revenue DESC;

-- Q17. Top 10 products by revenue.
SELECT p.product_name, p.category,
       SUM(od.quantity)                 AS units_sold,
       SUM(od.quantity * od.unit_price) AS revenue
FROM order_details AS od
JOIN orders   AS o ON o.order_id = od.order_id
JOIN products AS p ON p.product_id = od.product_id
WHERE o.order_status = 'Completed'
GROUP BY p.product_id, p.product_name, p.category
ORDER BY revenue DESC
LIMIT 10;

-- Q18. Monthly revenue and order count.
SELECT DATE_FORMAT(o.order_date, '%Y-%m')   AS order_month,
       COUNT(DISTINCT o.order_id)           AS orders,
       SUM(od.quantity * od.unit_price)     AS revenue
FROM orders AS o
JOIN order_details AS od ON od.order_id = o.order_id
WHERE o.order_status = 'Completed'
GROUP BY order_month
ORDER BY order_month;

-- Q19. Quarterly revenue.
SELECT YEAR(o.order_date)    AS order_year,
       QUARTER(o.order_date) AS order_quarter,
       COUNT(DISTINCT o.order_id)       AS orders,
       SUM(od.quantity * od.unit_price) AS revenue
FROM orders AS o
JOIN order_details AS od ON od.order_id = o.order_id
WHERE o.order_status = 'Completed'
GROUP BY order_year, order_quarter
ORDER BY order_year, order_quarter;

-- Q20. Sales by customer city: orders, customers, revenue and revenue per
--      buying customer.
SELECT c.city,
       COUNT(DISTINCT o.order_id)    AS orders,
       COUNT(DISTINCT c.customer_id) AS buying_customers,
       SUM(od.quantity * od.unit_price) AS revenue,
       ROUND(SUM(od.quantity * od.unit_price) / COUNT(DISTINCT c.customer_id), 2) AS revenue_per_customer
FROM customers AS c
JOIN orders        AS o  ON o.customer_id = c.customer_id
JOIN order_details AS od ON od.order_id = o.order_id
WHERE o.order_status = 'Completed'
GROUP BY c.city
ORDER BY revenue DESC;

-- Q21. Order value by status, to show how much value sits outside revenue
--      (cancelled, returned) or is still in the pipeline (pending, shipped).
SELECT o.order_status,
       COUNT(DISTINCT o.order_id)       AS orders,
       SUM(od.quantity * od.unit_price) AS order_value
FROM orders AS o
JOIN order_details AS od ON od.order_id = o.order_id
GROUP BY o.order_status
ORDER BY order_value DESC;


-- ===========================================================================
-- E. SUBQUERIES
-- ===========================================================================

-- Q22. Products priced above the average price of their own category
--      (correlated subquery).
SELECT p.product_name, p.category, p.price
FROM products AS p
WHERE p.price > (SELECT AVG(p2.price)
                 FROM products AS p2
                 WHERE p2.category = p.category)
ORDER BY p.category, p.price DESC;

-- Q23. Completed orders worth more than the average completed order
--      (subquery in HAVING).
SELECT o.order_id, o.order_date,
       SUM(od.quantity * od.unit_price) AS order_value
FROM orders AS o
JOIN order_details AS od ON od.order_id = o.order_id
WHERE o.order_status = 'Completed'
GROUP BY o.order_id, o.order_date
HAVING SUM(od.quantity * od.unit_price) > (
        SELECT AVG(t.order_value)
        FROM (SELECT SUM(od2.quantity * od2.unit_price) AS order_value
              FROM order_details AS od2
              JOIN orders AS o2 ON o2.order_id = od2.order_id
              WHERE o2.order_status = 'Completed'
              GROUP BY od2.order_id) AS t)
ORDER BY order_value DESC
LIMIT 15;

-- Q24. Customers who have bought from both Electronics and Grocery (EXISTS).
SELECT c.customer_id, c.first_name, c.last_name, c.city
FROM customers AS c
WHERE EXISTS (SELECT 1
              FROM orders o
              JOIN order_details od ON od.order_id = o.order_id
              JOIN products p ON p.product_id = od.product_id
              WHERE o.customer_id = c.customer_id
                AND o.order_status = 'Completed'
                AND p.category = 'Electronics')
  AND EXISTS (SELECT 1
              FROM orders o
              JOIN order_details od ON od.order_id = o.order_id
              JOIN products p ON p.product_id = od.product_id
              WHERE o.customer_id = c.customer_id
                AND o.order_status = 'Completed'
                AND p.category = 'Grocery')
ORDER BY c.last_name, c.first_name;

-- Q25. Products that sold in 2025 but have had no completed sale in 2026
--      (NOT EXISTS).
SELECT p.product_id, p.product_name, p.category
FROM products AS p
WHERE EXISTS (SELECT 1
              FROM order_details od
              JOIN orders o ON o.order_id = od.order_id
              WHERE od.product_id = p.product_id
                AND o.order_status = 'Completed'
                AND YEAR(o.order_date) = 2025)
  AND NOT EXISTS (SELECT 1
                  FROM order_details od
                  JOIN orders o ON o.order_id = od.order_id
                  WHERE od.product_id = p.product_id
                    AND o.order_status = 'Completed'
                    AND YEAR(o.order_date) = 2026)
ORDER BY p.category, p.product_name;


-- ===========================================================================
-- F. COMMON TABLE EXPRESSIONS
-- ===========================================================================

-- Q26. Customer segments by lifetime spend, with the size and revenue of each.
WITH customer_spend AS (
    SELECT c.customer_id,
           SUM(od.quantity * od.unit_price) AS total_spent
    FROM customers AS c
    JOIN orders        AS o  ON o.customer_id = c.customer_id
    JOIN order_details AS od ON od.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY c.customer_id
),
segmented AS (
    SELECT customer_id, total_spent,
           CASE WHEN total_spent >= 80000 THEN '1 - High (80k+)'
                WHEN total_spent >= 30000 THEN '2 - Medium (30k-80k)'
                ELSE '3 - Low (under 30k)'
           END AS segment
    FROM customer_spend
)
SELECT segment,
       COUNT(*)                    AS customers,
       SUM(total_spent)            AS revenue,
       ROUND(AVG(total_spent), 2)  AS avg_spend
FROM segmented
GROUP BY segment
ORDER BY segment;

-- Q27. One-time versus repeat customers (completed orders only).
WITH orders_per_customer AS (
    SELECT customer_id, COUNT(*) AS completed_orders
    FROM orders
    WHERE order_status = 'Completed'
    GROUP BY customer_id
)
SELECT CASE WHEN completed_orders = 1 THEN 'One-time' ELSE 'Repeat' END AS customer_type,
       COUNT(*)                         AS customers,
       SUM(completed_orders)            AS orders,
       ROUND(AVG(completed_orders), 2)  AS avg_orders_per_customer
FROM orders_per_customer
GROUP BY customer_type
ORDER BY customer_type DESC;

-- Q28. Revenue by category for each half-year (conditional aggregation).
WITH line_revenue AS (
    SELECT p.category,
           o.order_date,
           od.quantity * od.unit_price AS line_total
    FROM order_details AS od
    JOIN orders   AS o ON o.order_id = od.order_id
    JOIN products AS p ON p.product_id = od.product_id
    WHERE o.order_status = 'Completed'
)
SELECT category,
       SUM(CASE WHEN order_date BETWEEN '2025-01-01' AND '2025-06-30' THEN line_total ELSE 0 END) AS h1_2025,
       SUM(CASE WHEN order_date BETWEEN '2025-07-01' AND '2025-12-31' THEN line_total ELSE 0 END) AS h2_2025,
       SUM(CASE WHEN order_date BETWEEN '2026-01-01' AND '2026-06-30' THEN line_total ELSE 0 END) AS h1_2026
FROM line_revenue
GROUP BY category
ORDER BY category;

-- Q29. Average order value by city, compared with the overall average.
WITH order_totals AS (
    SELECT o.order_id, o.customer_id,
           SUM(od.quantity * od.unit_price) AS order_value
    FROM orders AS o
    JOIN order_details AS od ON od.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY o.order_id, o.customer_id
)
SELECT c.city,
       COUNT(*)                       AS orders,
       ROUND(AVG(t.order_value), 2)   AS avg_order_value,
       ROUND(AVG(t.order_value) - (SELECT AVG(order_value) FROM order_totals), 2) AS diff_from_overall
FROM order_totals AS t
JOIN customers AS c ON c.customer_id = t.customer_id
GROUP BY c.city
HAVING COUNT(*) >= 5
ORDER BY avg_order_value DESC;


-- ===========================================================================
-- G. WINDOW FUNCTIONS
-- ===========================================================================

-- Q30. Top three products by revenue within each category (RANK).
WITH product_revenue AS (
    SELECT p.category, p.product_name,
           SUM(od.quantity * od.unit_price) AS revenue
    FROM order_details AS od
    JOIN orders   AS o ON o.order_id = od.order_id
    JOIN products AS p ON p.product_id = od.product_id
    WHERE o.order_status = 'Completed'
    GROUP BY p.product_id, p.category, p.product_name
),
ranked AS (
    SELECT category, product_name, revenue,
           RANK() OVER (PARTITION BY category ORDER BY revenue DESC) AS rank_in_category
    FROM product_revenue
)
SELECT category, rank_in_category, product_name, revenue
FROM ranked
WHERE rank_in_category <= 3
ORDER BY category, rank_in_category;

-- Q31. Monthly revenue with a running total (SUM OVER).
WITH monthly AS (
    SELECT DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
           SUM(od.quantity * od.unit_price)   AS revenue
    FROM orders AS o
    JOIN order_details AS od ON od.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY order_month
)
SELECT order_month, revenue,
       SUM(revenue) OVER (ORDER BY order_month) AS cumulative_revenue
FROM monthly
ORDER BY order_month;

-- Q32. Month-over-month revenue change (LAG).
WITH monthly AS (
    SELECT DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
           SUM(od.quantity * od.unit_price)   AS revenue
    FROM orders AS o
    JOIN order_details AS od ON od.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY order_month
)
SELECT order_month, revenue,
       LAG(revenue) OVER (ORDER BY order_month) AS previous_month,
       ROUND(100 * (revenue - LAG(revenue) OVER (ORDER BY order_month))
                 / LAG(revenue) OVER (ORDER BY order_month), 1) AS pct_change
FROM monthly
ORDER BY order_month;

-- Q33. Three-month moving average of revenue.
WITH monthly AS (
    SELECT DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
           SUM(od.quantity * od.unit_price)   AS revenue
    FROM orders AS o
    JOIN order_details AS od ON od.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY order_month
)
SELECT order_month, revenue,
       ROUND(AVG(revenue) OVER (ORDER BY order_month
                                ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS moving_avg_3m
FROM monthly
ORDER BY order_month;

-- Q34. Each customer's orders in sequence, with days since the previous order
--      (ROW_NUMBER and LAG). Limited to customers 1 to 10 to keep the output short.
SELECT customer_id, order_id, order_date,
       ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_date, order_id) AS order_number,
       DATEDIFF(order_date,
                LAG(order_date) OVER (PARTITION BY customer_id ORDER BY order_date, order_id)) AS days_since_previous
FROM orders
WHERE customer_id BETWEEN 1 AND 10
ORDER BY customer_id, order_number;

-- Q35. Customers split into spend quartiles (NTILE). Quartile 1 is the top 25%.
WITH customer_spend AS (
    SELECT o.customer_id,
           SUM(od.quantity * od.unit_price) AS total_spent
    FROM orders AS o
    JOIN order_details AS od ON od.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY o.customer_id
),
quartiled AS (
    SELECT customer_id, total_spent,
           NTILE(4) OVER (ORDER BY total_spent DESC) AS spend_quartile
    FROM customer_spend
)
SELECT spend_quartile,
       COUNT(*)         AS customers,
       MIN(total_spent) AS min_spent,
       MAX(total_spent) AS max_spent,
       SUM(total_spent) AS revenue
FROM quartiled
GROUP BY spend_quartile
ORDER BY spend_quartile;


-- ===========================================================================
-- H. DATE-BASED AND CUSTOMER ANALYSIS
-- ===========================================================================

-- Q36. Revenue by day of the week.
SELECT DAYNAME(o.order_date)              AS weekday,
       COUNT(DISTINCT o.order_id)         AS orders,
       SUM(od.quantity * od.unit_price)   AS revenue
FROM orders AS o
JOIN order_details AS od ON od.order_id = o.order_id
WHERE o.order_status = 'Completed'
GROUP BY WEEKDAY(o.order_date), weekday
ORDER BY WEEKDAY(o.order_date);

-- Q37. How long customers take to place their first order after registering.
WITH first_orders AS (
    SELECT customer_id, MIN(order_date) AS first_order_date
    FROM orders
    GROUP BY customer_id
)
SELECT COUNT(*)                                                  AS customers_with_orders,
       ROUND(AVG(DATEDIFF(f.first_order_date, c.registration_date)), 1) AS avg_days_to_first_order,
       MIN(DATEDIFF(f.first_order_date, c.registration_date))    AS min_days,
       MAX(DATEDIFF(f.first_order_date, c.registration_date))    AS max_days
FROM customers AS c
JOIN first_orders AS f ON f.customer_id = c.customer_id;

-- Q38. Cancellation and return rate by month.
SELECT DATE_FORMAT(order_date, '%Y-%m') AS order_month,
       COUNT(*)                                          AS orders,
       SUM(order_status = 'Cancelled')                   AS cancelled,
       SUM(order_status = 'Returned')                    AS returned,
       ROUND(100 * SUM(order_status IN ('Cancelled', 'Returned')) / COUNT(*), 1) AS pct_cancelled_or_returned
FROM orders
GROUP BY order_month
ORDER BY order_month;

-- Q39. Registration cohorts: how many customers registered each month and how
--      many of them have placed at least one order.
SELECT DATE_FORMAT(c.registration_date, '%Y-%m') AS registration_month,
       COUNT(DISTINCT c.customer_id)             AS registered,
       COUNT(DISTINCT o.customer_id)             AS placed_an_order,
       ROUND(100 * COUNT(DISTINCT o.customer_id) / COUNT(DISTINCT c.customer_id), 1) AS pct_converted
FROM customers AS c
LEFT JOIN orders AS o ON o.customer_id = c.customer_id
GROUP BY registration_month
ORDER BY registration_month;

-- Q40. Products most often bought together (self-join on order_details).
SELECT p1.product_name AS product_a,
       p2.product_name AS product_b,
       COUNT(*)        AS orders_together
FROM order_details AS a
JOIN order_details AS b  ON b.order_id = a.order_id AND a.product_id < b.product_id
JOIN products      AS p1 ON p1.product_id = a.product_id
JOIN products      AS p2 ON p2.product_id = b.product_id
GROUP BY a.product_id, b.product_id, p1.product_name, p2.product_name
HAVING COUNT(*) >= 2
ORDER BY orders_together DESC, product_a, product_b
LIMIT 10;

-- Q41. Stock cover: the ten products with the fewest days of stock left, based
--      on units sold over the 90 days up to the latest order date in the data
--      (Completed, Shipped and Pending orders count as demand).
WITH recent_sales AS (
    SELECT od.product_id, SUM(od.quantity) AS units_last_90_days
    FROM order_details AS od
    JOIN orders AS o ON o.order_id = od.order_id
    WHERE o.order_status IN ('Completed', 'Shipped', 'Pending')
      AND o.order_date > DATE_SUB((SELECT MAX(order_date) FROM orders), INTERVAL 90 DAY)
    GROUP BY od.product_id
)
SELECT p.product_id, p.product_name, p.stock_quantity,
       COALESCE(r.units_last_90_days, 0) AS units_last_90_days,
       ROUND(p.stock_quantity / NULLIF(r.units_last_90_days, 0) * 90) AS days_of_stock_left
FROM products AS p
LEFT JOIN recent_sales AS r ON r.product_id = p.product_id
WHERE r.units_last_90_days IS NOT NULL
ORDER BY days_of_stock_left, p.product_name
LIMIT 10;
