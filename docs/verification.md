# Verification results

Everything below comes from running the scripts in this repository against a real MySQL server. Nothing is simulated or estimated.

**Environment:** MySQL Community Server 8.0.46 (Ubuntu 24.04 package), command-line client, run as the `root` user on a fresh instance. The queries were also run one statement at a time through a Python client (PyMySQL) to get a pass/fail and row count for each. I did not use MySQL Workbench, so there are no Workbench screenshots in `screenshots/`.

**What was not tested:** other MySQL 8.x minor versions, MySQL 5.7 (not supported, see the README), MariaDB, and Windows or macOS clients.

## 1. Build from scratch

The database was dropped and then built by running the scripts in order:

```
01_create_database.sql      OK
02_create_tables.sql        OK
03_insert_sample_data.sql   OK
```

The same three scripts also ran correctly through a single client session using `source`, which is how MySQL Workbench's script runner executes them.

## 2. Row counts

```
+---------------+-----------+
| table_name    | row_count |
+---------------+-----------+
| customers     |       160 |
| products      |        45 |
| orders        |       340 |
| order_details |       769 |
+---------------+-----------+
```

Requirements were at least 150 customers, 40 products, 300 orders and 600 order details.

Variety in the data:

```
+--------+------------+----------+-------------+------------+
| cities | categories | statuses | first_order | last_order |
+--------+------------+----------+-------------+------------+
|     14 |          6 |        5 | 2025-01-02  | 2026-06-29 |
+--------+------------+----------+-------------+------------+
```

## 3. Foreign keys and referential integrity

```
+---------------+--------------------------+------------------+-------------+-------------+
| TABLE_NAME    | CONSTRAINT_NAME          | references_table | DELETE_RULE | UPDATE_RULE |
+---------------+--------------------------+------------------+-------------+-------------+
| order_details | fk_order_details_order   | orders           | CASCADE     | CASCADE     |
| order_details | fk_order_details_product | products         | RESTRICT    | CASCADE     |
| orders        | fk_orders_customer       | customers        | RESTRICT    | CASCADE     |
+---------------+--------------------------+------------------+-------------+-------------+
```

A direct orphan check on the loaded data:

```
+-------------------------------+---+
| check_name                    | n |
+-------------------------------+---+
| orders without valid customer | 0 |
| lines without valid order     | 0 |
| lines without valid product   | 0 |
+-------------------------------+---+
```

## 4. Reproducibility

`scripts/generate_sample_data.py` was run twice and produced byte-identical output (identical MD5 hash of `03_insert_sample_data.sql`), so the sample data is reproducible from the fixed seed.

## 5. Business queries (04_business_queries.sql)

All 41 queries (Q01 to Q41) were executed individually: 41 completed without error and none failed. Several were changed during development because the first version returned an empty or uninformative result (Q10, Q12, Q41). The version in the repository is the one that was run. The whole file also runs cleanly in one pass through the `mysql` client. Selected results are in `docs/sql_analysis.md`.

## 6. Data quality checks (05_data_quality_checks.sql)

All 20 statements (the DQ00 summary plus DQ01 to DQ19) ran without error. On the clean sample data the summary reports:

