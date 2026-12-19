
CREATE OR REPLACE TABLE analytics.order_delivery AS

SELECT
    -- Identifiers
    o.order_id,
    o.customer_id,

    -- Original timestamps
    o.order_purchase_timestamp,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,

    -- Calendar dates
    o.purchase_date,
    o.actual_delivery_date,
    o.estimated_delivery_date,

    -- Temporal features
    YEAR(o.purchase_date) AS purchase_year,
    MONTH(o.purchase_date) AS purchase_month,
    ISODOW(o.purchase_date) AS purchase_day_of_week,

    CASE
        WHEN ISODOW(o.purchase_date) IN (6, 7)
        THEN 1 ELSE 0
    END AS is_weekend,

    EPOCH(
        o.order_approved_at - o.order_purchase_timestamp
    ) / 3600.0 AS approval_hours,

    o.promised_days,

    DATEDIFF(
        'day',
        CAST(o.order_approved_at AS DATE),
        o.estimated_delivery_date
    ) AS remaining_days_at_approval,

    -- Order complexity
    f.item_count,
    f.distinct_products,
    f.seller_count,
    f.category_count,

    CASE
        WHEN f.seller_count > 1 THEN 1
        WHEN f.seller_count = 1 THEN 0
    END AS is_multi_seller,

    -- Financial features
    f.total_product_value,
    f.total_freight_value,

    f.total_freight_value
        / NULLIF(f.total_product_value, 0)
        AS freight_to_price_ratio,

    CASE
        WHEN f.total_freight_value = 0 THEN 1
        WHEN f.total_freight_value > 0 THEN 0
    END AS has_zero_freight,

    -- Physical characteristics
    f.total_weight_g,
    f.total_volume_cm3,
    f.max_item_weight_g,
    f.max_item_volume_cm3,

    -- Geographical features
    g.customer_state,
    g.seller_state_count,
    g.is_interstate,
    g.avg_distance_km,
    g.max_distance_km,
    g.item_weighted_distance_km,
    g.missing_distance,

    -- Seller geographical dispersion
    s.seller_pair_count,
    s.max_seller_separation_km,
    s.avg_seller_separation_km,

    -- Fulfillment duration in hours
    CASE
        WHEN o.order_delivered_carrier_date
             >= o.order_approved_at
        THEN EPOCH(
            o.order_delivered_carrier_date
            - o.order_approved_at
        ) / 3600.0
    END AS fulfillment_hours,

    -- Transit duration in hours
    CASE
        WHEN o.order_delivered_customer_date
             >= o.order_delivered_carrier_date
        THEN EPOCH(
            o.order_delivered_customer_date
            - o.order_delivered_carrier_date
        ) / 3600.0
    END AS transit_hours,

    -- Data quality flags
    CASE
        WHEN o.order_approved_at IS NULL
        THEN 1 ELSE 0
    END AS missing_approval,

    CASE
        WHEN o.order_delivered_carrier_date
             < o.order_approved_at
        THEN 1 ELSE 0
    END AS shipping_before_approval,

    CASE
        WHEN o.order_delivered_customer_date
             < o.order_delivered_carrier_date
        THEN 1 ELSE 0
    END AS delivery_before_shipping,

    -- Outcome variables
    o.delivery_days,
    o.delay_days,
    o.is_late

FROM staging.orders AS o

LEFT JOIN staging.order_features AS f
    ON o.order_id = f.order_id

LEFT JOIN staging.geographical_features AS g
    ON o.order_id = g.order_id

LEFT JOIN staging.seller_separation AS s
    ON o.order_id = s.order_id

WHERE o.is_late IS NOT NULL;

-- Validation query

SELECT
    COUNT(*) AS total_orders,
    COUNT(DISTINCT order_id) AS unique_orders,

    SUM(is_late) AS late_orders,
    ROUND(AVG(is_late) * 100, 2) AS late_percentage,

    ROUND(AVG(delivery_days), 2) AS avg_delivery_days,
    ROUND(AVG(promised_days), 2) AS avg_promised_days,
    ROUND(AVG(delay_days), 2) AS avg_delay_days,

    SUM(is_multi_seller) AS multi_seller_orders,

    COUNT(*) - COUNT(item_count) AS missing_item_data,
    COUNT(*) - COUNT(customer_state) AS missing_state,
    COUNT(*) - COUNT(avg_distance_km) AS missing_distance,

    SUM(missing_approval) AS missing_approvals,
    SUM(shipping_before_approval) AS shipping_anomalies,
    SUM(delivery_before_shipping) AS delivery_anomalies,

    COUNT(CASE WHEN fulfillment_hours < 0 THEN 1 END)
        AS negative_fulfillment,

    COUNT(CASE WHEN transit_hours < 0 THEN 1 END)
        AS negative_transit

FROM analytics.order_delivery;