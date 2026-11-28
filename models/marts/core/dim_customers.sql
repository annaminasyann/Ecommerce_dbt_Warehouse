-- Customer dimension (SCD type 1: attributes are overwritten, no history kept).
-- One row per customer, including customers who never ordered.

with customers as (

    select * from {{ ref('stg_shop__customers') }}

),

countries as (

    select * from {{ ref('country_codes') }}

),

history as (

    select * from {{ ref('int_customer_order_history') }}

)

select
    {{ surrogate_key(['customers.customer_id']) }}         as customer_key,
    customers.customer_id,
    customers.first_name,
    customers.last_name,
    customers.email,
    customers.country_code,
    countries.country_name,
    countries.region,
    customers.acquisition_channel,
    customers.signup_date,
    history.first_order_date,
    history.last_order_date,
    coalesce(history.orders_placed, 0)                      as orders_placed,
    coalesce(history.revenue_orders, 0)                     as revenue_orders,
    coalesce(history.lifetime_revenue, 0)                   as lifetime_revenue,
    coalesce(history.lifetime_margin, 0)                    as lifetime_margin,
    case
        when coalesce(history.revenue_orders, 0) = 0 then 'no_purchase'
        when history.revenue_orders = 1               then 'one_time'
        when history.revenue_orders <= 3              then 'repeat'
        else 'loyal'
    end                                                     as customer_segment
from customers
left join countries
    on customers.country_code = countries.country_code
left join history
    on customers.customer_id = history.customer_id
