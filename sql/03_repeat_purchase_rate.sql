-- ============================================================================
-- Repeat Purchase Rate
-- ============================================================================
-- Business question: What percentage of customers come back for a second,
-- third, or Nth order? This tells us how sticky the platform is.
-- ============================================================================

WITH customer_order_counts AS (
    -- Count total orders per unique customer
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS total_orders
    FROM olist_orders_dataset o
    JOIN olist_customers_dataset c ON o.customer_id = c.customer_id
    GROUP BY c.customer_unique_id
),

order_distribution AS (
    SELECT
        total_orders,
        COUNT(DISTINCT customer_unique_id) AS customer_count
    FROM customer_order_counts
    GROUP BY total_orders
)
SELECT
    total_orders AS order_count,
    customer_count,
    ROUND(100.0 * customer_count / SUM(customer_count) OVER (), 2) AS pct_of_customers,
    ROUND(100.0 * SUM(customer_count) OVER (ORDER BY total_orders) / SUM(customer_count) OVER (), 2) AS cumulative_pct
FROM order_distribution
ORDER BY total_orders;

-- ============================================================================
-- Repeat Purchase Summary
-- ============================================================================

WITH customer_order_counts AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS total_orders
    FROM olist_orders_dataset o
    JOIN olist_customers_dataset c ON o.customer_id = c.customer_id
    GROUP BY c.customer_unique_id
)
SELECT
    CASE
        WHEN total_orders = 1 THEN 'One-time'
        WHEN total_orders = 2 THEN 'Repeat (2)'
        WHEN total_orders BETWEEN 3 AND 4 THEN 'Repeat (3-4)'
        WHEN total_orders >= 5 THEN 'Loyal (5+)'
    END AS customer_segment,
    COUNT(DISTINCT customer_unique_id) AS customer_count,
    ROUND(100.0 * COUNT(DISTINCT customer_unique_id) / SUM(COUNT(DISTINCT customer_unique_id)) OVER (), 1) AS pct_of_total
FROM customer_order_counts
GROUP BY
    CASE
        WHEN total_orders = 1 THEN 'One-time'
        WHEN total_orders = 2 THEN 'Repeat (2)'
        WHEN total_orders BETWEEN 3 AND 4 THEN 'Repeat (3-4)'
        WHEN total_orders >= 5 THEN 'Loyal (5+)'
    END
ORDER BY customer_count DESC;
