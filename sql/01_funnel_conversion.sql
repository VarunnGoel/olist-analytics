-- ============================================================================
-- Funnel Analysis: Order Placed → Payment Approved → Handed to Carrier → Delivered
-- ============================================================================
-- Business question: Where are we losing orders between checkout and the
-- customer's door? This query builds a conversion funnel across the order
-- lifecycle.
--
-- Stage definitions (used identically in all three queries below):
--   Placed     every order in olist_orders_dataset
--   Approved   order_approved_at IS NOT NULL
--   Shipped    order_delivered_carrier_date IS NOT NULL
--   Delivered  order_status = 'delivered'
--
-- Note: the dataset has no session data, so the funnel starts at "order
-- placed". Pre-purchase abandonment is invisible here.
-- ============================================================================

WITH order_funnel AS (
    SELECT
        COUNT(*) AS orders_placed,

        -- Stage 2: Payment approved
        COUNT(*) FILTER (WHERE o.order_approved_at IS NOT NULL) AS payment_approved,

        -- Stage 3: Shipped (handed to carrier)
        COUNT(*) FILTER (WHERE o.order_delivered_carrier_date IS NOT NULL) AS handed_to_carrier,

        -- Stage 4: Delivered to customer
        COUNT(*) FILTER (WHERE o.order_status = 'delivered') AS delivered_successfully
    FROM olist_orders_dataset o   -- one row per order, so COUNT(*) counts orders
)
SELECT
    'Orders Placed' AS funnel_stage,
    orders_placed AS order_count,
    100.0 AS pct_of_orders_placed
FROM order_funnel
UNION ALL
SELECT
    'Payment Approved',
    payment_approved,
    ROUND(100.0 * payment_approved / orders_placed, 1)
FROM order_funnel
UNION ALL
SELECT
    'Handed to Carrier',
    handed_to_carrier,
    ROUND(100.0 * handed_to_carrier / orders_placed, 1)
FROM order_funnel
UNION ALL
SELECT
    'Delivered Successfully',
    delivered_successfully,
    ROUND(100.0 * delivered_successfully / orders_placed, 1)
FROM order_funnel;

-- ============================================================================
-- Funnel by Payment Type
-- ============================================================================
-- I wanted to see if certain payment methods correlate with higher drop-off.
-- Credit card might signal commitment; boleto might have more abandonment.
--
-- An order can have several payment rows (e.g. credit_card + voucher). Joining
-- all of them would count that order once under each method, so the group
-- totals would add up to more than the total order count. Instead each order
-- is assigned the method of its first payment (lowest payment_sequential).
-- Orders with no payment row show up as payment_type NULL.

WITH order_payment_type AS (
    SELECT DISTINCT ON (order_id)
        order_id,
        payment_type
    FROM olist_order_payments_dataset
    ORDER BY order_id, payment_sequential
),

payment_funnel AS (
    SELECT
        pt.payment_type,
        COUNT(*) AS orders_placed,
        COUNT(*) FILTER (WHERE o.order_approved_at IS NOT NULL) AS approved,
        COUNT(*) FILTER (WHERE o.order_delivered_carrier_date IS NOT NULL) AS shipped,
        COUNT(*) FILTER (WHERE o.order_status = 'delivered') AS delivered
    FROM olist_orders_dataset o
    LEFT JOIN order_payment_type pt ON o.order_id = pt.order_id
    GROUP BY pt.payment_type
)
SELECT
    payment_type,
    orders_placed,
    approved,
    shipped,
    delivered,
    ROUND(100.0 * approved  / NULLIF(orders_placed, 0), 1) AS approval_rate,
    ROUND(100.0 * delivered / NULLIF(orders_placed, 0), 1) AS completion_rate
FROM payment_funnel
ORDER BY orders_placed DESC;

-- ============================================================================
-- Funnel by Week (trend over time)
-- ============================================================================
-- Checking if the funnel has been improving or degrading over time.
-- The last few weeks of the dataset will look worse simply because recent
-- orders had not been delivered yet when the data was extracted.

WITH weekly_funnel AS (
    SELECT
        DATE_TRUNC('week', o.order_purchase_timestamp) AS week_start,
        COUNT(*) AS orders_placed,
        COUNT(*) FILTER (WHERE o.order_approved_at IS NOT NULL) AS approved,
        COUNT(*) FILTER (WHERE o.order_status = 'delivered') AS delivered
    FROM olist_orders_dataset o
    WHERE o.order_purchase_timestamp >= '2017-01-01'
    GROUP BY DATE_TRUNC('week', o.order_purchase_timestamp)
)
SELECT
    week_start,
    orders_placed,
    approved,
    delivered,
    ROUND(100.0 * approved / NULLIF(orders_placed, 0), 1) AS approval_rate,
    ROUND(100.0 * delivered / NULLIF(orders_placed, 0), 1) AS delivery_completion_rate
FROM weekly_funnel
ORDER BY week_start;
