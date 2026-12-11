{# Resolve a county name as any source spells it to the 1-47 county code. #}
{% macro county_code(expr) %}
    coalesce(
        (select c.county_code from {{ ref('counties') }} c where {{ county_key('c.county_name') }} = {{ county_key(expr) }}),
        (select a.county_code from {{ ref('county_aliases') }} a where a.alias_key = {{ county_key(expr) }})
    )
{% endmacro %}
