-- ============================================================================
-- 06_customer_segmentation.sql
-- RFM-based Customer Segmentation for Olist E-Commerce
--
-- Goal: Group customers into meaningful segments using RFM (Recency, Frequency,
-- Monetary) principles so we can tailor marketing and retention strategies.
--
-- Approach:
--   1. Compute raw RFM metrics per customer (unique_id level)
--   2. Score each dimension on a 1–5 scale (NTILE for R and M, fixed order-
--      count thresholds for F), 5 always meaning "best"
--   3. Map score combinations to named segments
--   4. Summarise segment size and average CLV
--
-- NOTE: Using customer_unique_id because one person can have multiple
--       customer_ids (different addresses, same person). Frequency is the
--       number of distinct orders, not order items.
--
-- Recency is measured from the day after the last purchase in the dataset,
-- not a hard-coded date, so no customer gets a negative recency.
-- ============================================================================

WITH

-- --------------------------------------------------------------------------
-- Step 1: Raw metrics per customer
-- --------------------------------------------------------------------------
dataset_end AS (
    SELECT MAX(order_purchase_timestamp)::DATE + 1 AS snapshot_date
    FROM olist_orders_dataset
),

customer_metrics AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id)                          AS order_count,
        SUM(p.payment_value::NUMERIC)                       AS total_spend,
        MAX(o.order_purchase_timestamp)                     AS last_order_date,
        d.snapshot_date - MAX(o.order_purchase_timestamp)::DATE
                                                            AS recency_days  -- date - date = integer days
    FROM olist_customers_dataset c
    JOIN olist_orders_dataset o       ON c.customer_id = o.customer_id
    JOIN olist_order_payments_dataset p ON o.order_id = p.order_id
    CROSS JOIN dataset_end d
    WHERE o.order_status NOT IN ('unavailable', 'canceled')  -- exclude dead orders
    GROUP BY c.customer_unique_id, d.snapshot_date
),

-- --------------------------------------------------------------------------
-- Step 2: Score each dimension 1–5 (higher is always better)
--
-- NTILE(5) gives tile 1 to the FIRST rows in its ORDER BY and tile 5 to the
-- last. So to make 5 = best, the best customers must come LAST:
--
-- Recency:  fewer days = better → ORDER BY recency_days DESC → most recent get 5
-- Monetary: more spend = better → ORDER BY total_spend ASC   → top spenders get 5
--
-- Frequency does NOT use NTILE. About 97% of Olist customers have exactly one
-- order, so NTILE would split identical one-order customers across scores
-- 1–5 at random. Fixed order-count thresholds instead:
--   1 order → 1,  2 orders → 3,  3 orders → 4,  4+ orders → 5
--
-- customer_unique_id is a tie-breaker so reruns give identical scores.
-- --------------------------------------------------------------------------
rfm_scores AS (
    SELECT
        customer_unique_id,
        recency_days,
        order_count,
        total_spend,
        NTILE(5) OVER (ORDER BY recency_days DESC, customer_unique_id) AS r_score,
        CASE
            WHEN order_count >= 4 THEN 5
            WHEN order_count = 3  THEN 4
            WHEN order_count = 2  THEN 3
            ELSE 1
        END                                                          AS f_score,
        NTILE(5) OVER (ORDER BY total_spend ASC, customer_unique_id)  AS m_score
    FROM customer_metrics
),

-- --------------------------------------------------------------------------
-- Step 3: Map score combos to human-readable segment labels
--
-- The logic here is based on common e-commerce RFM playbooks.  Tried to keep
-- it simple — not every combo gets its own bucket.
--
-- TODO(maybe): we could refine "Needs Attention" vs "Hibernating" with some
--              business rules, but this feels good enough for v1.
-- --------------------------------------------------------------------------
customer_segments AS (
    SELECT
        customer_unique_id,
        recency_days,
        order_count,
        total_spend,
        ROUND(total_spend / NULLIF(order_count, 0), 2)  AS avg_order_value,
        r_score,
        f_score,
        m_score,
        (r_score + f_score + m_score)                    AS rfm_total,
        CASE
            -- ⭐ Champions: repeat buyer, bought recently, spent big
            WHEN r_score >= 4 AND f_score >= 3 AND m_score >= 4
                THEN 'Champions'

            -- ❤️ Loyal: repeat buyer, decent recency and spend
            WHEN r_score >= 3 AND f_score >= 3 AND m_score >= 3
                THEN 'Loyal Customers'

            -- ⚠️ At-Risk: repeat buyers we haven't seen in a while
            WHEN r_score <= 2 AND f_score >= 3 AND m_score >= 4
                THEN 'At-Risk VIP'
            WHEN r_score <= 2 AND f_score >= 3
                THEN 'At-Risk'

            -- 🌱 Promising: one recent, high-value order, might grow
            WHEN f_score = 1 AND r_score >= 4 AND m_score >= 4
                THEN 'Promising'

            -- 👋 New: one recent order
            WHEN f_score = 1 AND r_score >= 4
                THEN 'New Customers'

            -- 😐 Needs Attention: middling recency
            WHEN r_score = 3
                THEN 'Needs Attention'

            -- 💤 Lost: one old, low-value order
            WHEN r_score <= 2 AND f_score = 1 AND m_score <= 2
                THEN 'Lost'

            -- 😴 Hibernating: one old order of moderate or high value
            WHEN r_score <= 2 AND f_score = 1
                THEN 'Hibernating'

            -- catch-all (recent repeat buyers with low spend)
            ELSE 'Other'
        END                                             AS segment
    FROM rfm_scores
)

-- --------------------------------------------------------------------------
-- Step 4: Segment summary — size, average metrics, revenue contribution
-- --------------------------------------------------------------------------
SELECT
    segment,
    COUNT(*)                                            AS customer_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)  AS pct_of_customers,
    ROUND(AVG(total_spend), 2)                          AS avg_clv,
    ROUND(AVG(avg_order_value), 2)                      AS avg_order_value,
    ROUND(AVG(recency_days), 0)                         AS avg_recency_days,
    ROUND(AVG(order_count), 1)                          AS avg_order_count,
    ROUND(AVG(r_score), 2)                              AS avg_r_score,
    ROUND(AVG(f_score), 2)                              AS avg_f_score,
    ROUND(AVG(m_score), 2)                              AS avg_m_score,
    -- revenue contribution
    ROUND(SUM(total_spend), 2)                          AS total_revenue,
    ROUND(100.0 * SUM(total_spend) / SUM(SUM(total_spend)) OVER (), 1)
                                                        AS pct_of_revenue
FROM customer_segments
GROUP BY segment
ORDER BY avg_clv DESC;

-- ============================================================================
-- Quick take:
-- Champions + Loyal should make up a small % of customers but a big chunk of
-- revenue.  If "New Customers" is huge, retention is the lever.  If "At-Risk"
-- is large, we should run a re-engagement campaign before they lapse for good.
-- ============================================================================
