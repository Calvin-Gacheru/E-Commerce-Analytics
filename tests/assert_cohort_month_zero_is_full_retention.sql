-- By definition every customer is active in their own cohort month.
select cohort_month, retention_rate
from {{ ref('rpt_cohort_retention') }}
where months_since_first_order = 0
  and abs(retention_rate - 1.0) > 0.000001
