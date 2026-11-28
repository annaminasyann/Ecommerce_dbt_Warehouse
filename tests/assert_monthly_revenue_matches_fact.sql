-- The reporting mart must add up to the fact table. This catches join fan out
-- or a date key that drops orders on the way to the report.

with from_report as (
    select round(sum(revenue), 2) as revenue from {{ ref('rpt_monthly_revenue') }}
),

from_fact as (
    select round(sum(order_total), 2) as revenue
    from {{ ref('fct_orders') }}
    where is_revenue_order
)

select
    from_report.revenue as report_revenue,
    from_fact.revenue   as fact_revenue
from from_report
cross join from_fact
where abs(from_report.revenue - from_fact.revenue) > 0.01
