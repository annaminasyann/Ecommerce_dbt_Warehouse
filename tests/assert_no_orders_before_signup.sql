-- An order can not be placed before the customer account existed.

select
    o.order_id,
    o.ordered_at,
    c.created_at
from {{ ref('stg_shop__orders') }} as o
inner join {{ ref('stg_shop__customers') }} as c
    on o.customer_id = c.customer_id
where o.ordered_at < c.created_at
