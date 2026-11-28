-- Order fact. Grain: one row per order.
-- Measures are additive except order_total over non revenue orders, which
-- should be filtered with is_revenue_order when reporting revenue.

with orders as (

    select * from {{ ref('int_orders_enriched') }}

)

select
    {{ surrogate_key(['order_id']) }}                       as order_key,
    order_id,
    {{ surrogate_key(['customer_id']) }}                    as customer_key,
    cast(strftime(order_date, '%Y%m%d') as integer)         as order_date_key,
    ordered_at,
    order_status,
    is_revenue_order,
    customer_order_number,
    customer_order_number = 1                               as is_first_order,
    primary_payment_method,
    used_gift_card,
    item_count,
    units,
    gross_item_amount,
    discount_amount,
    net_item_amount,
    shipping_amount,
    order_total,
    cost_amount,
    margin_amount,
    payment_count,
    amount_paid,
    amount_refunded
from orders
