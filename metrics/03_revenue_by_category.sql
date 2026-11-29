-- Category performance from the line level fact.
select
    p.category,
    sum(i.quantity)                                   as units,
    round(sum(i.net_amount), 2)                       as net_sales_eur,
    round(sum(i.margin_amount) / sum(i.net_amount), 3) as margin_rate,
    round(sum(i.discount_amount) / sum(i.gross_amount), 3) as discount_rate
from core.fct_order_items as i
join core.dim_products as p on i.product_key = p.product_key
where i.is_revenue_order
group by p.category
order by net_sales_eur desc
