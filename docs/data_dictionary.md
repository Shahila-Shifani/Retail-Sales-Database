# Data dictionary

Column definitions for the four tables in `retail_data_warehouse`. The types, nullability, keys and defaults in the tables below were read from `information_schema` on the database built by `02_create_tables.sql`, so they match the actual schema. Descriptions are written by hand.

All monetary values are in Sri Lankan rupees (LKR). Table names use lower snake case; the brief called the last table `OrderDetails`, and it is created as `order_details`.

## customers

| Column | Type | Null | Key | Default | Description |
|---|---|---|---|---|---|
| `customer_id` | `int unsigned` | no | PK | auto increment | Surrogate key. Assigned in sign-up order in the sample data. |
| `first_name` | `varchar(50)` | no |  |  | Given name. |
| `last_name` | `varchar(50)` | no |  |  | Family name. |
| `email` | `varchar(120)` | no | UQ |  | Login/contact email. Unique, and must look like an address (checked with a pattern). |
| `city` | `varchar(60)` | no | index |  | City the customer lives in. Stored as text; used for sales-by-location analysis. |
| `registration_date` | `date` | no | index | `CURRENT_DATE` | Date the customer account was created. |

Indexes:

- `idx_customers_city` on (city)
- `idx_customers_registration_date` on (registration_date)
- `PRIMARY` on (customer_id) - primary key
- `uq_customers_email` on (email) - unique

Check constraints:

- `chk_customers_city_not_blank`: city cannot be empty or only spaces
- `chk_customers_email_format`: email must contain an @ with text on both sides and a dot-separated domain (pattern `%_@_%.__%`)
- `chk_customers_first_name_not_blank`: first_name cannot be empty or only spaces
- `chk_customers_last_name_not_blank`: last_name cannot be empty or only spaces

## products

| Column | Type | Null | Key | Default | Description |
|---|---|---|---|---|---|
| `product_id` | `int unsigned` | no | PK | auto increment | Surrogate key. |
| `product_name` | `varchar(100)` | no | UQ |  | Display name. Unique. |
| `category` | `varchar(50)` | no | index |  | Product category (Electronics, Home & Kitchen, Fashion, Grocery, Sports & Outdoors, Stationery & Office in the sample data). |
| `price` | `decimal(10,2)` | no |  |  | Current list price in LKR. The price charged on a past order is kept on order_details.unit_price. |
| `stock_quantity` | `int unsigned` | no |  | 0 | Units on hand at the time the data was loaded. Not updated automatically when orders are inserted. |

Indexes:

- `idx_products_category` on (category)
- `PRIMARY` on (product_id) - primary key
- `uq_products_product_name` on (product_name) - unique

Check constraints:

- `chk_products_category_not_blank`: category cannot be empty or only spaces
- `chk_products_name_not_blank`: product_name cannot be empty or only spaces
- `chk_products_price_positive`: price must be greater than 0

## orders

| Column | Type | Null | Key | Default | Description |
|---|---|---|---|---|---|
| `order_id` | `int unsigned` | no | PK | auto increment | Surrogate key. Increases with order date in the sample data. |
| `customer_id` | `int unsigned` | no | FK |  | Customer who placed the order. |
| `order_date` | `date` | no | index | `CURRENT_DATE` | Date the order was placed. |
| `order_status` | `varchar(20)` | no | index | `Pending` | Pending, Shipped, Completed, Cancelled or Returned. |

Foreign keys:

- `fk_orders_customer`: `customer_id` references `customers.customer_id` (ON DELETE RESTRICT, ON UPDATE CASCADE)

Indexes:

- `idx_orders_customer_id` on (customer_id)
- `idx_orders_order_date` on (order_date)
- `idx_orders_status` on (order_status)
- `PRIMARY` on (order_id) - primary key

Check constraints:

- `chk_orders_status`: order_status must be one of Pending, Shipped, Completed, Cancelled, Returned

## order_details

| Column | Type | Null | Key | Default | Description |
|---|---|---|---|---|---|
| `order_detail_id` | `int unsigned` | no | PK | auto increment | Surrogate key for the order line. |
| `order_id` | `int unsigned` | no | FK |  | Order this line belongs to. |
| `product_id` | `int unsigned` | no | FK |  | Product sold on this line. |
| `quantity` | `int unsigned` | no |  | 1 | Units sold on this line. Must be greater than zero. |
| `unit_price` | `decimal(10,2)` | no |  |  | Price per unit actually charged, in LKR. Can be below the list price when a discount applied. |

Foreign keys:

- `fk_order_details_order`: `order_id` references `orders.order_id` (ON DELETE CASCADE, ON UPDATE CASCADE)
- `fk_order_details_product`: `product_id` references `products.product_id` (ON DELETE RESTRICT, ON UPDATE CASCADE)

Indexes:

- `idx_order_details_product_id` on (product_id)
- `PRIMARY` on (order_detail_id) - primary key
- `uq_order_details_order_product` on (order_id,product_id) - unique

Check constraints:

- `chk_order_details_quantity`: quantity must be greater than 0
- `chk_order_details_unit_price`: unit_price must be greater than 0
