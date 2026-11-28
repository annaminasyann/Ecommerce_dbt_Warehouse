-- One row per order with line totals, payments and the order's position in the
-- customer's history. This is the base for fct_orders and customer metrics.

with orders as (

    select * from {{ ref('stg_shop__orders') }}

),

line_totals as (

    select
        order_id,
        count(*)                as item_count,
        sum(quantity)           as units,
        sum(gross_amount)       as gross_item_amount,
        sum(discount_amount)    as discount_amount,
        sum(net_amount)         as net_item_amount,
        sum(cost_amount)        as cost_amount,
        sum(margin_amount)      as margin_amount
    from {{ ref('int_order_items_enriched') }}
    group by order_id

),

payments as (

    select * from {{ ref('int_order_payments') }}

),

joined as (

    select
        orders.order_id,
        orders.customer_id,
        orders.ordered_at,
        orders.order_date,
        orders.order_status,
        orders.order_status in ('completed', 'shipped')            as is_revenue_order,
        line_totals.item_count,
        line_totals.units,
        line_totals.gross_item_amount,
        line_totals.discount_amount,
        line_totals.net_item_amount,
        orders.shipping_amount,
        line_totals.net_item_amount + orders.shipping_amount       as order_total,
        line_totals.cost_amount,
        line_totals.margin_amount,
        coalesce(payments.payment_count, 0)                         as payment_count,
        coalesce(payments.amount_paid, 0)                           as amount_paid,
        coalesce(payments.amount_refunded, 0)                       as amount_refunded,
        payments.primary_payment_method,
        coalesce(payments.used_gift_card, false)                    as used_gift_card
    from orders
    inner join line_totals
        on orders.order_id = line_totals.order_id
    left join payments
        on orders.order_id = payments.order_id

)

select
    *,
    row_number() over (
        partition by customer_id
        order by ordered_at, order_id
    ) as customer_order_number
from joined
