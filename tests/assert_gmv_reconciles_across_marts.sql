-- GMV must be identical in the core fact table and the reporting mart.
-- A difference means a join fanned out or a filter dropped rows.
with core as (
    select sum(gmv) as gmv, sum(net_revenue) as net_revenue
    from {{ ref('fct_orders') }}
),
reporting as (
    select sum(gmv) as gmv, sum(net_revenue) as net_revenue
    from {{ ref('rpt_revenue_monthly') }}
)
select core.gmv as core_gmv, reporting.gmv as reporting_gmv,
       core.net_revenue as core_net, reporting.net_revenue as reporting_net
from core cross join reporting
where abs(core.gmv - reporting.gmv) > 0.01
   or abs(core.net_revenue - reporting.net_revenue) > 0.01
