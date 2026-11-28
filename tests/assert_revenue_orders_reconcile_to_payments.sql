-- Reconciliation between the two source systems.
-- For every completed or shipped order, the money received from the payment
-- provider must equal the order total from the store (1 cent tolerance).
-- Any row returned here is a mismatch and fails the test.

select
    order_id,
    order_total,
    amount_paid,
    order_total - amount_paid as difference
from {{ ref('fct_orders') }}
where is_revenue_order
  and abs(order_total - amount_paid) > 0.01
