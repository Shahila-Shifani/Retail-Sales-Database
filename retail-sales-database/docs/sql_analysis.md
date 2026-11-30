# SQL analysis

This document walks through `sql/04_business_queries.sql` (41 queries) and shows the output of a selection of them. Every figure below was produced by running the queries against the sample database on MySQL 8.0.46; nothing here is estimated.

One caveat applies to all of it: the sample data is generated (see `scripts/generate_sample_data.py`), so the patterns in the results come from the rules in the generator, for example extra order volume weighted towards April, November and December. They are good for checking that the queries work, not for drawing business conclusions.

## Definitions used by the queries

- **Line total** is `quantity * unit_price` on `order_details`.
- **Revenue** is the sum of line totals on orders with status `Completed`. Cancelled and Returned orders are excluded. Pending and Shipped orders are treated as pipeline and are not counted as revenue yet.
- "Latest date" in time-based queries is `MAX(order_date)` from the data, not `CURRENT_DATE`, so results are the same whenever the script is run. The sample data ends on 2026-06-29.

## Query index

| # | What it answers |
|---|---|
| Q01 | The ten earliest registered customers. |
| Q02 | Electronics priced above LKR 5,000, most expensive first. |
| Q03 | Colombo and Kandy customers who registered during 2025. |
| Q04 | Products running low on stock (fewer than 30 units). |
| Q05 | Orders that are still open (Pending or Shipped), oldest first. |
| Q06 | Customer count by city. |
| Q07 | Orders by status, with each status as a share of all orders. |
| Q08 | Price range and stock on hand per category. |
| Q09 | Cities with at least 10 customers. |
| Q10 | Products with at least 30 units sold on completed orders. |
| Q11 | The 15 most recent orders with the customer who placed them (INNER JOIN). |
| Q12 | Line items for a single order, with line totals (order 3 as an example). |
| Q13 | Customers who have never placed an order (LEFT JOIN ... IS NULL). |
| Q14 | Products that have never been sold. |
| Q15 | Headline figures: revenue, completed orders, buying customers and average order value. |
| Q16 | Revenue by category and each category's share of the total. |
| Q17 | Top 10 products by revenue. |
| Q18 | Monthly revenue and order count. |
| Q19 | Quarterly revenue. |
| Q20 | Sales by customer city: orders, customers, revenue and revenue per buying customer. |
| Q21 | Order value by status, to show how much value sits outside revenue (cancelled, returned) or is still in the pipeline (pending, shipped). |
| Q22 | Products priced above the average price of their own category (correlated subquery). |
| Q23 | Completed orders worth more than the average completed order (subquery in HAVING). |
| Q24 | Customers who have bought from both Electronics and Grocery (EXISTS). |
| Q25 | Products that sold in 2025 but have had no completed sale in 2026 (NOT EXISTS). |
| Q26 | Customer segments by lifetime spend, with the size and revenue of each. |
| Q27 | One-time versus repeat customers (completed orders only). |
| Q28 | Revenue by category for each half-year (conditional aggregation). |
| Q29 | Average order value by city, compared with the overall average. |
| Q30 | Top three products by revenue within each category (RANK). |
| Q31 | Monthly revenue with a running total (SUM OVER). |
| Q32 | Month-over-month revenue change (LAG). |
| Q33 | Three-month moving average of revenue. |
| Q34 | Each customer's orders in sequence, with days since the previous order (ROW_NUMBER and LAG). Limited to customers 1 to 10 to keep the output short. |
| Q35 | Customers split into spend quartiles (NTILE). Quartile 1 is the top 25%. |
| Q36 | Revenue by day of the week. |
| Q37 | How long customers take to place their first order after registering. |
| Q38 | Cancellation and return rate by month. |
| Q39 | Registration cohorts: how many customers registered each month and how many of them have placed at least one order. |
| Q40 | Products most often bought together (self-join on order_details). |
| Q41 | Stock cover: the ten products with the fewest days of stock left, based on units sold over the 90 days up to the latest order date in the data (Completed, Shipped and Pending orders count as demand). |

## Selected results

### Headline figures (Q15)

| completed_orders | buying_customers | revenue | avg_order_value |
|---|---|---|---|
| 263 | 122 | 3,623,345.50 | 13,776.98 |

About 77% of orders are completed (Q07), so revenue is computed on 263 of the 340 orders.

### Revenue by category (Q16)

| category | units_sold | revenue | pct_of_revenue |
|---|---|---|---|
| Electronics | 142 | 1,123,819.50 | 31.0 |
| Home & Kitchen | 138 | 755,905.00 | 20.9 |
| Fashion | 146 | 647,625.00 | 17.9 |
| Sports & Outdoors | 72 | 513,012.50 | 14.2 |
| Grocery | 205 | 316,705.50 | 8.7 |
| Stationery & Office | 154 | 266,278.00 | 7.3 |

Electronics brings in the most revenue, while Grocery sells the most units (205) but contributes under 9% of revenue because the items are cheap. The same effect shows in Q17: the top product by revenue is the 27-inch Monitor with only 5 units sold.

### Monthly revenue (Q18)

