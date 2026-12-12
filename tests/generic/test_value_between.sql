{#
    Range check, inclusive on both ends. NULLs pass.

    Usage:
      - name: review_score
        data_tests:
          - value_between:
              arguments:
                min_value: 1
                max_value: 5
#}
{% test value_between(model, column_name, min_value, max_value) %}

select {{ column_name }}
from {{ model }}
where {{ column_name }} < {{ min_value }}
   or {{ column_name }} > {{ max_value }}

{% endtest %}
