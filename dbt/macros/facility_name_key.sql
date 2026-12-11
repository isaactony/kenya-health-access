{# A facility name with its type words, punctuation and spacing removed, for matching across lists. #}
{% macro facility_name_key(expr) %}
    trim(regexp_replace(regexp_replace(regexp_replace(lower({{ expr }}),
        '\m(sub[- ]?district|district|county|provincial|national|referral|general|mission|model|level [0-9]|'
        'hospital|hosp|health cent(re|er)|h/c|hc|dispensary|disp|clinic|medical|cent(re|er)|nursing home|'
        'maternity|the|of|and|moh|gok)\M', ' ', 'g'),
        '[^a-z0-9 ]', ' ', 'g'), '\s+', ' ', 'g'))
{% endmacro %}
