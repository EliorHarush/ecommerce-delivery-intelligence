
-- Create database schemas
CREATE SCHEMA IF NOT EXISTS raw;
CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS analytics;

-- Import customers
CREATE OR REPLACE TABLE raw.customers AS
SELECT *
FROM read_csv_auto('data/raw/olist_customers_dataset.csv');

-- Import geolocation data
CREATE OR REPLACE TABLE raw.geolocation AS
SELECT *
FROM read_csv_auto('data/raw/olist_geolocation_dataset.csv');

-- Import order items
CREATE OR REPLACE TABLE raw.order_items AS
SELECT *
FROM read_csv_auto('data/raw/olist_order_items_dataset.csv');

-- Import order payments
CREATE OR REPLACE TABLE raw.order_payments AS
SELECT *
FROM read_csv_auto('data/raw/olist_order_payments_dataset.csv');

-- Import order reviews
CREATE OR REPLACE TABLE raw.order_reviews AS
SELECT *
FROM read_csv_auto('data/raw/olist_order_reviews_dataset.csv');

-- Import orders
CREATE OR REPLACE TABLE raw.orders AS
SELECT *
FROM read_csv_auto('data/raw/olist_orders_dataset.csv');

-- Import products
CREATE OR REPLACE TABLE raw.products AS
SELECT *
FROM read_csv_auto('data/raw/olist_products_dataset.csv');

-- Import sellers
CREATE OR REPLACE TABLE raw.sellers AS
SELECT *
FROM read_csv_auto('data/raw/olist_sellers_dataset.csv');

-- Import product category name translation
CREATE OR REPLACE TABLE raw.product_category_name_translation AS
SELECT *
FROM read_csv_auto('data/raw/product_category_name_translation.csv');