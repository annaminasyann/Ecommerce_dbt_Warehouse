-- One row per order line, with product attributes and line level cost and margin.

with items as (

    select * from {{ ref('stg_shop__order_items') }}

),

products as (

    select * from {{ ref('stg_shop__products') }}

)

select
    items.order_item_id,
    items.order_id,
    items.product_id,
    products.category,
    items.quantity,
    items.unit_price,
    items.discount_pct,
    items.gross_amount,
    items.discount_amount,
    items.net_amount,
    round(items.quantity * products.unit_cost, 2)                     as cost_amount,
    items.net_amount - round(items.quantity * products.unit_cost, 2)  as margin_amount
from items
inner join products
    on items.product_id = products.product_id
