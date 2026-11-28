-- Monthly business summary built only from the star schema.
-- Revenue counts completed and shipped orders.

with orders as (

    select
        d.month_start,
        f.customer_key,
        f.is_first_order,
        f.order_total,
        f.margin_amount,
        f.discount_amount
    from {{ ref('fct_orders') }} as f
    inner join {{ ref('dim_date') }} as d
        on f.order_date_key = d.date_key
    where f.is_revenue_order

)

select
    month_start,
    count(*)                                                as orders,
    count(distinct customer_key)                            as active_customers,
    count(*) filter (where is_first_order)                  as first_orders,
    round(sum(order_total), 2)                              as revenue,
    round(sum(margin_amount), 2)                            as gross_margin,
    round(sum(discount_amount), 2)                          as discounts,
    round(sum(order_total) / count(*), 2)                   as avg_order_value,
    round(sum(margin_amount) / nullif(sum(order_total), 0), 4) as margin_rate
from orders
group by month_start
order by month_start
