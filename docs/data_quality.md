# Data Quality Assessment

## Order-Level Data

The raw orders dataset contains 99,441 records. All order
identifiers are unique and non-null.

### Missing Values

Among 96,478 delivered orders:

- 14 have missing payment approval timestamps.
- 2 have missing carrier handoff timestamps.
- 8 have missing customer delivery timestamps.
- No estimated delivery dates are missing.

Orders without recorded customer delivery dates are excluded
from historical delivery performance calculations.

Other missing timestamps are handled according to the
requirements of each individual metric.

### Temporal Inconsistencies

The following chronological inconsistencies were identified
among delivered orders:

| Inconsistency | Records |
|---|---:|
| Approval before purchase | 0 |
| Shipping before approval | 1,350 |
| Delivery before shipping | 23 |
| Delivery before purchase | 0 |
| Estimated delivery before purchase | 0 |

The median discrepancy was 17.16 hours for orders recorded as
shipped before payment approval and 39.86 hours for orders
recorded as delivered before carrier handoff.

The underlying causes could not be established from the
available data.

### Treatment Policy

A metric-specific exclusion policy was adopted. Records with
inconsistent timestamps are retained for analyses that do not
depend on the affected event sequence.

This approach preserves usable information and reduces the
risk of introducing selection bias through unnecessary
record removal.

All original records are preserved in the raw database schema.

### Definition of Late Delivery

All 99,441 estimated delivery timestamps were recorded at
midnight, suggesting that the estimated delivery field
represents a calendar date.

An order is classified as late when its actual delivery
calendar date exceeds its estimated delivery calendar date.

Deliveries occurring at any time on the estimated delivery
date are classified as on time.

### Analytical Population

Historical delivery performance analysis is restricted to
delivered orders with recorded actual and estimated delivery
dates.

The resulting preliminary analytical population consists
of 96,470 orders, representing approximately 97.01% of all
orders in the original dataset.

## Relational Integrity

Primary key uniqueness and completeness were validated for
customers, sellers, products, order items and order payments.

Composite keys were used for order items (order_id,
order_item_id) and payments (order_id, payment_sequential).

All tested primary keys were unique and complete.

Six foreign key relationships were evaluated, with no orphan
records identified. All delivered orders contained at least
one associated order item.

## Numerical Validation

### Prices and Freight

Across 112,650 order items:

- No negative or missing prices were identified.
- No zero-price items were identified.
- No negative or missing freight values were identified.
- 383 items (0.34%) had zero recorded freight charges.

Zero freight values were retained because they may represent
legitimate commercial arrangements, including subsidized
shipping or promotional offers.

### Product Characteristics

Across 32,951 products:

- Four products had non-positive recorded weights.
- Two products had missing weights.
- Two products had incomplete dimensional information.
- No non-positive recorded dimensions were identified.

Non-positive weights will be treated as missing values in
the staging layer. Affected products will remain available
for analyses that do not require weight information.

## Data Preservation

All source records are preserved in the raw schema.
Cleaning rules are applied downstream to maintain
reproducibility and traceability.

## Geographical Data Quality

The geolocation dataset contains 1,000,163 observations
across 19,015 ZIP code prefixes.

### Coordinate Validation

An approximate geographical bounding box was applied:

- Latitude between -34 and 6 degrees.
- Longitude between -74 and -28 degrees.

This excluded 31 observations across 20 ZIP code prefixes.

The bounding box provides a preliminary geographical
plausibility check and does not guarantee that every
remaining coordinate lies within Brazil.

### Location Estimation

Representative coordinates were calculated using the
arithmetic mean of valid latitude and longitude observations
within each ZIP code prefix and state combination.

The resulting geographical coverage was:

| Entity | Coverage |
|---|---:|
| Customers | 99.72% |
| Sellers | 98.64% |
| Orders with items | 98.90% |
| Multi-seller order separation | 98.44% |

### Distance Calculation

Geographical distances were calculated using the Haversine
formula with an assumed Earth radius of 6,371 km.

These distances represent approximate great-circle
distances between estimated geographical locations.
Actual transportation routes may differ substantially.

Orders with incomplete coordinates were retained, with
affected distance features assigned NULL.

Seller separation was calculated independently for
multi-seller orders using unique seller pairs.