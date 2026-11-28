with source as (

    select * from {{ source('payments', 'raw_payments') }}

),

cleaned as (

    select
        cast(payment_id as integer)             as payment_id,
        cast(order_id as integer)               as order_id,
        lower(trim(payment_method))             as payment_method,
        {{ cents_to_amount('amount_cents') }}   as amount,
        cast(paid_at as timestamp)              as paid_at,
        lower(trim(payment_status))             as payment_status
    from source

)

select * from cleaned
