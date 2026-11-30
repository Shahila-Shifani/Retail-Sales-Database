# Database design

This is a small transactional schema for a fictional Sri Lankan retailer: customers place orders, and each order contains one or more products. It is deliberately kept to four tables. The aim was a schema that is properly constrained and easy to query, and that a Python ETL job or Power BI could read from without surprises.

## Entity relationship diagram

The same diagram is in `diagrams/erd.mmd`. GitHub renders Mermaid blocks in Markdown, and the `.mmd` file can be pasted into the Mermaid live editor or used with the VS Code Mermaid extension.

```mermaid
erDiagram
    customers ||--o{ orders : places
    orders ||--o{ order_details : contains
    products ||--o{ order_details : "sold as"

    customers {
        INT customer_id PK
        VARCHAR first_name
        VARCHAR last_name
        VARCHAR email UK
        VARCHAR city
        DATE registration_date
    }

    products {
        INT product_id PK
        VARCHAR product_name UK
        VARCHAR category
        DECIMAL price
        INT stock_quantity
    }

    orders {
        INT order_id PK
        INT customer_id FK
        DATE order_date
        VARCHAR order_status
    }

    order_details {
        INT order_detail_id PK
        INT order_id FK
        INT product_id FK
        INT quantity
        DECIMAL unit_price
    }
```

The Mermaid source passes Mermaid 10.9's parser. I have not rendered it to an image, so no PNG of the diagram is included.

## Relationships

- **customers to orders: one to many.** A customer can place any number of orders, including none. Every order belongs to exactly one customer (`orders.customer_id` is `NOT NULL` and a foreign key).
- **orders to order_details: one to many.** An order has one or more lines. The schema only guarantees that a line belongs to an order; it does not stop an order from existing with no lines, because that rule cannot be expressed as a plain constraint. Check DQ08 in `05_data_quality_checks.sql` looks for such orders.
- **products to order_details: one to many.** A product can appear on many lines across many orders.
- **orders and products: many to many**, resolved through `order_details`. That table is the junction table, and it carries its own data (`quantity`, `unit_price`).

## Design decisions

**Surrogate integer keys.** Every table has an auto-increment `INT UNSIGNED` primary key. Emails and product names are unique, but they are the kind of value that gets corrected or renamed, so they are not used as keys.

**`order_details.unit_price` is copied from the product.** It looks like duplication of `products.price`, and it is, but on purpose. The list price changes over time and an old order must keep showing what the customer paid. The sample data uses this: about one line in eight is sold below list price, and data quality check DQ10 flags any line charged above the current list price.

**Order status is a `VARCHAR` with a `CHECK`, not an `ENUM`.** Adding a status to an `ENUM` needs an `ALTER TABLE` on the column definition, and the values are harder to see. A check constraint lists the allowed values in plain SQL and can be dropped and re-added.

**Revenue is defined on `Completed` orders only.** The schema has no stored order total, so every revenue figure is `SUM(quantity * unit_price)`. Storing a total on `orders` would be faster to read but would have to be kept in sync with the lines. With a few hundred orders, computing it on demand is the simpler choice. The definition is repeated in the header of `04_business_queries.sql`.

**Delete rules.** Deleting a customer or a product that has been sold is blocked (`ON DELETE RESTRICT`), because that would orphan or silently rewrite history. Deleting an order removes its lines (`ON DELETE CASCADE`), since a line has no meaning without its order. All three foreign keys use `ON UPDATE CASCADE`. These behaviours are exercised in `tests/constraint_tests.sql`.

**Check constraints.** Prices and quantities must be positive, the email must match a basic pattern, names and city cannot be blank, and the status must be one of five values. MySQL only enforces `CHECK` from 8.0.16; on older versions the clauses are parsed and ignored, which is why the README asks for 8.0.16 or later.

**`DATE` rather than `DATETIME` for order dates.** All the analysis is by day, month and quarter, so a time of day would add nothing here. A real system would want a timestamp.

## Indexes

Primary keys and the three unique keys (`email`, `product_name`, and `(order_id, product_id)`) get indexes automatically. The additional ones are:

| Index | Reason |
|---|---|
| `customers (city)` | grouping and filtering by location |
| `customers (registration_date)` | registration cohorts and date filters |
| `products (category)` | category rollups |
| `orders (customer_id)` | foreign key lookups and customer history |
| `orders (order_date)` | date-range and monthly queries |
| `orders (order_status)` | status filters, which most revenue queries use |
| `order_details (product_id)` | foreign key lookups and product performance (the `(order_id, product_id)` unique key already covers lookups by order) |

With 340 orders and 769 order lines these indexes will make no measurable difference, and I have not benchmarked them. They are there because these are the columns the queries filter, join and group on, and they would matter at a larger size.

## Normalization

**First normal form.** Every column holds a single atomic value. There are no repeating groups; the several products on an order are separate rows in `order_details` rather than a list in `orders`.

**Second normal form.** `order_details` is the only table with a composite natural key, `(order_id, product_id)`, which is enforced with a unique constraint. `quantity` and `unit_price` describe that product on that order, so they depend on the whole key and not on part of it. All other tables have a single-column key.

**Third normal form.** In `customers`, `products` and `orders`, each non-key column depends on the key and not on another non-key column. Two spots are worth being explicit about:

- `customers.city` and `products.category` are stored as text. Neither has any attribute of its own in this schema (no region, no category manager), so there is no transitive dependency. If that changed, for example adding a province per city or a margin per category, they should move into their own tables with a foreign key. I left them as text to keep the schema small, at the cost of allowing different spellings of the same city. Check DQ16 looks for that.
- `order_details.unit_price` repeats information that is also in `products.price`, as described above. That is a controlled redundancy: it records a fact at a point in time, not a value that must always equal the current price.

## What is not modelled

- Order totals, tax, shipping cost and payment details.
- Product price history. Only the current price and the price on each sold line are kept.
- Addresses beyond city, and any customer contact details other than email.
- Stock movements. `stock_quantity` is a snapshot loaded with the data; inserting an order does not reduce it. A trigger or an inventory transactions table would be the next step.
- Order status history. `orders.order_status` holds only the current status, so you cannot tell when an order was shipped or cancelled.

## Using the database from other tools

Nothing in this repository connects Python or Power BI yet. The schema is meant to make that straightforward: integer keys and `DATE`/`DECIMAL` columns map cleanly to pandas and Power BI types, and all the foreign keys are declared so Power BI can detect the relationships. The revenue logic in `04_business_queries.sql` could be turned into views for a dashboard, which would be a sensible follow-up.
