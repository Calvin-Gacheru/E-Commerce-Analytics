-- Calendar dimension covering the full Olist history plus delivery tail.
with days as (

    {{ date_series('2016-09-01', '2018-12-31') }}

)

select
    date_day,
    cast({{ dbt.date_trunc('week', 'date_day') }} as date)     as week_start_date,
    cast({{ dbt.date_trunc('month', 'date_day') }} as date)    as month_start_date,
    cast({{ dbt.date_trunc('quarter', 'date_day') }} as date)  as quarter_start_date,
    extract(year from date_day)                                 as year_number,
    extract(quarter from date_day)                              as quarter_number,
    extract(month from date_day)                                as month_number,
    extract(day from date_day)                                  as day_of_month,
    -- ISO day of week: 1 = Monday ... 7 = Sunday
    {{ iso_day_of_week("date_day") }}                                as iso_day_of_week,
    {{ iso_day_of_week("date_day") }} in (6, 7)                      as is_weekend,
    date_day between cast('{{ var("reporting_window_start") }}' as date)
                 and cast('{{ var("reporting_window_end") }}' as date)
                                                                as is_in_reporting_window
from days
