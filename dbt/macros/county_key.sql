{% macro county_key(expr) %}
    lower(regexp_replace({{ expr }}, '[^A-Za-z]', '', 'g'))
{% endmacro %}
