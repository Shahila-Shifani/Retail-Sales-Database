-- 02_create_tables.sql
-- Schema for the retail sales database.
-- Requires MySQL 8.0.16+ (CHECK constraints are only enforced from that version)
-- and 8.0.13+ (expression defaults such as DEFAULT (CURRENT_DATE)).
--
-- Re-running this script drops and recreates all four tables, so any loaded
-- data is lost. Run 03_insert_sample_data.sql afterwards to reload it.

USE retail_data_warehouse;

DROP TABLE IF EXISTS order_details;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS customers;

-- ---------------------------------------------------------------------------
-- customers
-- ---------------------------------------------------------------------------
CREATE TABLE customers (
    customer_id        INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    first_name         VARCHAR(50)   NOT NULL,
    last_name          VARCHAR(50)   NOT NULL,
    email              VARCHAR(120)  NOT NULL,
    city               VARCHAR(60)   NOT NULL,
    registration_date  DATE          NOT NULL DEFAULT (CURRENT_DATE),

    CONSTRAINT pk_customers PRIMARY KEY (customer_id),
    CONSTRAINT uq_customers_email UNIQUE (email),
    CONSTRAINT chk_customers_email_format CHECK (email LIKE '%_@_%.__%'),
    CONSTRAINT chk_customers_first_name_not_blank CHECK (CHAR_LENGTH(TRIM(first_name)) > 0),
    CONSTRAINT chk_customers_last_name_not_blank CHECK (CHAR_LENGTH(TRIM(last_name)) > 0),
    CONSTRAINT chk_customers_city_not_blank CHECK (CHAR_LENGTH(TRIM(city)) > 0)
) ENGINE = InnoDB;

CREATE INDEX idx_customers_city ON customers (city);
CREATE INDEX idx_customers_registration_date ON customers (registration_date);

-- ---------------------------------------------------------------------------
-- products
-- price is the current list price. The price actually charged on an order is
-- stored on order_details.unit_price.
-- ---------------------------------------------------------------------------
CREATE TABLE products (
    product_id      INT UNSIGNED   NOT NULL AUTO_INCREMENT,
    product_name    VARCHAR(100)   NOT NULL,
    category        VARCHAR(50)    NOT NULL,
    price           DECIMAL(10, 2) NOT NULL,
    stock_quantity  INT UNSIGNED   NOT NULL DEFAULT 0,

    CONSTRAINT pk_products PRIMARY KEY (product_id),
    CONSTRAINT uq_products_product_name UNIQUE (product_name),
    CONSTRAINT chk_products_price_positive CHECK (price > 0),
    CONSTRAINT chk_products_name_not_blank CHECK (CHAR_LENGTH(TRIM(product_name)) > 0),
    CONSTRAINT chk_products_category_not_blank CHECK (CHAR_LENGTH(TRIM(category)) > 0)
) ENGINE = InnoDB;

CREATE INDEX idx_products_category ON products (category);

-- ---------------------------------------------------------------------------
-- orders
-- order_status is a VARCHAR with a CHECK rather than an ENUM so the allowed
-- values can be changed with ALTER TABLE ... DROP/ADD CONSTRAINT and are
-- visible in plain SQL.
-- ---------------------------------------------------------------------------
CREATE TABLE orders (
    order_id      INT UNSIGNED NOT NULL AUTO_INCREMENT,
    customer_id   INT UNSIGNED NOT NULL,
    order_date    DATE         NOT NULL DEFAULT (CURRENT_DATE),
    order_status  VARCHAR(20)  NOT NULL DEFAULT 'Pending',

    CONSTRAINT pk_orders PRIMARY KEY (order_id),
    CONSTRAINT chk_orders_status
        CHECK (order_status IN ('Pending', 'Shipped', 'Completed', 'Cancelled', 'Returned')),
    CONSTRAINT fk_orders_customer
        FOREIGN KEY (customer_id) REFERENCES customers (customer_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
) ENGINE = InnoDB;

CREATE INDEX idx_orders_customer_id ON orders (customer_id);
CREATE INDEX idx_orders_order_date ON orders (order_date);
CREATE INDEX idx_orders_status ON orders (order_status);

-- ---------------------------------------------------------------------------
-- order_details
-- One row per product per order. The unique key on (order_id, product_id)
-- means a product appears once per order and repeat purchases use quantity.
-- unit_price is copied from the product at the time of sale so later price
-- changes do not rewrite history.
-- ---------------------------------------------------------------------------
CREATE TABLE order_details (
    order_detail_id  INT UNSIGNED   NOT NULL AUTO_INCREMENT,
    order_id         INT UNSIGNED   NOT NULL,
    product_id       INT UNSIGNED   NOT NULL,
    quantity         INT UNSIGNED   NOT NULL DEFAULT 1,
    unit_price       DECIMAL(10, 2) NOT NULL,

    CONSTRAINT pk_order_details PRIMARY KEY (order_detail_id),
    CONSTRAINT uq_order_details_order_product UNIQUE (order_id, product_id),
    CONSTRAINT chk_order_details_quantity CHECK (quantity > 0),
    CONSTRAINT chk_order_details_unit_price CHECK (unit_price > 0),
    CONSTRAINT fk_order_details_order
        FOREIGN KEY (order_id) REFERENCES orders (order_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT fk_order_details_product
        FOREIGN KEY (product_id) REFERENCES products (product_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
) ENGINE = InnoDB;

CREATE INDEX idx_order_details_product_id ON order_details (product_id);
