-- Validate geographical coordinates using
-- an approximate bounding box for Brazil

SELECT
    COUNT(*) AS total_observations,

    COUNT(CASE
        WHEN geolocation_lat NOT BETWEEN -34 AND 6
          OR geolocation_lng NOT BETWEEN -74 AND -28
        THEN 1 END) AS invalid_coordinates,

    COUNT(DISTINCT CASE
        WHEN geolocation_lat NOT BETWEEN -34 AND 6
          OR geolocation_lng NOT BETWEEN -74 AND -28
        THEN geolocation_zip_code_prefix
    END) AS affected_zip_codes

FROM raw.geolocation;

-- Calculate mean geographical coordinates
-- for each ZIP code prefix and state

CREATE OR REPLACE VIEW staging.zip_geolocation AS
SELECT
    geolocation_zip_code_prefix AS zip_code_prefix,
    geolocation_state AS state,

    AVG(geolocation_lat) AS latitude,
    AVG(geolocation_lng) AS longitude,

    COUNT(*) AS observation_count

FROM raw.geolocation

WHERE geolocation_lat BETWEEN -34 AND 6
    AND geolocation_lng BETWEEN -74 AND -28

GROUP BY
    geolocation_zip_code_prefix,
    geolocation_state;

-- Validate customer geographical coverage

SELECT
    'customers' AS entity,
    COUNT(*) AS total_records,
    COUNT(g.latitude) AS matched_records,
    COUNT(*) - COUNT(g.latitude) AS unmatched_records,
    ROUND(
        100.0 * COUNT(g.latitude) / COUNT(*), 2
    ) AS coverage_percentage

FROM raw.customers AS c

LEFT JOIN staging.zip_geolocation AS g
    ON c.customer_zip_code_prefix = g.zip_code_prefix
    AND c.customer_state = g.state

UNION ALL

-- Validate seller geographical coverage

SELECT
    'sellers' AS entity,
    COUNT(*) AS total_records,
    COUNT(g.latitude) AS matched_records,
    COUNT(*) - COUNT(g.latitude) AS unmatched_records,
    ROUND(
        100.0 * COUNT(g.latitude) / COUNT(*), 2
    ) AS coverage_percentage

FROM raw.sellers AS s

LEFT JOIN staging.zip_geolocation AS g
    ON s.seller_zip_code_prefix = g.zip_code_prefix
    AND s.seller_state = g.state;

-- Create one record per order-seller combination

CREATE OR REPLACE VIEW staging.order_seller_locations AS

WITH order_sellers AS (
    SELECT
        order_id,
        seller_id,
        COUNT(*) AS seller_item_count
    FROM raw.order_items
    GROUP BY order_id, seller_id
)

SELECT
    os.order_id,
    os.seller_id,
    os.seller_item_count,

    c.customer_state,
    s.seller_state,

    cg.latitude AS customer_lat,
    cg.longitude AS customer_lng,

    sg.latitude AS seller_lat,
    sg.longitude AS seller_lng

FROM order_sellers AS os

LEFT JOIN raw.orders AS o
    ON os.order_id = o.order_id

LEFT JOIN raw.customers AS c
    ON o.customer_id = c.customer_id

LEFT JOIN raw.sellers AS s
    ON os.seller_id = s.seller_id

LEFT JOIN staging.zip_geolocation AS cg
    ON c.customer_zip_code_prefix = cg.zip_code_prefix
    AND c.customer_state = cg.state

LEFT JOIN staging.zip_geolocation AS sg
    ON s.seller_zip_code_prefix = sg.zip_code_prefix
    AND s.seller_state = sg.state;

-- Calculate great-circle distance in kilometers
-- using the Haversine formula

CREATE OR REPLACE MACRO staging.haversine_km(
    lat1, lon1, lat2, lon2
) AS (
    2 * 6371 * ASIN(
        SQRT(
            POWER(
                SIN(RADIANS(lat2 - lat1) / 2), 2
            )
            +
            COS(RADIANS(lat1))
            * COS(RADIANS(lat2))
            * POWER(
                SIN(RADIANS(lon2 - lon1) / 2), 2
            )
        )
    )
);

-- Calculate seller-to-customer distances

CREATE OR REPLACE VIEW staging.seller_customer_distances AS
SELECT
    *,

    staging.haversine_km(
        seller_lat,
        seller_lng,
        customer_lat,
        customer_lng
    ) AS distance_km

