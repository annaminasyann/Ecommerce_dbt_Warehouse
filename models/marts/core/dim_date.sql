-- Calendar dimension, one row per day. date_key is an integer like 20260131.
-- The range is set with vars so it can be extended without code changes.

with days as (

    select cast(range as date) as date_day
    from range(
        cast('{{ var("calendar_start", "2025-01-01") }}' as date),
        cast('{{ var("calendar_end", "2026-12-31") }}' as date) + interval 1 day,
        interval 1 day
    )

)

select
    cast(strftime(date_day, '%Y%m%d') as integer)     as date_key,
    date_day,
    extract(year from date_day)                       as year,
    extract(quarter from date_day)                    as quarter,
    extract(month from date_day)                      as month,
    strftime(date_day, '%B')                          as month_name,
    cast(date_trunc('month', date_day) as date)       as month_start,
    extract(week from date_day)                       as iso_week,
    extract(isodow from date_day)                     as iso_day_of_week,
    strftime(date_day, '%A')                          as day_name,
    extract(isodow from date_day) in (6, 7)           as is_weekend
from days
