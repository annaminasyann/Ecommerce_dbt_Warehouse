-- Headline numbers for the whole period (completed and shipped orders only).
select
    count(*)                                         as revenue_orders,
    count(distinct customer_key)                     as buying_customers,
    round(sum(order_total), 2)                       as revenue_eur,
    round(sum(order_total) / count(*), 2)            as avg_order_value_eur,
    round(sum(margin_amount) / sum(order_total), 3)  as margin_rate
from core.fct_orders
where is_revenue_order
