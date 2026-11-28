with source as (

    select * from {{ source('shop', 'raw_order_items') }}

),

cleaned as (

    select
        cast(order_item_id as integer)              as order_item_id,
        cast(order_id as integer)                   as order_id,
        cast(product_id as integer)                 as product_id,
        cast(quantity as integer)                   as quantity,
        cast(unit_price as decimal(18, 2))          as unit_price,
        cast(discount_pct as decimal(5, 4))         as discount_pct
    from source

),

amounts as (

    select
        *,
        round(quantity * unit_price, 2)                          as gross_amount,
        round(quantity * unit_price * (1 - discount_pct), 2)     as net_amount
    from cleaned

)

select
    *,
    gross_amount - net_amount as discount_amount
from amounts
