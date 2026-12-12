/*
    rpt_cohort_retention: one row per (cohort_month, months_since_first_order).

    Cohort = month of a person's first valid order.
    A customer is "retained" in month N if they placed at least one valid order
    N months after their cohort month. Month 0 is always 100%.
    Zero-activity cells are kept so heatmaps show true gaps instead of blanks.
*/
with seq as (

    select
        customer_unique_id,
        cast({{ dbt.date_trunc('month', 'customer_first_order_at') }} as date) as cohort_month,
        cast({{ dbt.date_trunc('month', 'purchased_at') }} as date)            as activity_month
    from {{ ref('int_customer_order_sequence') }}

),

activity as (

    select distinct
        customer_unique_id,
        cohort_month,
        {{ months_between('cohort_month', 'activity_month') }} as months_since_first_order
    from seq

),

cohort_sizes as (

    select cohort_month, count(distinct customer_unique_id) as cohort_size
    from seq
    group by cohort_month

),

last_month as (

    -- Last complete month of data: the earlier of the latest activity and the
    -- reporting window end. Without this cap, cohorts look like they "churn"
    -- to 0% in Sep-Oct 2018, which only has ~20 orders in the source.
    select least(
        max(activity_month),
        cast({{ dbt.date_trunc('month', "cast('" ~ var('reporting_window_end') ~ "' as date)") }} as date)
    ) as max_activity_month
    from seq

),

grid as (

    -- Every cohort x every month offset that falls on or before the last
    -- complete month.
    select
        c.cohort_month,
        c.cohort_size,
        m.months_since_first_order
    from cohort_sizes as c
    cross join (
        select distinct months_since_first_order from activity
    ) as m
    cross join last_month as lm
    where m.months_since_first_order
          <= {{ months_between('c.cohort_month', 'lm.max_activity_month') }}

),

retained as (

    select cohort_month, months_since_first_order,
           count(distinct customer_unique_id) as retained_customers
    from activity
    group by cohort_month, months_since_first_order

)

select
    g.cohort_month,
    g.months_since_first_order,
    g.cohort_size,
    coalesce(r.retained_customers, 0)                               as retained_customers,
    coalesce(r.retained_customers, 0) * 1.0 / g.cohort_size        as retention_rate,
    g.cohort_month between cast('{{ var("reporting_window_start") }}' as date)
                       and cast('{{ var("reporting_window_end") }}' as date)
                                                                    as is_in_reporting_window
from grid as g
left join retained as r
    on g.cohort_month = r.cohort_month
   and g.months_since_first_order = r.months_since_first_order
