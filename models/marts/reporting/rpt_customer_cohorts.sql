-- Monthly acquisition cohorts. A customer's cohort is the month of their
-- first revenue order. Retention = share of the cohort that ordered again
-- in a later month.

with revenue_orders as (

    select
        f.customer_key,
        d.month_start as order_month
    from {{ ref('fct_orders') }} as f
    inner join {{ ref('dim_date') }} as d
        on f.order_date_key = d.date_key
    where f.is_revenue_order

),

first_month as (

    select customer_key, min(order_month) as cohort_month
    from revenue_orders
    group by customer_key

),

activity as (

    select distinct
        fm.cohort_month,
        ro.customer_key,
        datediff('month', fm.cohort_month, ro.order_month) as months_since_first
    from revenue_orders as ro
    inner join first_month as fm
        on ro.customer_key = fm.customer_key

),

cohort_size as (

    select cohort_month, count(*) as cohort_customers
    from first_month
    group by cohort_month

)

select
    a.cohort_month,
    a.months_since_first,
    cs.cohort_customers,
    count(*)                                            as active_customers,
    round(count(*) / cs.cohort_customers, 4)            as retention_rate
from activity as a
inner join cohort_size as cs
    on a.cohort_month = cs.cohort_month
group by a.cohort_month, a.months_since_first, cs.cohort_customers
order by a.cohort_month, a.months_since_first
