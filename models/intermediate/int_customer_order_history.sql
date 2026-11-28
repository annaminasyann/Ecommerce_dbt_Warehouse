-- One row per customer who has placed at least one order.
-- Revenue and counts only include completed and shipped orders.

with orders as (

    select * from {{ ref('int_orders_enriched') }}

)

select
    customer_id,
    min(order_date)                                                     as first_order_date,
    max(order_date)                                                     as last_order_date,
    count(*)                                                            as orders_placed,
    count(*) filter (where is_revenue_order)                            as revenue_orders,
    coalesce(sum(order_total) filter (where is_revenue_order), 0)       as lifetime_revenue,
    coalesce(sum(margin_amount) filter (where is_revenue_order), 0)     as lifetime_margin
from orders
group by customer_id
