# Methodology

**Author:** Varun Goel  
**Date:** July 2026

---

This document covers how the analysis was done, what tools were used, and — just as importantly — where the analysis falls short. I've tried to be upfront about the limitations so nobody reads more into the numbers than they should.

---

## 1. Data Source

The analysis uses the **Olist Brazilian E-Commerce** public dataset, available on Kaggle. Olist is a Brazilian marketplace that connects small and medium businesses to buyers across the country. The dataset covers approximately 100,000 orders placed between September 2016 and October 2018.

The dataset includes nine CSV tables:

- **olist_orders_dataset** — Order-level data (purchase timestamp, approval, carrier hand-off, delivery, status)
- **olist_order_items_dataset** — Item-level data per order (product, price, freight)
- **olist_order_payments_dataset** — Payment transactions per order (type, installments, value)
- **olist_order_reviews_dataset** — Customer reviews (score, comment, timestamps)
- **olist_customers_dataset** — Customer data (unique ID, city, state)
- **olist_products_dataset** — Product metadata (category, dimensions, weight)
- **olist_sellers_dataset** — Seller data (ID, city, state)
- **olist_geolocation_dataset** — ZIP code lat/lon data (used for mapping)
- **product_category_name_translation** — Portuguese-to-English category mapping

The dataset is publicly available on Kaggle and was originally published by Olist as part of a community data initiative. It's a solid dataset for analysis, but it's worth noting it's a few years old now (2016-2018) and the Brazilian e-commerce landscape has evolved since then.

---

## 2. Tech Stack

| Tool | Purpose |
|------|---------|
| **PostgreSQL** | All data querying, transformation, and aggregation. The SQL queries live in the `sql/` directory and cover funnel analysis, cohort retention, CLV, churn, segmentation, and inter-purchase timing. |

I chose PostgreSQL because the dataset is relational and the queries involve window functions, CTEs, and percentile calculations that are well-supported in Postgres.

---

## 3. Analysis Approach

### Funnel Analysis

I tracked orders through each lifecycle stage: order placed → payment approved → handed to carrier → delivered successfully. The funnel query (01_funnel_conversion.sql) counts orders at each stage and calculates the percentage relative to orders placed. The stage definitions are the same in all three funnel queries: approved means `order_approved_at` is set, shipped means `order_delivered_carrier_date` is set, and delivered means `order_status = 'delivered'`. I also broke it down by payment type and over time (weekly) to see if certain payment methods or time periods had different drop-off patterns. For the payment-type split, each order is assigned the method of its first payment row, because an order paid with, say, a credit card plus a voucher would otherwise be counted once under each method.

The funnel is built on order-level data, not session-level data. This is an important distinction — we can't see how many people started the checkout process and abandoned it before placing an order. The funnel starts at "order placed," which means we're blind to pre-purchase abandonment. More on this in the limitations section.

### Cohort Analysis

I grouped customers by the week of their first purchase (their "cohort week") and then tracked how many of them placed an order in each subsequent week. The cohort retention query (02_weekly_retention_cohorts.sql) uses a self-join approach: it finds each customer's first purchase date, truncates it to the week level, then joins back to all their orders to calculate a week offset. The result is a retention matrix where each row is a cohort and each column is a week offset.

One thing I debated: whether to use weekly or monthly cohorts. Weekly gives more granularity but creates sparse data for smaller cohorts. Monthly is cleaner but hides early drop-off patterns. I went with weekly for the detail and accepted that some late-stage cells would be noisy. Recent cohorts are also right-censored — a cohort that starts a few weeks before the data ends can only show those few weeks — so cohorts should be compared only on offsets they can all reach.

### Churn Analysis

The churn script (05_churn_analysis.sql) has two parts. Part A labels each customer by days since their last order, measured from the last purchase date in the dataset: 0–90 days is Active, 91–180 is At Risk, and over 180 is Churned. Part B groups repeat customers by their average gap between consecutive orders (Frequent ≤ 30 days, Moderate ≤ 60, Infrequent beyond that); one-time buyers have no gap and get their own group.

### RFM Segmentation

The segmentation (06_customer_segmentation.sql) uses a classic RFM framework, with 5 always meaning "best":
- **Recency:** Days since last order, measured from the day after the last purchase in the dataset. Scored 1–5 with `NTILE(5)`; 5 = most recent fifth of customers.
- **Frequency:** Number of distinct orders. Scored with fixed thresholds: 1 order = 1, 2 orders = 3, 3 orders = 4, 4+ orders = 5.
- **Monetary:** Total spend. Scored 1–5 with `NTILE(5)`; 5 = top fifth by spend.

Two details matter here. First, `NTILE` gives tile 1 to the first rows in its `ORDER BY`, so recency is ordered from oldest to newest and spend from lowest to highest — that way the best customers land in tile 5. Second, frequency doesn't use `NTILE` at all: the overwhelming majority of customers have exactly one order, so `NTILE` would scatter identical one-order customers across scores 1–5 at random. Fixed thresholds keep every one-order customer at F = 1.

A CASE statement then maps score combinations to named segments: Champions, Loyal Customers, At-Risk VIP, At-Risk, Promising, New Customers, Needs Attention, Lost, Hibernating, and Other. Because F ≥ 3 requires at least two orders, Champions, Loyal Customers and the At-Risk groups are all repeat buyers; Promising, New, Hibernating and Lost are one-order customers split by recency and spend.

The segment mapping logic is based on common e-commerce RFM playbooks, but I made some judgment calls on where to draw the boundaries. For example, I defined "Champions" as customers with R ≥ 4, F ≥ 3 (two or more orders), and M ≥ 4. Tightening that to R = 5 would shrink the segment to almost nothing. The exact boundaries are somewhat arbitrary — I'd recommend revisiting them with the product team to see if the segments feel right.