```
+----------+-----------+--------------------------------------------------------------------+--------+
| check_id | severity  | check_name                                                         | issues |
+----------+-----------+--------------------------------------------------------------------+--------+
| DQ01     | INTEGRITY | Duplicate customer emails (case/whitespace-insensitive)            |      0 |
| DQ02     | WARNING   | Possible duplicate customers (same name and city, different email) |      0 |
| DQ03     | INTEGRITY | Duplicate product names (case/whitespace-insensitive)              |      0 |
| DQ04     | INTEGRITY | Customers with blank or malformed fields                           |      0 |
| DQ05     | INTEGRITY | Products with blank name/category or non-positive price            |      0 |
| DQ06     | INTEGRITY | Orders pointing at a missing customer                              |      0 |
| DQ07     | INTEGRITY | Order lines pointing at a missing order or product                 |      0 |
| DQ08     | INTEGRITY | Orders with no order lines                                         |      0 |
| DQ09     | INTEGRITY | Order lines with non-positive quantity or price                    |      0 |
| DQ10     | INTEGRITY | Order lines charged above the current list price                   |      0 |
| DQ11     | WARNING   | Order lines discounted by more than 30% from list price            |      0 |
| DQ12     | INTEGRITY | Orders placed before the customer registered                       |      0 |
| DQ13     | INTEGRITY | Dates in the future (orders or registrations)                      |      0 |
| DQ14     | INTEGRITY | Order status outside the allowed list                              |      0 |
| DQ15     | WARNING   | Pending orders more than 14 days older than the latest order       |      5 |
| DQ16     | WARNING   | City names spelled more than one way                               |      0 |
| DQ17     | WARNING   | Customers who have never placed an order                           |     22 |
| DQ18     | WARNING   | Products that have never been sold                                 |      2 |
| DQ19     | WARNING   | Products out of stock                                              |      1 |
+----------+-----------+--------------------------------------------------------------------+--------+
```

Every INTEGRITY check returns 0, as expected for data that passed through the constraints. The WARNING rows with non-zero counts are informational: 5 old Pending orders, 22 customers who registered but never ordered, 2 products never sold, and 1 product out of stock. These come from how the sample data was built and are not errors.

### Do the checks actually detect problems?

A check that returns 0 on clean data proves little on its own. `tests/inject_faults.sql` builds a scratch copy of the database, removes the constraints that would reject bad rows, and inserts deliberately faulty records. The checks were then run against that copy. This test found one real bug in my own work: the first version of DQ16 (inconsistent city spelling) returned 0 on the faulty data because the database collation is case-insensitive, so `Galle` and `galle` compared as equal. DQ16 was rewritten to compare with a case-sensitive collation, and after the fix it reports the injected `galle` / `Galle` pair. The detail queries DQ01 to DQ19 were also run against the faulty copy and all executed without error.

The final run of `tests/run_tests.sh` is reproduced in section 7.

On the faulty copy, every check that was seeded with a fault reported it (DQ01 to DQ14 and DQ16; DQ15 was not seeded and reports existing Pending orders). Some counts differ from what you might expect from the number of rows injected, and that is explained by the injected rows themselves:

- DQ04 is 2 because the DQ01 test row has a trailing space in its email, which also fails the email pattern.
- DQ11 is 4 because three of the rows injected for other checks also happen to be priced far below list.
- DQ15 rises from 5 to 8 because an injected future-dated order moves the "latest order date" the check measures against.
- DQ17 and DQ18 rise to 24 and 4 because the injected customers and products have no orders.

## 7. Constraint tests and fault injection (tests/run_tests.sh)

Output of the final run:

