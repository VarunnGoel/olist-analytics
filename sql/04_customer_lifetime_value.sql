-- ============================================================================
-- Customer Lifetime Value (CLV) Analysis
-- ============================================================================
-- Business question: How much revenue does the average customer generate
-- over their lifetime with us? This helps inform acquisition spend limits.
--
-- "CLV" here is historical revenue per customer (sum of payments to date):
-- no margin, no discounting, no forecast of future orders.
--
-- Notes:
--   * Canceled and unavailable orders are excluded, consistent with the churn,
--     segmentation and time-between-orders scripts.
--   * Payments are joined at payment-row grain (an order can have several
--     rows, e.g. credit card + voucher). SUM over those rows is the order's
--     total; COUNT(DISTINCT order_id) keeps the order count correct.
--   * payment_value is cast to NUMERIC so ROUND(x, 2) works whether the CSV
--     was loaded as NUMERIC or DOUBLE PRECISION.
--   * A customer whose orders have no payment row gets 0 revenue instead of
--     NULL, so they are not silently dropped from the averages.
-- ============================================================================

WITH customer_revenue AS (
    -- Total spend per unique customer across all their orders
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS total_orders,
        COALESCE(SUM(p.payment_value::NUMERIC), 0) AS total_revenue,
        MIN(o.order_purchase_timestamp) AS first_order_date,
        MAX(o.order_purchase_timestamp) AS last_order_date
    FROM olist_orders_dataset o
    JOIN olist_customers_dataset c ON o.customer_id = c.customer_id
    LEFT JOIN olist_order_payments_dataset p ON o.order_id = p.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
)
SELECT
    -- Overall CLV metrics
    COUNT(DISTINCT customer_unique_id) AS total_customers,
    ROUND(AVG(total_revenue), 2) AS avg_lifetime_value,
    ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY total_revenue))::NUMERIC, 2) AS median_lifetime_value,
    ROUND(MAX(total_revenue), 2) AS max_lifetime_value,
    ROUND(STDDEV(total_revenue), 2) AS std_dev_lifetime_value,

    -- Average order metrics
    ROUND(AVG(total_orders), 2) AS avg_orders_per_customer,
    -- average of each customer's own AOV (one vote per customer)
    ROUND(AVG(total_revenue / NULLIF(total_orders, 0)), 2) AS avg_order_value,
    -- order-weighted AOV: total revenue / total orders (one vote per order)
    ROUND(SUM(total_revenue) / NULLIF(SUM(total_orders), 0), 2) AS avg_order_value_weighted
FROM customer_revenue;

-- ============================================================================
-- CLV by Customer Segment
-- ============================================================================

WITH customer_revenue AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS total_orders,
        COALESCE(SUM(p.payment_value::NUMERIC), 0) AS total_revenue,
        MIN(o.order_purchase_timestamp) AS first_order,
        MAX(o.order_purchase_timestamp) AS last_order
    FROM olist_orders_dataset o
    JOIN olist_customers_dataset c ON o.customer_id = c.customer_id
    LEFT JOIN olist_order_payments_dataset p ON o.order_id = p.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
)
SELECT
    CASE
        WHEN total_orders = 1 THEN 'One-time Buyer'
        WHEN total_orders = 2 THEN 'Two-time Buyer'
        WHEN total_orders BETWEEN 3 AND 4 THEN 'Multi-time Buyer'
        WHEN total_orders >= 5 THEN 'Loyal Buyer'
    END AS segment,
    COUNT(DISTINCT customer_unique_id) AS customer_count,
    ROUND(AVG(total_revenue), 2) AS avg_clv,
    ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY total_revenue))::NUMERIC, 2) AS median_clv,
    ROUND(MAX(total_revenue), 2) AS max_clv
FROM customer_revenue
GROUP BY
    CASE
        WHEN total_orders = 1 THEN 'One-time Buyer'
        WHEN total_orders = 2 THEN 'Two-time Buyer'
        WHEN total_orders BETWEEN 3 AND 4 THEN 'Multi-time Buyer'
        WHEN total_orders >= 5 THEN 'Loyal Buyer'
    END
ORDER BY avg_clv DESC;
