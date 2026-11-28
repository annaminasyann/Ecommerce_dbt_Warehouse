{#
    Reconciles the row count of a model with an expression on another relation.
    Typical use: a deduplicated staging model must have exactly as many rows
    as there are distinct keys in the raw source.

    Returns one row (so the test fails) when the two numbers differ.
#}
{% test row_count_matches(model, compare_model, compare_expression='count(*)') %}

with model_count as (
    select count(*) as n from {{ model }}
),

compare_count as (
    select {{ compare_expression }} as n from {{ compare_model }}
)

select
    model_count.n   as model_rows,
    compare_count.n as expected_rows
from model_count
cross join compare_count
where model_count.n != compare_count.n

{% endtest %}
