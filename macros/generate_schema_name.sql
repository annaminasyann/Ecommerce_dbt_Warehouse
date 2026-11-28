{#
    Use the custom schema name as is (staging, core, ...) instead of the
    dbt default of prefixing it with the target schema (main_staging).
    This keeps table names short when browsing the DuckDB file.
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
