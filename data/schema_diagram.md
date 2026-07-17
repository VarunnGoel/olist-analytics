# Olist Dataset Schema

## Entity Relationship

```
┌─────────────────────┐       ┌─────────────────────────┐
│   olist_customers    │       │   olist_geolocation     │
├─────────────────────┤       ├─────────────────────────┤
│ customer_id (PK)    │       │ geolocation_zip_prefix  │
│ customer_unique_id  │       │ geolocation_lat         │
│ customer_zip_prefix │───────│ geolocation_lng         │
│ customer_city       │       │ geolocation_city        │
│ customer_state      │       │ geolocation_state       │
└─────────┬───────────┘       └─────────────────────────┘
          │
          │ 1:N
          ▼
┌─────────────────────┐       ┌─────────────────────────┐
│   olist_orders      │       │  olist_order_items      │
├─────────────────────┤       ├─────────────────────────┤
│ order_id (PK)       │──────>│ order_id (FK)           │
│ customer_id (FK)    │       │ order_item_id            │
│ order_status        │       │ product_id (FK)          │
│ order_purchase_timestamp    │ seller_id                │
│ order_approved_at   │       │ price                    │
│ order_delivered_carrier_date│ freight_value            │
│ order_delivered_customer_date│─────────────────────────┘
│ order_estimated_delivery_date│
└─────────────────────┘
         │
         │ 1:N
         ▼
┌─────────────────────┐       ┌─────────────────────────┐
│  olist_order_payments│      │  olist_order_reviews    │
├─────────────────────┤       ├─────────────────────────┤
│ order_id (FK)       │       │ review_id               │
│ payment_sequential  │       │ order_id (FK)           │
│ payment_type        │       │ review_score (1-5)      │
│ payment_installments│       │ review_comment_title    │
│ payment_value       │       │ review_comment_message  │
└─────────────────────┘       │ review_creation_date   │
                              │ review_answer_timestamp │
                              └─────────────────────────┘
```

## Notes

- **Table names.** The boxes use short names. The SQL uses the Kaggle CSV names: `olist_customers_dataset`, `olist_orders_dataset`, `olist_order_items_dataset`, `olist_order_payments_dataset`, `olist_order_reviews_dataset`, `olist_geolocation_dataset`.
- **Customers → orders.** `customer_id` is issued per order, so in practice each `customer_id` has exactly one order. The same person across orders is identified by `customer_unique_id`, which is the key used for all customer-level analysis.
- **Orders → payments is 1:N.** An order can have several payment rows (`payment_sequential` 1, 2, ...), for example a credit card plus a voucher. Sum payments per order before averaging, and don't count orders after joining payments without `DISTINCT`.
- **Tables used by the SQL.** The scripts in `sql/` use orders, customers and payments only. Items, reviews, products, sellers and geolocation are documented here for context.
