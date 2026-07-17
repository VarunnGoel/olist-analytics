-- ============================================================================
-- Churn Analysis
-- ============================================================================
-- Business question: After a customer's last order, how long until we
-- consider them churned? What patterns precede churn?
--
-- Two views:
--   Part A  Churn status from recency: days since the customer's last order,
--           measured from the last purchase date in the dataset.
--           0–90 days = Active, 91–180 = At Risk, 180+ = Churned.
--   Part B  Purchase-frequency segments: average gap between a customer's
--           consecutive orders (only defined for repeat customers).
--
-- Olist has no "account closed" event, so churn is inferred, not observed.
-- Customers whose last order is close to the end of the data are right-
-- censored: they look Active only because we cannot see far enough ahead.
-- ============================================================================

-- ============================================================================
-- Part A: Churn status by recency
-- ============================================================================

WITH customer_orders AS (
    SELECT
        c.customer_unique_id,
        o.order_id,
        o.order_purchase_timestamp
    FROM olist_orders_dataset o
    JOIN olist_customers_dataset c ON o.customer_id = c.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),

dataset_end AS (
    -- Measure recency from the last purchase in the data, not from today
    SELECT MAX(order_purchase_timestamp) AS snapshot_date
    FROM customer_orders
),

customer_recency AS (
    SELECT
        co.customer_unique_id,
        COUNT(DISTINCT co.order_id) AS total_orders,
        MAX(co.order_purchase_timestamp) AS last_order_date,
        EXTRACT(EPOCH FROM (d.snapshot_date - MAX(co.order_purchase_timestamp))) / 86400.0
            AS days_since_last_order
    FROM customer_orders co
    CROSS JOIN dataset_end d
    GROUP BY co.customer_unique_id, d.snapshot_date
)
SELECT
    CASE
        WHEN days_since_last_order <= 90  THEN '1. Active (0-90 days)'
        WHEN days_since_last_order <= 180 THEN '2. At Risk (91-180 days)'
        ELSE '3. Churned (180+ days)'
    END AS churn_status,
    COUNT(*) AS customer_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_customers,
    ROUND(AVG(total_orders), 2) AS avg_orders,
    ROUND(100.0 * AVG(CASE WHEN total_orders > 1 THEN 1 ELSE 0 END), 1) AS pct_repeat_customers
FROM customer_recency
GROUP BY 1
ORDER BY 1;

-- ============================================================================
-- Part B: Purchase-frequency segments
-- ============================================================================

WITH customer_orders AS (
    -- All orders per customer with timestamps
    SELECT
        c.customer_unique_id,
        o.order_id,
        o.order_purchase_timestamp
    FROM olist_orders_dataset o
    JOIN olist_customers_dataset c ON o.customer_id = c.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),

customer_order_gaps AS (
    -- Gap to the previous order using LAG, converted to days.
    -- (timestamp - timestamp is an INTERVAL in PostgreSQL; comparing an
    --  interval with a number like 30 is an error, so convert to days first.)
    SELECT
        customer_unique_id,
        order_purchase_timestamp,
        EXTRACT(EPOCH FROM (
            order_purchase_timestamp
            - LAG(order_purchase_timestamp) OVER (
                PARTITION BY customer_unique_id ORDER BY order_purchase_timestamp
              )
        )) / 86400.0 AS days_since_prev_order
    FROM customer_orders
),

customer_summary AS (
    SELECT
        customer_unique_id,
        COUNT(*) AS total_orders,
        MIN(order_purchase_timestamp) AS first_order_date,
        MAX(order_purchase_timestamp) AS last_order_date,
        AVG(days_since_prev_order) AS avg_days_between_orders   -- NULL for one-time buyers
    FROM customer_order_gaps
    GROUP BY customer_unique_id
)

-- Final frequency segmentation
SELECT
    CASE
        WHEN total_orders = 1 THEN 'One-time Buyer'
        WHEN avg_days_between_orders <= 30 THEN 'Frequent Buyer'
        WHEN avg_days_between_orders <= 60 THEN 'Moderate Buyer'
        ELSE 'Infrequent Buyer'
    END AS purchase_frequency,
    COUNT(*) AS customer_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_customers,
    ROUND(AVG(avg_days_between_orders)::NUMERIC, 1) AS avg_gap_days
FROM customer_summary
GROUP BY 1
ORDER BY customer_count DESC;
