

CREATE OR REPLACE VIEW staging.products AS
SELECT
    product_id,
    product_category_name,

    CASE
        WHEN product_weight_g > 0
        THEN product_weight_g
        ELSE NULL
    END AS product_weight_g,

    product_length_cm,
    product_height_cm,
    product_width_cm,

    product_length_cm
        * product_height_cm
        * product_width_cm AS product_volume_cm3

FROM raw.products;

CREATE OR REPLACE VIEW staging.orders AS
SELECT
    order_id,
    customer_id,
    order_status,
    order_purchase_timestamp,
    order_approved_at,
    order_delivered_carrier_date,
    order_delivered_customer_date,
    order_estimated_delivery_date,

    CAST(order_purchase_timestamp AS DATE) AS purchase_date,
    CAST(order_delivered_customer_date AS DATE) AS actual_delivery_date,
    CAST(order_estimated_delivery_date AS DATE) AS estimated_delivery_date,

    CASE
        WHEN order_status != 'delivered' THEN NULL
        WHEN actual_delivery_date > estimated_delivery_date THEN 1
        WHEN actual_delivery_date <= estimated_delivery_date THEN 0
        ELSE NULL
    END AS is_late,

    DATEDIFF('day', purchase_date, actual_delivery_date) AS delivery_days,
    DATEDIFF('day', purchase_date, estimated_delivery_date) AS promised_days,
    DATEDIFF('day', estimated_delivery_date, actual_delivery_date) AS delay_days

FROM raw.orders;

-- Validation query:

SELECT
    COUNT(*) AS total_orders,
    COUNT(is_late) AS classified_orders,
    SUM(is_late) AS late_orders,
    ROUND(AVG(is_late) * 100, 2) AS late_percentage,
    ROUND(AVG(delivery_days), 2) AS avg_delivery_days,
    ROUND(AVG(promised_days), 2) AS avg_promised_days,
    ROUND(AVG(delay_days), 2) AS avg_delay_days,

    COUNT(CASE
        WHEN is_late = 1 AND delay_days <= 0 THEN 1
        WHEN is_late = 0 AND delay_days > 0 THEN 1
    END) AS inconsistent_classifications

FROM staging.orders;