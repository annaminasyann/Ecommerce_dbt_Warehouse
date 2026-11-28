-- Line level and order level facts must agree on net item amount per order.

with lines as (
    select order_key, sum(net_amount) as net_from_lines
    from {{ ref('fct_order_items') }}
    group by order_key
)

select
    o.order_id,
    o.net_item_amount,
    l.net_from_lines
from {{ ref('fct_orders') }} as o
left join lines as l
    on o.order_key = l.order_key
where l.net_from_lines is null
   or abs(o.net_item_amount - l.net_from_lines) > 0.01
