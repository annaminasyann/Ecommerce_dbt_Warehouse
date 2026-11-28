with source as (

    select * from {{ source('shop', 'raw_products') }}

),

cleaned as (

    select
        cast(product_id as integer)                         as product_id,
        sku,
        product_name,
        coalesce(nullif(trim(category), ''), 'Uncategorized') as category,
        cast(unit_price as decimal(18, 2))                  as unit_price,
        cast(unit_cost as decimal(18, 2))                   as unit_cost,
        cast(is_active as boolean)                          as is_active
    from source

)

select * from cleaned
