
-- Checking uniqueness and completeness of order IDs: checking that every order has a unique identifier that appears exactly once --

SELECT
    COUNT(*) AS total_orders,
    COUNT(DISTINCT order_id) AS unique_orders,
    COUNT(*) - COUNT(order_id) AS missing_ids,
    COUNT(order_id) - COUNT(DISTINCT order_id) AS duplicate_ids
FROM raw.orders;

-- Investigating missing timestamps by order status

SELECT
    order_status,
    COUNT(*) AS total_orders,
    COUNT(*) - COUNT(order_purchase_timestamp)
        AS missing_purchase,
    COUNT(*) - COUNT(order_approved_at)
        AS missing_approval,
    COUNT(*) - COUNT(order_delivered_carrier_date)
        AS missing_carrier,
    COUNT(*) - COUNT(order_delivered_customer_date)
        AS missing_delivery,
    COUNT(*) - COUNT(order_estimated_delivery_date)
        AS missing_estimate
FROM raw.orders
GROUP BY order_status
ORDER BY total_orders DESC;

-- Identifying potentially inconsistent even sequences: making sure that there are no chronological errors in the data

SELECT
    COUNT(*) AS delivered_orders,

    COUNT(CASE
        WHEN order_approved_at < order_purchase_timestamp
        THEN 1 END) AS approval_before_purchase,

    COUNT(CASE
        WHEN order_delivered_carrier_date < order_approved_at
        THEN 1 END) AS shipping_before_approval,

    COUNT(CASE
        WHEN order_delivered_customer_date
             < order_delivered_carrier_date
        THEN 1 END) AS delivery_before_shipping,

    COUNT(CASE
        WHEN order_delivered_customer_date
             < order_purchase_timestamp
        THEN 1 END) AS delivery_before_purchase,

    COUNT(CASE
        WHEN order_estimated_delivery_date
             < order_purchase_timestamp
        THEN 1 END) AS estimate_before_purchase

FROM raw.orders
WHERE order_status = 'delivered';

-- Investigating timestamp issues that arose from the previous validation

WITH discrepancies AS (
    SELECT
        'shipping_before_approval' AS violation,
        EPOCH(
            order_approved_at - order_delivered_carrier_date
        ) / 3600.0 AS difference_hours
    FROM raw.orders
    WHERE order_status = 'delivered'
        AND order_delivered_carrier_date < order_approved_at

    UNION ALL

    SELECT
        'delivery_before_shipping' AS violation,
        EPOCH(
            order_delivered_carrier_date - order_delivered_customer_date
        ) / 3600.0 AS difference_hours
    FROM raw.orders
    WHERE order_status = 'delivered'
        AND order_delivered_customer_date < order_delivered_carrier_date
)

SELECT
    violation,
    COUNT(*) AS total_violations,
    ROUND(MIN(difference_hours), 2) AS min_hours,
    ROUND(MEDIAN(difference_hours), 2) AS median_hours,
    ROUND(AVG(difference_hours), 2) AS mean_hours,
    ROUND(QUANTILE_CONT(difference_hours, 0.95), 2) AS p95_hours,
    ROUND(MAX(difference_hours), 2) AS max_hours
FROM discrepancies
GROUP BY violation;

-- Validating my assumption regarding the precision of delivery timestamp: my assumption was that the estimated delivery date is always given at 00:00:00

SELECT
    COUNT(*) AS total_orders,

    COUNT(CASE
        WHEN CAST(order_estimated_delivery_date AS TIME)
            = TIME '00:00:00'
        THEN 1 END) AS midnight_estimates,

    COUNT(CASE
        WHEN CAST(order_estimated_delivery_date AS TIME)
            <> TIME '00:00:00'
        THEN 1 END) AS non_midnight_estimates

FROM raw.orders;

-- Validate primary keys across related tables: to make sure we won't have issues with JOIN statements downstream

SELECT
    'customers' AS table_name,
    COUNT(*) AS total_rows,
    COUNT(DISTINCT customer_id) AS unique_keys,
    COUNT(*) - COUNT(customer_id) AS missing_keys
FROM raw.customers

UNION ALL

SELECT
    'sellers',
    COUNT(*),
    COUNT(DISTINCT seller_id),
    COUNT(*) - COUNT(seller_id)
