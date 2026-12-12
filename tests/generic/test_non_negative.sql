{#
    Fails for every row where the column is below zero.
    NULLs pass (combine with not_null if NULLs are not allowed).

    Usage:
      data_tests:
        - non_negative
#}
{% test non_negative(model, column_name) %}

select {{ column_name }}
from {{ model }}
where {{ column_name }} < 0

{% endtest %}
