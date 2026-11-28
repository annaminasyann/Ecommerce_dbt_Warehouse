-- One row per order that has at least one payment.
-- Splits successful and refunded money and picks the main payment method.

with payments as (

    select * from {{ ref('stg_payments__payments') }}

),

ranked as (

    select
        *,
        row_number() over (
            partition by order_id
            order by amount desc, payment_id
        ) as amount_rank
    from payments

)

select
    order_id,
    count(*)                                                            as payment_count,
    sum(amount)                                                         as amount_charged,
    sum(case when payment_status = 'success'  then amount else 0 end)  as amount_paid,
    sum(case when payment_status = 'refunded' then amount else 0 end)  as amount_refunded,
    max(case when amount_rank = 1 then payment_method end)             as primary_payment_method,
    bool_or(payment_method = 'gift_card')                               as used_gift_card,
    min(paid_at)                                                        as first_paid_at
from ranked
group by order_id
