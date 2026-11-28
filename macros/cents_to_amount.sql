{# Convert an integer amount in cents to a decimal amount with 2 places. #}
{% macro cents_to_amount(column_name) -%}
    cast({{ column_name }} / 100 as decimal(18, 2))
{%- endmacro %}
