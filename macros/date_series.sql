{#
    One row per calendar day between two dates (inclusive), column `date_day`.
    Dispatched per adapter because DuckDB and BigQuery generate series differently.
#}
{% macro date_series(start_date, end_date) -%}
    {{ return(adapter.dispatch('date_series')(start_date, end_date)) }}
{%- endmacro %}

{% macro default__date_series(start_date, end_date) -%}
    select cast(d as date) as date_day
    from generate_series(
        cast('{{ start_date }}' as date),
        cast('{{ end_date }}' as date),
        interval 1 day
    ) as t(d)
{%- endmacro %}

{% macro bigquery__date_series(start_date, end_date) -%}
    select date_day
    from unnest(generate_date_array(date '{{ start_date }}', date '{{ end_date }}')) as date_day
{%- endmacro %}
