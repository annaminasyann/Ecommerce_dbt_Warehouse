-- Order line fact. Grain: one row per product in an order.

with items as (

    select * from {{ ref('int_order_items_enriched') }}

),

orders as (

    select order_id, customer_id, order_date, order_status, is_revenue_order
    from {{ ref('int_orders_enriched') }}

)

select
    {{ surrogate_key(['items.order_item_id']) }}                    as order_item_key,
    items.order_item_id,
    {{ surrogate_key(['items.order_id']) }}                         as order_key,
    {{ surrogate_key(['items.product_id']) }}                       as product_key,
    {{ surrogate_key(['orders.customer_id']) }}                     as customer_key,
    cast(strftime(orders.order_date, '%Y%m%d') as integer)          as order_date_key,
    orders.order_status,
    orders.is_revenue_order,
    items.quantity,
    items.unit_price,
    items.discount_pct,
    items.gross_amount,
    items.discount_amount,
    items.net_amount,
    items.cost_amount,
    items.margin_amount
from items
inner join orders
    on items.order_id = orders.order_id
