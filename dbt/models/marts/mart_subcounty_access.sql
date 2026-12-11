{% set walk = var('walk_threshold_m') %}
{% set hosp = var('hospital_threshold_m') %}
with access as (
    select
        subcounty_pcode,
        round(sum(people)) as population,
        round(sum(people) filter (where any_facility_m > {{ walk }})) as people_over_5km,
        round(sum(people) filter (where health_centre_m > {{ walk }})) as people_over_5km_health_centre,
        round(sum(people) filter (where hospital_m > {{ hosp }})) as people_over_20km_hospital,
        round((sum(people * any_facility_m) / sum(people) / 1000)::numeric, 2) as mean_km_to_facility
    from {{ ref('int_cell_access') }}
    where subcounty_pcode is not null
    group by subcounty_pcode
)
select
    s.subcounty_pcode,
    s.subcounty_name,
    s.county_code,
    c.county_name,
    round((st_area(s.geom::geography) / 1e6)::numeric, 1) as area_km2,
    a.population,
    coalesce(a.people_over_5km, 0) as people_over_5km,
    coalesce(a.people_over_5km_health_centre, 0) as people_over_5km_health_centre,
    coalesce(a.people_over_20km_hospital, 0) as people_over_20km_hospital,
    a.mean_km_to_facility
from {{ ref('stg_boundaries__subcounties') }} s
join {{ ref('counties') }} c on c.county_code = s.county_code
join access a on a.subcounty_pcode = s.subcounty_pcode
