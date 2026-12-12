{#
    Use the custom schema name as-is (staging, core, reporting, seeds) instead
    of dbt's default "<target_schema>_<custom_schema>". This keeps table names
    clean for BI tools: core.fct_orders rather than main_core.fct_orders.
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
