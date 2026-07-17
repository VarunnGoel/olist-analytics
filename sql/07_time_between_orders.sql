-- ============================================================================
-- 07_time_between_orders.sql
-- Time Between Consecutive Orders — Purchase Cycle Analysis
--
-- Why this matters:
--   Knowing how long customers wait between orders helps set expectations for
--   re-engagement campaigns and subscription-style messaging.  If the gap
--   between 1st→2nd purchase is wide, we might need a nudge (coupon, reminder)
--   around the typical re-order window.
--
-- Uses LAG() to grab the previous order date for each customer, then computes
-- the gap in days.
--
-- Two result sets: (1) gap distribution by bucket, (2) gap statistics by
-- purchase transition (1 → 2, 2 → 3, ...).  Each query carries its own CTEs,
-- so either one can be run on its own.
-- ============================================================================


-- ============================================================================
-- 1) Gap distribution overview
-- ============================================================================

WITH

-- --------------------------------------------------------------------------
-- Get every order per customer, ordered chronologically, with a row number so
-- we can talk about "1st purchase", "2nd purchase", etc.
--
-- Joining on customer_unique_id (not customer_id) to track the same person
-- across different delivery addresses.
-- --------------------------------------------------------------------------
customer_orders AS (
    SELECT
        c.customer_unique_id,
        o.order_id,
        o.order_purchase_timestamp::DATE              AS order_date,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp, o.order_id
        )                                             AS order_seq
    FROM olist_customers_dataset c
    JOIN olist_orders_dataset o ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),

-- --------------------------------------------------------------------------
-- LAG FTW: bring the previous order date into the same row, then calculate
-- the gap in days.  In PostgreSQL, date - date is already an integer number
-- of days, so no EXTRACT is needed (EXTRACT on an integer is an error).
-- --------------------------------------------------------------------------
order_gaps AS (
    SELECT
        customer_unique_id,
        order_seq,
        order_date,
        LAG(order_date) OVER w                        AS prev_order_date,
        order_date - LAG(order_date) OVER w           AS gap_days
    FROM customer_orders
    WINDOW w AS (PARTITION BY customer_unique_id ORDER BY order_seq)
),

-- Only keep rows that actually have a gap (skip the first order per customer)
gaps_only AS (
    SELECT *
    FROM order_gaps
    WHERE gap_days IS NOT NULL
),

-- --------------------------------------------------------------------------
-- Distribution buckets for the gap lengths
-- --------------------------------------------------------------------------
bucketed AS (
    SELECT
        CASE
            WHEN gap_days <= 7  THEN 1
            WHEN gap_days <= 14 THEN 2
            WHEN gap_days <= 30 THEN 3
            WHEN gap_days <= 60 THEN 4
            ELSE 5
        END                                           AS bucket_order,
        gap_days
    FROM gaps_only
)
SELECT
    CASE bucket_order
        WHEN 1 THEN '0–7 days'
        WHEN 2 THEN '8–14 days'
        WHEN 3 THEN '15–30 days'
        WHEN 4 THEN '31–60 days'
        ELSE        '60+ days'
    END                                               AS gap_bucket,
    COUNT(*)                                          AS gap_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_gaps,
    CASE bucket_order
        WHEN 1 THEN 'Quick re-order — weekly shoppers'
        WHEN 2 THEN 'Bi-weekly cycle'
        WHEN 3 THEN 'Monthly-ish'
        WHEN 4 THEN 'Every other month'
        ELSE        'Infrequent — seasonal or one-off?'
    END                                               AS interpretation
FROM bucketed
GROUP BY bucket_order
ORDER BY bucket_order;


-- ============================================================================
-- 2) Average gap by purchase sequence
-- Question: do customers buy faster between 1→2 and 2→3?
-- ============================================================================

WITH

customer_orders AS (
    SELECT
        c.customer_unique_id,
        o.order_id,
        o.order_purchase_timestamp::DATE              AS order_date,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp, o.order_id
        )                                             AS order_seq
    FROM olist_customers_dataset c
    JOIN olist_orders_dataset o ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),

gaps_only AS (
    SELECT *
    FROM (
        SELECT
            customer_unique_id,
            order_seq,
            order_date - LAG(order_date) OVER (
                PARTITION BY customer_unique_id
                ORDER BY order_seq
            )                                         AS gap_days
        FROM customer_orders
    ) g
    WHERE gap_days IS NOT NULL
)
SELECT
    CONCAT(order_seq - 1, ' → ', order_seq)           AS purchase_transition,
    COUNT(*)                                          AS num_observations,
    ROUND(AVG(gap_days), 1)                           AS avg_gap_days,
    -- PostgreSQL has no MEDIAN(); PERCENTILE_CONT returns double precision,
    -- so cast to NUMERIC before ROUND(x, 1)
    ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY gap_days))::NUMERIC, 1)
                                                      AS median_gap_days,
    ROUND(STDDEV(gap_days), 1)                        AS stddev_gap_days,
    MIN(gap_days)                                     AS min_gap_days,
    MAX(gap_days)                                     AS max_gap_days
FROM gaps_only
GROUP BY order_seq
ORDER BY order_seq;

-- ============================================================================
-- Reading the output:
--
-- If avg_gap shrinks between 1→2 and 2→3, it suggests that once a customer
-- figures out the platform, they come back faster.  That's a good sign for
-- retention efforts.
--
-- If 60+ days is the biggest bucket, a lot of customers are placing orders
-- very sporadically — which is fine for a marketplace but not great if we
-- wanted a subscription model.
--
-- Same-day repeat orders (gap 0) count as gaps too.  They land in the 0–7 day
-- bucket and pull the 1 → 2 median down, so check how many there are before
-- reading that median as "how fast people come back".
--
-- Later transitions (4 → 5 and beyond) have very few observations; treat
-- their averages as anecdotes, not trends.
--
-- TODO: slice this by category too.  I bet electronics have wider gaps than
--       home goods or pet supplies.
-- ============================================================================
