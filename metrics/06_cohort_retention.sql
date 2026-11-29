-- Average retention by months since first order, for 2025 cohorts
-- (they have at least 6 months of history).
select
    months_since_first,
    count(*)                         as cohorts,
    round(avg(retention_rate), 3)    as avg_retention_rate
from reporting.rpt_customer_cohorts
where cohort_month < date '2026-01-01'
  and months_since_first between 1 and 6
group by months_since_first
order by months_since_first
