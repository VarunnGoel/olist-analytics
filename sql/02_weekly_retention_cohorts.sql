-- ============================================================================
-- Weekly Retention Cohorts
-- ============================================================================
-- Business question: Once a customer makes their first purchase, do they come
-- back? This builds a weekly cohort table showing retention over time.
--
-- Reading notes:
--   * Week 0 is 100% by definition (every customer orders in their cohort week).
--   * Recent cohorts are right-censored: a cohort that started 5 weeks before
--     the data ends can only show offsets 0–5. Compare cohorts only on the
--     offsets that all of them can reach.
-- ============================================================================

WITH customer_first_purchase AS (
    -- Find each customer's first order date (their "cohort date")
    SELECT
        c.customer_unique_id,
        MIN(o.order_purchase_timestamp) AS first_purchase_date,
        DATE_TRUNC('week', MIN(o.order_purchase_timestamp)) AS cohort_week
    FROM olist_orders_dataset o
    JOIN olist_customers_dataset c ON o.customer_id = c.customer_id
    GROUP BY c.customer_unique_id
),

customer_orders AS (
    -- All orders with their week offset from the customer's first purchase
    SELECT
        c.customer_unique_id,
        cf.cohort_week,
        o.order_purchase_timestamp,
        DATE_TRUNC('week', o.order_purchase_timestamp) AS order_week,
        (DATE_TRUNC('week', o.order_purchase_timestamp)::DATE - cf.cohort_week::DATE) / 7 AS week_offset
    FROM olist_orders_dataset o
    JOIN olist_customers_dataset c ON o.customer_id = c.customer_id
    JOIN customer_first_purchase cf ON c.customer_unique_id = cf.customer_unique_id
),

cohort_base AS (
    -- Count of unique customers in each cohort (denominator for retention)
    SELECT
        cohort_week,
        COUNT(DISTINCT customer_unique_id) AS cohort_size
    FROM customer_first_purchase
    GROUP BY cohort_week
),

weekly_retention AS (
    -- For each cohort, count how many unique customers ordered in week N
    SELECT
        cf.cohort_week,
        co.week_offset,
        COUNT(DISTINCT co.customer_unique_id) AS active_customers
    FROM customer_orders co
    JOIN customer_first_purchase cf ON co.customer_unique_id = cf.customer_unique_id
    GROUP BY cf.cohort_week, co.week_offset
)
SELECT
    r.cohort_week,
    b.cohort_size,
    r.week_offset,
    r.active_customers,
    ROUND(100.0 * r.active_customers / NULLIF(b.cohort_size, 0), 1) AS retention_pct
FROM weekly_retention r
JOIN cohort_base b ON r.cohort_week = b.cohort_week
WHERE r.week_offset >= 0
ORDER BY r.cohort_week, r.week_offset;