FROM staging.order_seller_locations;

-- Aggregate geographical features at the order level

CREATE OR REPLACE VIEW staging.geographical_features AS
SELECT
    order_id,
    customer_state,

    COUNT(DISTINCT seller_state) AS seller_state_count,

    -- Identify interstate orders
    CASE
        WHEN MAX(CASE
            WHEN seller_state <> customer_state THEN 1
            ELSE 0
        END) = 1 THEN 1
        WHEN COUNT(seller_state) = COUNT(*)
            AND customer_state IS NOT NULL THEN 0
        ELSE NULL
    END AS is_interstate,

    -- Average distance across distinct sellers
    CASE
        WHEN COUNT(distance_km) = COUNT(*)
        THEN AVG(distance_km)
        ELSE NULL
    END AS avg_distance_km,

    -- Maximum seller-to-customer distance
    CASE
        WHEN COUNT(distance_km) = COUNT(*)
        THEN MAX(distance_km)
        ELSE NULL
    END AS max_distance_km,

    -- Average distance weighted by item quantity
    CASE
        WHEN COUNT(distance_km) = COUNT(*)
        THEN SUM(distance_km * seller_item_count)
            / SUM(seller_item_count)
        ELSE NULL
    END AS item_weighted_distance_km,

    -- Flag incomplete geographical information
    CASE
        WHEN COUNT(distance_km) < COUNT(*) THEN 1
        ELSE 0
    END AS missing_distance

FROM staging.seller_customer_distances

GROUP BY order_id, customer_state;

-- Calculate geographical separation between sellers
-- belonging to the same order

CREATE OR REPLACE VIEW staging.seller_separation AS

WITH seller_pairs AS (
    SELECT
        a.order_id,
        a.seller_id AS seller_a,
        b.seller_id AS seller_b,

        staging.haversine_km(
            a.seller_lat,
            a.seller_lng,
            b.seller_lat,
            b.seller_lng
        ) AS separation_km

    FROM staging.order_seller_locations AS a

    INNER JOIN staging.order_seller_locations AS b
        ON a.order_id = b.order_id
        AND a.seller_id < b.seller_id
)

SELECT
    order_id,

    COUNT(*) AS seller_pair_count,

    CASE
        WHEN COUNT(separation_km) = COUNT(*)
        THEN MAX(separation_km)
        ELSE NULL
    END AS max_seller_separation_km,

    CASE
        WHEN COUNT(separation_km) = COUNT(*)
        THEN AVG(separation_km)
        ELSE NULL
    END AS avg_seller_separation_km

FROM seller_pairs

GROUP BY order_id;

-- Validation queries

-- Validate order-level geographical features

SELECT
    COUNT(*) AS total_orders,
    COUNT(DISTINCT order_id) AS unique_orders,

    SUM(missing_distance) AS missing_distances,

    ROUND(
        100.0 * COUNT(avg_distance_km) / COUNT(*), 2
    ) AS distance_coverage,

    ROUND(MIN(avg_distance_km), 2) AS min_distance,
    ROUND(MEDIAN(avg_distance_km), 2) AS median_distance,
    ROUND(AVG(avg_distance_km), 2) AS mean_distance,
    ROUND(MAX(max_distance_km), 2) AS max_distance,

    COUNT(CASE
        WHEN avg_distance_km > max_distance_km + 0.000001
        THEN 1 END) AS invalid_averages,

    COUNT(CASE
        WHEN item_weighted_distance_km > max_distance_km + 0.000001
        THEN 1 END) AS invalid_weighted_averages

FROM staging.geographical_features;

-- Validate seller separation features

SELECT
    COUNT(*) AS multi_seller_orders,
    COUNT(DISTINCT order_id) AS unique_orders,

    MAX(seller_pair_count) AS max_seller_pairs,

    COUNT(*) - COUNT(max_seller_separation_km)
        AS missing_separations,

    ROUND(MIN(max_seller_separation_km), 2)
        AS min_separation,

    ROUND(MEDIAN(max_seller_separation_km), 2)
        AS median_separation,

    ROUND(AVG(max_seller_separation_km), 2)
        AS mean_separation,

    ROUND(MAX(max_seller_separation_km), 2)
        AS max_separation,

    COUNT(CASE
        WHEN avg_seller_separation_km
            > max_seller_separation_km + 0.000001
        THEN 1 END) AS invalid_averages

FROM staging.seller_separation;