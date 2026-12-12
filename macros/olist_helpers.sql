{#
    Small, adapter-neutral helpers. Everything here compiles on DuckDB and
    BigQuery so the models run unchanged on either warehouse.
#}

{# Clean a text field: trim it and turn empty strings into NULL. #}
{% macro clean_string(column) -%}
    nullif(trim(cast({{ column }} as {{ dbt.type_string() }})), '')
{%- endmacro %}

{# Cast a raw text column to a timestamp, treating '' as NULL. #}
{% macro to_timestamp(column) -%}
    cast(nullif(trim({{ column }}), '') as {{ dbt.type_timestamp() }})
{%- endmacro %}

{# Cast a raw text column to a number, treating '' as NULL. #}
{% macro to_numeric(column) -%}
    cast(nullif(trim({{ column }}), '') as {{ dbt.type_float() }})
{%- endmacro %}

{% macro to_int(column) -%}
    cast(cast(nullif(trim({{ column }}), '') as {{ dbt.type_float() }}) as {{ dbt.type_bigint() }})
{%- endmacro %}

{#
    Fractional days between two timestamps (e.g. 3.75 days).
    dbt.datediff returns whole units, so measure in minutes and divide.
#}
{% macro days_between(start_ts, end_ts) -%}
    ({{ dbt.datediff(start_ts, end_ts, 'minute') }} / 1440.0)
{%- endmacro %}

{# SQL list of the invalid order statuses from dbt_project.yml vars. #}
{% macro invalid_statuses_sql() -%}
    {%- set statuses = var('invalid_order_statuses') -%}
    ({%- for s in statuses -%}'{{ s }}'{%- if not loop.last -%}, {% endif -%}{%- endfor -%})
{%- endmacro %}

{#
    Great-circle distance in km between two lat/lng points (haversine).
    Uses a radians constant because BigQuery has no RADIANS() function.
#}
{% macro haversine_km(lat1, lng1, lat2, lng2) -%}
    (
        2 * 6371 * asin(sqrt(
            power(sin(({{ lat2 }} - {{ lat1 }}) * 0.017453292519943295 / 2), 2)
            + cos({{ lat1 }} * 0.017453292519943295)
            * cos({{ lat2 }} * 0.017453292519943295)
            * power(sin(({{ lng2 }} - {{ lng1 }}) * 0.017453292519943295 / 2), 2)
        ))
    )
{%- endmacro %}

{# Month number difference between two dates (cohort maths). #}
{% macro months_between(start_date, end_date) -%}
    {{ dbt.datediff(start_date, end_date, 'month') }}
{%- endmacro %}

{# ISO day of week (1 = Monday ... 7 = Sunday), dispatched per adapter. #}
{% macro iso_day_of_week(date_col) -%}
    {{ return(adapter.dispatch('iso_day_of_week')(date_col)) }}
{%- endmacro %}

{% macro default__iso_day_of_week(date_col) -%}
    extract(isodow from {{ date_col }})
{%- endmacro %}

{% macro bigquery__iso_day_of_week(date_col) -%}
    extract(dayofweek from {{ date_col }}) + case when extract(dayofweek from {{ date_col }}) = 1 then 6 else -1 end
{%- endmacro %}
