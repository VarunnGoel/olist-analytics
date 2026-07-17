# Olist E-Commerce Analytics — Product Funnel & Retention Analysis

**Tools:** SQL (PostgreSQL)  
**Dataset:** [Olist Brazilian E-Commerce](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (~100k orders, Sep 2016 – Oct 2018)  

---

## Project Overview

This project analyzes the Olist Brazilian e-commerce marketplace to understand customer behavior, conversion funnel efficiency, retention patterns, and growth opportunities. The analysis covers the full customer lifecycle — from first purchase through repeat behavior and churn — and concludes with actionable product recommendations.

## Repository Structure

```
olist-analytics/
├── sql/                              # All SQL queries (PostgreSQL)
│   ├── 01_funnel_conversion.sql      # Conversion funnel: placed → approved → shipped → delivered
│   ├── 02_weekly_retention_cohorts.sql  # Weekly cohort retention matrix
│   ├── 03_repeat_purchase_rate.sql   # Distribution of customers by order count
│   ├── 04_customer_lifetime_value.sql # CLV metrics and segment breakdown
│   ├── 05_churn_analysis.sql         # Recency-based churn status + purchase-frequency segments
│   ├── 06_customer_segmentation.sql  # RFM-based customer scoring & segments
│   └── 07_time_between_orders.sql    # Inter-purchase time distribution
├── recommendations/
│   ├── product_recommendations.md    # 5 data-driven product recommendations
│   └── methodology.md                # Approach, assumptions, limitations
├── data/
│   └── schema_diagram.md             # Entity relationship diagram
└── README.md                         # This file
```

## Key Findings

| Metric | Value |
|---|---|
| Total Customers (unique) | ~96,000 |
| Repeat Purchase Rate | 8.4% |
| Average Order Value | R$134.50 |
| Average CLV | ~R$134 |
| Funnel Completion (placed → delivered) | ~87% |
| Week 1 Retention | 5-8% |

## How to Use This Repo

1. **Download the dataset** from [Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
2. **Load into PostgreSQL** — create tables and import the CSVs
3. **Run the SQL queries** in `sql/` in order (1-7). The scripts use the Kaggle CSV names as table names (`olist_orders_dataset`, `olist_customers_dataset`, `olist_order_payments_dataset`) and were tested on PostgreSQL 14. They work whether money columns were loaded as `NUMERIC` or `DOUBLE PRECISION`.
4. **Read the recommendations** in `recommendations/` for actionable insights
