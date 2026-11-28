{#
    Build a deterministic surrogate key from one or more columns.
    Same idea as dbt_utils.generate_surrogate_key, written here so the
    project has no package dependencies and runs fully offline.
#}
{% macro surrogate_key(columns) -%}
    md5(concat_ws('|'
    {%- for col in columns %}, coalesce(cast({{ col }} as varchar), '_null_'){%- endfor -%}
    ))
{%- endmacro %}
