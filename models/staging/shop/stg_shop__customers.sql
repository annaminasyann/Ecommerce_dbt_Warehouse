with source as (

    select * from {{ source('shop', 'raw_customers') }}

),

cleaned as (

    select
        cast(customer_id as integer)            as customer_id,
        trim(first_name)                        as first_name,
        trim(last_name)                         as last_name,
        lower(trim(email))                      as email,
        upper(trim(country_code))               as country_code,
        lower(trim(acquisition_channel))        as acquisition_channel,
        cast(created_at as timestamp)           as created_at,
        cast(created_at as date)                as signup_date
    from source

)

select * from cleaned
