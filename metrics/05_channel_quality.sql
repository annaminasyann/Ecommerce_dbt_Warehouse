-- Which acquisition channels bring customers who come back.
select
    acquisition_channel,
    count(*)                                                        as customers,
    round(avg(case when revenue_orders > 0 then 1 else 0 end), 3)   as purchase_rate,
    round(avg(case when revenue_orders > 1 then 1 else 0 end), 3)   as repeat_rate,
    round(avg(lifetime_revenue), 2)                                 as avg_revenue_per_customer
from core.dim_customers
group by acquisition_channel
order by avg_revenue_per_customer desc
