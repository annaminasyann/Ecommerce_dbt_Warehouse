-- How revenue is split across customer segments.
select
    customer_segment,
    count(*)                                                    as customers,
    round(sum(lifetime_revenue), 2)                             as revenue_eur,
    round(sum(lifetime_revenue) / sum(sum(lifetime_revenue)) over (), 3) as revenue_share,
    round(avg(lifetime_revenue), 2)                             as avg_revenue_per_customer
from core.dim_customers
group by customer_segment
order by revenue_eur desc
