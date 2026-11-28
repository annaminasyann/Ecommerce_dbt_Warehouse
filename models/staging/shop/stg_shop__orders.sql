with source as (

    select * from {{ source('shop', 'raw_orders') }}

),

-- The export job can send an order twice. Keep the most recent load.
deduplicated as (

    select *
    from source
    qualify row_number() over (partition by order_id order by _loaded_at desc) = 1

),

cleaned as (

    select
        cast(order_id as integer)               as order_id,
        cast(customer_id as integer)            as customer_id,
        cast(ordered_at as timestamp)           as ordered_at,
        cast(ordered_at as date)                as order_date,
        lower(trim(status))                     as order_status,
        cast(shipping_amount as decimal(18, 2)) as shipping_amount,
        cast(_loaded_at as timestamp)           as loaded_at
    from deduplicated

)

select * from cleaned