---

## 4. Assumptions & Caveats

These are the assumptions I made that could affect the conclusions. I'm listing them here so anyone reading the analysis can decide how much weight to give each finding.

- **"Customer" = unique `customer_unique_id`.** The Olist dataset has two customer identifiers: `customer_id` (issued per order, so the same person gets a new one on every order) and `customer_unique_id` (stable per person). I used `customer_unique_id` for all customer-level analysis. Counting `customer_id` instead would make every repeat buyer look like several one-time buyers.

- **"CLV" is historical revenue.** The CLV script (04_customer_lifetime_value.sql) sums each customer's payments to date. It has no margin, no discounting and no forecast of future orders, so it's a floor on lifetime value, not a prediction.

- **No browsing behavior data.** The dataset only captures completed orders. We can't see what products customers viewed, how long they spent on the site, what they added to cart and removed, or where they entered the funnel. This is a significant blind spot — we're analyzing the behavior of people who already converted, not the much larger pool of people who visited and left.

- **Churn is inferred, not observed.** The dataset doesn't include a "customer cancelled" or "churned" event. I defined churn based on the time since a customer's last order relative to the last purchase date in the dataset. A customer who hasn't ordered in 90+ days is classified as "at risk"; 180+ days is "churned." This is a reasonable heuristic, but it means some customers who simply paused their buying (e.g., seasonal shoppers) get misclassified as churned.

- **Dataset ends October 2018.** The data stops at a fixed point in time. Customers who placed their last order in September 2018 might have ordered again in November 2018 — we just can't see it. This means churn rates are likely overestimated, especially for customers whose last order was near the dataset boundary.

---

## 5. Data Quality Notes

I ran some basic validation checks before diving into the analysis. Here's what I found:

- **Missing delivery dates:** Some orders in the dataset have a null `order_delivered_customer_date` even when the order status is "delivered." This affects about 2-3% of records. The funnel's "delivered" stage uses `order_status`, so these orders still count as delivered there; any delivery-time calculation should exclude them.

- **Review scores are self-selected.** Customers who leave a score or a written comment are probably not representative — they're either very happy or very unhappy, and the middle is under-represented. Any analysis of review scores should account for this selection bias. (The SQL in this repo doesn't analyze reviews.)

- **Payments.** An order can have several payment rows (installments are one row, but a card plus a voucher is two), so payments are summed per order before anything is averaged. Orders with no payment row are treated as zero revenue in the CLV script rather than silently dropped.

- **Order status edge cases.** A small number of orders have statuses like "unavailable" or "canceled" — about 1-2% of orders. They stay in the funnel (they are the drop-off), but the CLV, churn, segmentation and time-between-orders scripts exclude them.

- **Geolocation data is approximate.** The geolocation table maps ZIP code prefixes to lat/lon coordinates, often with several coordinates per prefix. This is fine for state-level mapping but not precise enough for city-level or neighborhood-level analysis.

---

## 6. Limitations & Future Work

No analysis is perfect, and this one has its share of gaps. Here's what I'd want to improve if I had more time, more data, or a bigger budget.

### What We Can't See

The biggest limitation is the lack of pre-purchase data. The Olist dataset only contains completed orders — we have no information about:
- Website visits or sessions
- Product page views
- Cart additions or abandonments
- Search queries
- How customers found the marketplace (organic search, paid ads, social media, direct)

This means our funnel starts at "order placed," not "user visited site." The real drop-off from visit to purchase is probably much larger than what we see in our data. We're measuring the tip of the iceberg.

### What We Can't Explain

The data tells us *what* customers do, but not *why*. Why do 91.6% of customers never return? Is it because they didn't like the product? Because they found a cheaper option? Because they only needed a one-time purchase? The dataset doesn't capture satisfaction beyond the self-selected review scores, and those are biased. Customer surveys would be invaluable here — a simple "why didn't you come back?" email to one-time buyers could yield insights that no amount of SQL can extract.

### What We Can't Generalize

The dataset covers 2016-2018. Brazilian e-commerce has grown significantly since then — pandemic-era shifts, payment method evolution (Pix launched in 2020), and logistics improvements all mean the 2016-2018 patterns may not hold today. The repeat purchase rate of 8.4% might be higher or lower in the current market. I'd treat these findings as directional, not predictive.

### What We Can't Separate

**Marketplace dynamics.** Olist is a marketplace, not a direct retailer. Customer behavior is influenced by seller quality, shipping times, and product availability — factors that Olist doesn't fully control. Some of the drop-off we see may be seller-specific rather than platform-specific. The dataset doesn't let us easily separate these effects.

### Future Work

If I had another sprint on this analysis, here's what I'd tackle:

1. **Integrate website analytics data.** Connecting the order data to Google Analytics or similar would let us build a true end-to-end funnel from visit to repeat purchase. The current analysis starts at "order placed," which misses the biggest drop-off point (visit to purchase).

2. **Customer surveys.** The data tells us what customers do, but not why. A targeted survey to one-time buyers ("Why didn't you come back?") and to loyal customers ("What keeps you here?") would fill in the biggest gap in this analysis. Even a 5% response rate from a sample of 5,000 customers would yield 250 responses — enough for qualitative insights.

3. **Seller-level analysis.** The current analysis is customer-centric. A seller-side analysis could reveal whether certain sellers have systematically higher return rates, longer delivery times, or lower review scores — and whether those patterns drive customer churn. If a customer's first experience is with a slow seller, they might blame the platform, not the seller.

4. **Real-time or near-real-time data.** The dataset is static (2016-2018). A production analytics pipeline with streaming or daily-updated data would let us track whether the recommendations in this document are actually working, and adjust course in weeks instead of months.