```
=== 1. Constraint tests (every statement below should report an error) ===
ERROR 1062 (23000) at line 13: Duplicate entry 'lakshmi.liyanage@outlook.com' for key 'customers.uq_customers_email'
ERROR 3819 (HY000) at line 16: Check constraint 'chk_customers_email_format' is violated.
ERROR 3819 (HY000) at line 19: Check constraint 'chk_customers_city_not_blank' is violated.
ERROR 1048 (23000) at line 22: Column 'first_name' cannot be null
ERROR 1062 (23000) at line 25: Duplicate entry 'Wireless Mouse' for key 'products.uq_products_product_name'
ERROR 3819 (HY000) at line 28: Check constraint 'chk_products_price_positive' is violated.
ERROR 3819 (HY000) at line 31: Check constraint 'chk_products_price_positive' is violated.
ERROR 1264 (22003) at line 34: Out of range value for column 'stock_quantity' at row 1
ERROR 3819 (HY000) at line 37: Check constraint 'chk_orders_status' is violated.
ERROR 1452 (23000) at line 40: Cannot add or update a child row: a foreign key constraint fails (`retail_data_warehouse`.`orders`, CONSTRAINT `fk_orders_customer` ...)
ERROR 1452 (23000) at line 43: Cannot add or update a child row: a foreign key constraint fails (`retail_data_warehouse`.`order_details`, CONSTRAINT `fk_order_details_order` ...)
ERROR 1452 (23000) at line 46: Cannot add or update a child row: a foreign key constraint fails (`retail_data_warehouse`.`order_details`, CONSTRAINT `fk_order_details_product` ...)
ERROR 3819 (HY000) at line 49: Check constraint 'chk_order_details_quantity' is violated.
ERROR 3819 (HY000) at line 52: Check constraint 'chk_order_details_unit_price' is violated.
ERROR 1062 (23000) at line 55: Duplicate entry '3-39' for key 'order_details.uq_order_details_order_product'
ERROR 1451 (23000) at line 59: Cannot delete or update a parent row: a foreign key constraint fails (`retail_data_warehouse`.`orders`, CONSTRAINT `fk_orders_customer` ...)
ERROR 1451 (23000) at line 62: Cannot delete or update a parent row: a foreign key constraint fails (`retail_data_warehouse`.`order_details`, CONSTRAINT `fk_order_details_product` ...)
+---------------------+
| lines_before_delete |
+---------------------+
|                   5 |
+---------------------+
+--------------------+
| lines_after_delete |
+--------------------+
|                  0 |
+--------------------+
+-----------------------+
| orders_after_rollback |
+-----------------------+
|                   340 |
+-----------------------+
+----------------------------+
| order_lines_after_rollback |
+----------------------------+
|                        769 |
+----------------------------+

=== 2. Data quality fault injection on scratch database ===
--- DQ00 summary against the faulty copy ---
+----------+-----------+--------------------------------------------------------------------+--------+
| check_id | severity  | check_name                                                         | issues |
+----------+-----------+--------------------------------------------------------------------+--------+
| DQ01     | INTEGRITY | Duplicate customer emails (case/whitespace-insensitive)            |      1 |
| DQ02     | WARNING   | Possible duplicate customers (same name and city, different email) |      1 |
| DQ03     | INTEGRITY | Duplicate product names (case/whitespace-insensitive)              |      1 |
| DQ04     | INTEGRITY | Customers with blank or malformed fields                           |      2 |
| DQ05     | INTEGRITY | Products with blank name/category or non-positive price            |      1 |
| DQ06     | INTEGRITY | Orders pointing at a missing customer                              |      1 |
| DQ07     | INTEGRITY | Order lines pointing at a missing order or product                 |      2 |
| DQ08     | INTEGRITY | Orders with no order lines                                         |      1 |
| DQ09     | INTEGRITY | Order lines with non-positive quantity or price                    |      2 |
| DQ10     | INTEGRITY | Order lines charged above the current list price                   |      1 |
| DQ11     | WARNING   | Order lines discounted by more than 30% from list price            |      4 |
| DQ12     | INTEGRITY | Orders placed before the customer registered                       |      1 |
| DQ13     | INTEGRITY | Dates in the future (orders or registrations)                      |      1 |
| DQ14     | INTEGRITY | Order status outside the allowed list                              |      1 |
| DQ15     | WARNING   | Pending orders more than 14 days older than the latest order       |      8 |
| DQ16     | WARNING   | City names spelled more than one way                               |      1 |
| DQ17     | WARNING   | Customers who have never placed an order                           |     24 |
| DQ18     | WARNING   | Products that have never been sold                                 |      4 |
| DQ19     | WARNING   | Products out of stock                                              |      1 |
+----------+-----------+--------------------------------------------------------------------+--------+
```

In part 1, each of the 17 statements was written to fail and each one failed with the error number noted in the test file (duplicate keys 1062, check violations 3819, NULL 1048, out-of-range 1264, foreign key child 1452, foreign key parent 1451). The positive test confirmed that deleting an order cascades to its 5 lines, and the transaction rollback left the table counts unchanged at 340 orders and 769 lines.