| order_month | orders | revenue |
|---|---|---|
| 2025-01 | 16 | 264,510.50 |
| 2025-02 | 15 | 237,395.50 |
| 2025-03 | 19 | 337,096.00 |
| 2025-04 | 17 | 256,815.00 |
| 2025-05 | 12 | 184,887.50 |
| 2025-06 | 14 | 153,240.00 |
| 2025-07 | 15 | 155,680.00 |
| 2025-08 | 13 | 240,820.50 |
| 2025-09 | 15 | 155,704.00 |
| 2025-10 | 20 | 235,945.50 |
| 2025-11 | 14 | 134,621.50 |
| 2025-12 | 26 | 400,483.50 |
| 2026-01 | 11 | 105,380.00 |
| 2026-02 | 15 | 175,020.00 |
| 2026-03 | 14 | 140,121.00 |
| 2026-04 | 17 | 249,073.50 |
| 2026-05 | 9 | 154,551.50 |
| 2026-06 | 1 | 42,000.00 |

The last row (2026-06) is a partial month: the data stops on 2026-06-29 and most of June's orders are still Pending, Shipped or were cancelled, so only one is Completed. It should not be compared with earlier months. Q31 to Q33 build the running total, month-over-month change and moving average on top of this same monthly summary, and they inherit the same caveat for the final month.

### Order value by status (Q21)

| order_status | orders | order_value |
|---|---|---|
| Completed | 263 | 3,623,345.50 |
| Cancelled | 45 | 550,111.00 |
| Returned | 20 | 284,177.50 |
| Pending | 8 | 66,047.00 |
| Shipped | 4 | 19,537.50 |

Cancelled orders represent LKR 550,111.00 of order value and Returned a further 284,177.50, compared with 3,623,345.50 that was completed. Q38 breaks the cancelled and returned share down by month.

### Sales by city (Q20)

| city | orders | buying_customers | revenue | revenue_per_customer |
|---|---|---|---|---|
| Colombo | 65 | 35 | 901,697.50 | 25,762.79 |
| Gampaha | 35 | 9 | 586,809.00 | 65,201.00 |
| Galle | 22 | 10 | 403,853.00 | 40,385.30 |
| Kandy | 25 | 13 | 370,786.50 | 28,522.04 |
| Kalutara | 19 | 10 | 231,255.50 | 23,125.55 |
| Negombo | 16 | 6 | 212,465.00 | 35,410.83 |
| Jaffna | 12 | 7 | 193,223.50 | 27,603.36 |
| Matara | 17 | 6 | 175,873.00 | 29,312.17 |
| Kurunegala | 15 | 7 | 157,385.00 | 22,483.57 |
| Trincomalee | 11 | 4 | 98,625.00 | 24,656.25 |
| Batticaloa | 9 | 5 | 97,542.50 | 19,508.50 |
| Ratnapura | 7 | 4 | 81,125.00 | 20,281.25 |
| Anuradhapura | 7 | 4 | 70,925.00 | 17,731.25 |
| Nuwara Eliya | 3 | 2 | 41,780.00 | 20,890.00 |

Colombo has the highest revenue and the most buying customers. Revenue per customer is highest in Gampaha, but that rests on 9 buying customers, so a few large orders are enough to move it. Q29 applies a minimum order count (5) for a similar reason.

### One-time and repeat customers (Q27)

| customer_type | customers | orders | avg_orders_per_customer |
|---|---|---|---|
| Repeat | 75 | 216 | 2.88 |
| One-time | 47 | 47 | 1.00 |

### Customer segments by lifetime spend (Q26)

| segment | customers | revenue | avg_spend |
|---|---|---|---|
| 1 - High (80k+) | 8 | 846,065.00 | 105,758.13 |
| 2 - Medium (30k-80k) | 37 | 1,798,206.00 | 48,600.16 |
| 3 - Low (under 30k) | 77 | 979,074.50 | 12,715.25 |

The segment thresholds (80,000 and 30,000 LKR) were picked by looking at the spread of spend in this dataset. They would need revisiting for real data. Q35 gives the same view using NTILE quartiles instead of fixed thresholds, which adapts to the data automatically.

## Notes on specific techniques

- **Window functions** (Q16, Q30 to Q35): `RANK()` partitioned by category for the top-three products, `SUM() OVER` for the running total, `LAG()` for month-over-month change and for days between a customer's orders, `NTILE(4)` for spend quartiles, and a `ROWS BETWEEN 2 PRECEDING AND CURRENT ROW` frame for the moving average. Q16 nests a window function over an aggregate (`SUM(SUM(...)) OVER ()`) to get each category's share of total revenue.
- **CTEs** (Q26 to Q30 and others) are used where a result needs two aggregation steps, for example order totals first and city averages second. They also keep the revenue definition in one place per query.
- **Conditional aggregation** (Q28) produces the half-year columns without a pivot.
- **Correlated subqueries and EXISTS** (Q22, Q24, Q25) cover "above their own group's average", "bought from both categories" and "sold last year but not this year".
- **Self-join** (Q40) finds product pairs that appear on the same order using `a.product_id < b.product_id` so each pair is counted once. With about 770 order lines the counts are small (the most common pair appears on 5 orders), so this is a demonstration of the technique more than a finding.
- **Reproducibility**: Q41 measures the last 90 days from `MAX(order_date)`, not today's date.
