-- Product dimension (SCD type 1). Price and cost are the current values.

select
    {{ surrogate_key(['product_id']) }}  as product_key,
    product_id,
    sku,
    product_name,
    category,
    unit_price,
    unit_cost,
    unit_price - unit_cost                as unit_margin,
    is_active
from {{ ref('stg_shop__products') }}