FROM raw.sellers

UNION ALL

SELECT
    'products',
    COUNT(*),
    COUNT(DISTINCT product_id),
    COUNT(*) - COUNT(product_id)
FROM raw.products

UNION ALL

SELECT
    'order_items',
    COUNT(*),
    COUNT(DISTINCT (order_id, order_item_id)),
    COUNT(CASE
        WHEN order_id IS NULL OR order_item_id IS NULL
        THEN 1 END)
FROM raw.order_items

UNION ALL

SELECT
    'order_payments',
    COUNT(*),
    COUNT(DISTINCT (order_id, payment_sequential)),
    COUNT(CASE
        WHEN order_id IS NULL OR payment_sequential IS NULL
        THEN 1 END)
FROM raw.order_payments;

-- Validate relationships between tables: checking that there are no references to items that don't exist

SELECT
    'orders -> customers' AS relationship,
    COUNT(*) AS unmatched_records
FROM raw.orders o
LEFT JOIN raw.customers c
    ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL

UNION ALL

SELECT
    'order_items -> orders',
    COUNT(*)
FROM raw.order_items oi
LEFT JOIN raw.orders o
    ON oi.order_id = o.order_id
WHERE o.order_id IS NULL

UNION ALL

SELECT
    'order_items -> products',
    COUNT(*)
FROM raw.order_items oi
LEFT JOIN raw.products p
    ON oi.product_id = p.product_id
WHERE p.product_id IS NULL

UNION ALL

SELECT
    'order_items -> sellers',
    COUNT(*)
FROM raw.order_items oi
LEFT JOIN raw.sellers s
    ON oi.seller_id = s.seller_id
WHERE s.seller_id IS NULL

UNION ALL

SELECT
    'order_payments -> orders',
    COUNT(*)
FROM raw.order_payments op
LEFT JOIN raw.orders o
    ON op.order_id = o.order_id
WHERE o.order_id IS NULL

UNION ALL

SELECT
    'order_reviews -> orders',
    COUNT(*)
FROM raw.order_reviews r
LEFT JOIN raw.orders o
    ON r.order_id = o.order_id
WHERE o.order_id IS NULL;

-- Validate order item prices and freight costs: seeing that the numbers make sense

SELECT
    COUNT(*) AS total_items,

    COUNT(CASE WHEN price < 0 THEN 1 END)
        AS negative_prices,

    COUNT(CASE WHEN price = 0 THEN 1 END)
        AS zero_prices,

    COUNT(CASE WHEN freight_value < 0 THEN 1 END)
        AS negative_freight,

    COUNT(CASE WHEN freight_value = 0 THEN 1 END)
        AS zero_freight,

    COUNT(*) - COUNT(price)
        AS missing_prices,

    COUNT(*) - COUNT(freight_value)
        AS missing_freight

FROM raw.order_items;

-- Validate product weights and dimensions

SELECT
    COUNT(*) AS total_products,

    COUNT(CASE WHEN product_weight_g <= 0 THEN 1 END)
        AS nonpositive_weight,

    COUNT(CASE WHEN product_length_cm <= 0 THEN 1 END)
        AS nonpositive_length,

    COUNT(CASE WHEN product_height_cm <= 0 THEN 1 END)
        AS nonpositive_height,

    COUNT(CASE WHEN product_width_cm <= 0 THEN 1 END)
        AS nonpositive_width,

    COUNT(*) - COUNT(product_weight_g)
        AS missing_weight,

    COUNT(CASE
        WHEN product_length_cm IS NULL
          OR product_height_cm IS NULL
          OR product_width_cm IS NULL
        THEN 1 END) AS missing_dimensions

FROM raw.products;

-- Identify delivered orders without associated items

SELECT
    COUNT(*) AS delivered_without_items
FROM raw.orders o
WHERE o.order_status = 'delivered'
    AND NOT EXISTS (
        SELECT 1
        FROM raw.order_items oi
        WHERE oi.order_id = o.order_id
    );

-- attempting to understand the meaning of non-positive weights in the table: is it negative (therefore invalid) or simply 0 or null?

SELECT
    product_id,
    product_category_name,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
FROM raw.products
WHERE product_weight_g <= 0
   OR product_weight_g IS NULL;