# Source to target mapping

This document maps every column in the core star schema back to the raw
source column it comes from, with the rule applied on the way. Layer names
match the dbt folders: `stg` = staging, `int` = intermediate.

Source systems:

| Source | Tables | Notes |
| --- | --- | --- |
| shop (store database export) | raw_customers, raw_products, raw_orders, raw_order_items | raw_orders can contain the same order twice (about 2% of rows) |
| payments (payment provider export) | raw_payments | amounts in cents, one order can have two payments (gift card + card) |
| seed | country_codes | static lookup kept in the repo |

## dim_customers (grain: one row per customer)

| Target column | Source table | Source column | Rule |
| --- | --- | --- | --- |
| customer_key | raw_customers | customer_id | md5 of customer_id (surrogate_key macro) |
| customer_id | raw_customers | customer_id | cast to integer |
| first_name | raw_customers | first_name | trim |
| last_name | raw_customers | last_name | trim |
| email | raw_customers | email | trim, lowercase |
| country_code | raw_customers | country_code | trim, uppercase |
| country_name | country_codes (seed) | country_name | left join on country_code |
| region | country_codes (seed) | region | left join on country_code |
| acquisition_channel | raw_customers | acquisition_channel | trim, lowercase |
| signup_date | raw_customers | created_at | cast to date |
| first_order_date | raw_orders | ordered_at | min order date per customer, any status |
| last_order_date | raw_orders | ordered_at | max order date per customer, any status |
| orders_placed | raw_orders | order_id | count after deduplication, any status |
| revenue_orders | raw_orders | order_id, status | count where status in (completed, shipped) |
| lifetime_revenue | raw_order_items, raw_orders | quantity, unit_price, discount_pct, shipping_amount | sum of order_total over revenue orders, 0 if none |
| lifetime_margin | raw_order_items, raw_products | quantity, unit_cost | sum of net amount minus cost over revenue orders |
| customer_segment | derived | revenue_orders | 0 = no_purchase, 1 = one_time, 2 to 3 = repeat, 4+ = loyal |

## dim_products (grain: one row per product)

| Target column | Source table | Source column | Rule |
| --- | --- | --- | --- |
| product_key | raw_products | product_id | md5 of product_id |
| product_id | raw_products | product_id | cast to integer |
| sku | raw_products | sku | as is |
| product_name | raw_products | product_name | as is |
| category | raw_products | category | empty string becomes 'Uncategorized' |
| unit_price | raw_products | unit_price | cast to decimal(18,2) |
| unit_cost | raw_products | unit_cost | cast to decimal(18,2) |
| unit_margin | derived | unit_price, unit_cost | unit_price minus unit_cost |
| is_active | raw_products | is_active | 'true'/'false' text cast to boolean |

## dim_date (grain: one row per day)

Generated in SQL with `range()`, not loaded from a source. The range comes from
the `calendar_start` and `calendar_end` vars (defaults 2025-01-01 to 2026-12-31).
`date_key` is the date as an integer in YYYYMMDD form.

## fct_orders (grain: one row per order)

| Target column | Source table | Source column | Rule |
| --- | --- | --- | --- |
| order_key | raw_orders | order_id | md5 of order_id |
| order_id | raw_orders | order_id | deduplicated: keep the row with the latest _loaded_at |
| customer_key | raw_orders | customer_id | md5 of customer_id, joins to dim_customers |
| order_date_key | raw_orders | ordered_at | YYYYMMDD integer, joins to dim_date |
| ordered_at | raw_orders | ordered_at | cast to timestamp |
| order_status | raw_orders | status | trim, lowercase |
| is_revenue_order | derived | status | true when status in (completed, shipped) |
| customer_order_number | derived | ordered_at | row_number per customer ordered by ordered_at, order_id |
| is_first_order | derived | customer_order_number | customer_order_number = 1 |
| primary_payment_method | raw_payments | payment_method, amount_cents | method of the largest payment on the order |
| used_gift_card | raw_payments | payment_method | true if any payment is gift_card |
| item_count | raw_order_items | order_item_id | count of lines |
| units | raw_order_items | quantity | sum |
| gross_item_amount | raw_order_items | quantity, unit_price | sum of round(quantity * unit_price, 2) |
| discount_amount | raw_order_items | quantity, unit_price, discount_pct | sum of gross minus net per line |
| net_item_amount | raw_order_items | quantity, unit_price, discount_pct | sum of round(quantity * unit_price * (1 - discount_pct), 2) |
| shipping_amount | raw_orders | shipping_amount | cast to decimal(18,2) |
| order_total | derived | | net_item_amount + shipping_amount |
| cost_amount | raw_order_items, raw_products | quantity, unit_cost | sum of round(quantity * unit_cost, 2), current cost |
| margin_amount | derived | | net_item_amount minus cost_amount |
| payment_count | raw_payments | payment_id | count per order, 0 if none |
| amount_paid | raw_payments | amount_cents, payment_status | sum of amount_cents / 100 where status = success |
| amount_refunded | raw_payments | amount_cents, payment_status | sum of amount_cents / 100 where status = refunded |

## fct_order_items (grain: one row per order line)

| Target column | Source table | Source column | Rule |
| --- | --- | --- | --- |
| order_item_key | raw_order_items | order_item_id | md5 of order_item_id |
| order_item_id | raw_order_items | order_item_id | cast to integer |
| order_key | raw_order_items | order_id | md5 of order_id, joins to fct_orders |
| product_key | raw_order_items | product_id | md5 of product_id, joins to dim_products |
| customer_key | raw_orders | customer_id | taken from the parent order |
| order_date_key | raw_orders | ordered_at | taken from the parent order |
| order_status | raw_orders | status | taken from the parent order |
| is_revenue_order | derived | status | taken from the parent order |
| quantity | raw_order_items | quantity | cast to integer |
| unit_price | raw_order_items | unit_price | price at order time, decimal(18,2) |
| discount_pct | raw_order_items | discount_pct | decimal(5,4) |
| gross_amount | raw_order_items | quantity, unit_price | round(quantity * unit_price, 2) |
| discount_amount | derived | | gross_amount minus net_amount |
| net_amount | raw_order_items | quantity, unit_price, discount_pct | round(quantity * unit_price * (1 - discount_pct), 2) |
| cost_amount | raw_products | unit_cost | round(quantity * unit_cost, 2) |
| margin_amount | derived | | net_amount minus cost_amount |

## Checks that protect these mappings

| Check | Type | What it catches |
| --- | --- | --- |
| row_count_matches on stg_shop__orders and fct_orders | custom generic test | deduplication dropping or keeping too many orders |
| assert_revenue_orders_reconcile_to_payments | singular test | store totals that do not match money received |
| assert_order_items_sum_to_orders | singular test | line and header facts that disagree |
| assert_monthly_revenue_matches_fact | singular test | fan out or lost rows on the way to reporting |
| relationships on every fact foreign key | generic test | orphan keys in facts |
| test_order_payments_splits_paid_and_refunded | dbt unit test | wrong logic for split and refunded payments |
