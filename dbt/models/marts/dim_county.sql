select
    c.county_code,
    c.county_name,
    round((st_area(c.geom::geography) / 1e6)::numeric, 1) as area_km2,
    coalesce(p.population, 0) as population
from {{ ref('stg_boundaries__counties') }} c
left join (
    select county_code, round(sum(people)) as population
    from {{ ref('int_cell_access') }} group by 1
) p using (county_code)
