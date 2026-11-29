-- Revenue and order count per quarter.
select
    d.year,
    d.quarter,
    count(*)                        as orders,
    round(sum(f.order_total), 2)    as revenue_eur,
    count(*) filter (where f.is_first_order) as first_orders
from core.fct_orders as f
join core.dim_date as d on f.order_date_key = d.date_key
where f.is_revenue_order
group by d.year, d.quarter
order by d.year, d.quarter
