-- Enrich order items with product characteristics

CREATE OR REPLACE VIEW staging.order_items_enriched AS
SELECT
    oi.order_id,
    oi.order_item_id,
    oi.product_id,
    oi.seller_id,
    oi.price,
    oi.freight_value,

    p.product_category_name,
    p.product_weight_g,
    p.product_volume_cm3

FROM raw.order_items AS oi

LEFT JOIN staging.products AS p
    ON oi.product_id = p.product_id;

CREATE OR REPLACE VIEW staging.order_features AS
SELECT
    order_id,

    COUNT(*) AS item_count,
    COUNT(DISTINCT product_id) AS distinct_products,
    COUNT(DISTINCT seller_id) AS seller_count,
    COUNT(DISTINCT product_category_name) AS category_count,

    SUM(price) AS total_product_value,
    SUM(freight_value) AS total_freight_value,

    CASE
        WHEN COUNT(product_weight_g) = COUNT(*)
        THEN SUM(product_weight_g) 
        ELSE NULL
    END AS total_weight_g,

    CASE
        WHEN COUNT(product_volume_cm3) = COUNT(*)
        THEN SUM(product_volume_cm3)
        ELSE NULL
    END AS total_volume_cm3,

    CASE
        WHEN COUNT(product_weight_g) = COUNT(*)
        THEN MAX(product_weight_g)
        ELSE NULL
    END AS max_item_weight_g,

    CASE
        WHEN COUNT(product_volume_cm3) = COUNT(*)
        THEN MAX(product_volume_cm3)
        ELSE NULL
    END AS max_item_volume_cm3

FROM staging.order_items_enriched
GROUP BY order_id;

-- Validation query
SELECT
    COUNT(*) AS total_orders,
    COUNT(DISTINCT order_id) AS unique_orders,
    SUM(item_count) AS total_items,
    MAX(item_count) AS largest_order,
    COUNT(*) - COUNT(total_weight_g) AS missing_weight,
    COUNT(*) - COUNT(total_volume_cm3) AS missing_volume
FROM staging.order_features;