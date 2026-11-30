# Retail Sales Database (MySQL)

A relational database for a fictional retail business, built in MySQL 8. It covers customers, products, orders and order lines, with the constraints, sample data, analytical queries and data quality checks you would expect around a small transactional system. I built it as a SQL portfolio project, with later Python ETL and Power BI work in mind.

Prices are in Sri Lankan rupees (LKR), and customers are spread across 14 Sri Lankan cities. The data is generated, not real.

## What is in the repository

```
retail-sales-database/
    sql/
        01_create_database.sql     creates retail_data_warehouse
        02_create_tables.sql       four tables with keys, checks and indexes
        03_insert_sample_data.sql  160 customers, 45 products, 340 orders, 769 order lines
        04_business_queries.sql    41 analytical queries
        05_data_quality_checks.sql 19 checks plus a summary query
    diagrams/
        erd.mmd                    Mermaid ER diagram source
    docs/
        database_design.md         relationships, design decisions, normalization
        data_dictionary.md         every column, key, index and constraint
        sql_analysis.md            query index and selected results
        verification.md            what was run and what it returned
    scripts/
        generate_sample_data.py    seeded generator for 03_insert_sample_data.sql
    tests/
        constraint_tests.sql       statements that must be rejected
        inject_faults.sql          bad rows for testing the data quality checks
        run_tests.sh               runs both tests
    screenshots/                   empty, see "Screenshots" below
    README.md
    .gitignore
```

## Requirements

- MySQL 8.0.16 or later. Earlier 8.0 releases and MySQL 5.7 parse `CHECK` constraints but do not enforce them, and 5.7 does not support the window functions or CTEs used in the queries.
- The `mysql` command-line client or MySQL Workbench.
- Python 3 is only needed if you want to regenerate the sample data. It uses the standard library only.

## Running it

From the project root, with the `mysql` client:

```
mysql -u root -p < sql/01_create_database.sql
mysql -u root -p < sql/02_create_tables.sql
mysql -u root -p < sql/03_insert_sample_data.sql
mysql -u root -p retail_data_warehouse < sql/04_business_queries.sql
mysql -u root -p retail_data_warehouse < sql/05_data_quality_checks.sql
```

In MySQL Workbench, open each script with File > Open SQL Script and run them in the same order. For the query files it is easier to run one statement at a time (place the cursor in a query and press Ctrl+Enter) than to run the whole file, because running everything returns 41 result sets.

Running `02_create_tables.sql` again drops and recreates the tables, so use it to reset the database; `03_insert_sample_data.sql` will fail on duplicate keys if run twice without a reset.

To check the constraints and the data quality checks:

```
bash tests/run_tests.sh -u root -p
```

The script calls `mysql` several times, so with `-p` it will ask for the password each time. A `~/.my.cnf` file or `mysql_config_editor` login path avoids that. The test script creates and drops a scratch database called `retail_dq_scratch` and does not change `retail_data_warehouse`.

## The schema

Four tables: `customers`, `products`, `orders` and `order_details` (the brief called it `OrderDetails`; I used snake case throughout). Orders belong to customers, and `order_details` links orders to products with a quantity and the price actually charged.

- Primary keys on every table, three foreign keys, three unique keys (customer email, product name, and product-per-order).
- `NOT NULL` on every column, `CHECK` constraints for positive prices and quantities, a valid email pattern, non-blank text and the five allowed order statuses.
- Seven secondary indexes on the columns the queries filter and group by.

The ER diagram, the reasoning behind the main decisions and the normalization notes are in [docs/database_design.md](docs/database_design.md). Column-level detail is in [docs/data_dictionary.md](docs/data_dictionary.md).

## Sample data

| Table | Rows |
|---|---|
| customers | 160 |
| products | 45 |
| orders | 340 |
| order_details | 769 |

Customers are in 14 cities and products in 6 categories. Order dates run from January 2025 to June 2026 and cover all five statuses (Completed, Cancelled, Returned, Pending, Shipped). Only recent orders can still be Pending or Shipped, and no order is dated before its customer registered. About one line in eight is sold below list price. A group of customers have registered but not ordered, and two products have never sold, so the LEFT JOIN queries have something to find.

The data comes from `scripts/generate_sample_data.py` with a fixed random seed. Running it again produces an identical `03_insert_sample_data.sql`, and you can change the volumes at the top of the script.

## Queries

`04_business_queries.sql` has 41 queries, grouped as:

- Basic retrieval, filtering and sorting (Q01 to Q05)
- GROUP BY and HAVING (Q06 to Q10)
- INNER and LEFT joins (Q11 to Q14)
- Revenue, category, product, monthly, quarterly and city analysis (Q15 to Q21)
- Subqueries, including correlated and EXISTS (Q22 to Q25)
- CTEs (Q26 to Q29)
- Window functions: RANK, running totals, LAG, moving average, NTILE (Q30 to Q35)
- Date analysis, cancellation rates, registration cohorts, products bought together and stock cover (Q36 to Q41)

Revenue throughout means line totals on Completed orders. [docs/sql_analysis.md](docs/sql_analysis.md) lists every query and shows output for some of them.

## Data quality checks

`05_data_quality_checks.sql` starts with a summary query (DQ00) that runs 19 checks and labels each as INTEGRITY (should be 0) or WARNING (worth reviewing). DQ01 to DQ19 then return the rows behind each check. They cover duplicate customers, products and emails, blank or malformed values, orphaned foreign keys, orders without lines, bad quantities and prices, lines priced above list, orders before registration, future dates, invalid statuses, stale Pending orders and inconsistent city spelling.

Most integrity problems are already blocked by the constraints, so on this data those checks return 0. They are written so they can be pointed at data loaded by something that bypasses the constraints, such as a bulk import with checks disabled. `tests/inject_faults.sql` demonstrates that by loading faulty rows into a scratch copy.

## Verification

I ran all of this on MySQL 8.0.46. The tables, foreign keys and data loaded without errors, all 41 queries and all 20 data quality statements executed without errors, and every constraint test failed with the expected error. The fault-injection test also exposed a bug in my first version of the city-spelling check (DQ16), which is now fixed. Full output and the caveats are in [docs/verification.md](docs/verification.md).

I did not test other MySQL versions, MariaDB or MySQL Workbench itself.

## Limitations

- Order totals are calculated on demand, not stored.
- `stock_quantity` is a snapshot and is not reduced when orders are inserted.
- There is no price history or order status history.
- The most recent weeks in the sample data are incomplete by design, because those orders are still open, so revenue for the final month is understated.
- Because the data is generated, patterns in the query results (for example the December peak) reflect the generator's rules, not a real business.
- Nothing here connects Python or Power BI to the database yet. Views for dashboards and a Python ETL load would be the natural next steps.

## Screenshots

The `screenshots/` folder is empty. I ran everything from the command line in an environment without a graphical MySQL Workbench, and I did not want to include mock-ups. If you run the project in Workbench, add your own captures of the schema in the EER diagram view and the results of a few queries here.
