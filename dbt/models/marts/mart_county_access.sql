-- One row per county: how many people live more than the walking threshold from a public facility,
-- from a health centre or hospital, and more than the hospital threshold from a hospital.
{% set walk = var('walk_threshold_m') %}
{% set hosp = var('hospital_threshold_m') %}
with cells as (
    select
        county_code,
        people,
        any_facility_m,
        hospital_m,
        sum(people) over (partition by county_code order by any_facility_m rows unbounded preceding) as cum_any,
        sum(people) over (partition by county_code order by hospital_m rows unbounded preceding) as cum_hosp,
        sum(people) over (partition by county_code) as total,
        health_centre_m,
        other_facility_m
    from {{ ref('int_cell_access') }}
    where county_code is not null
),
access as (
    select
        county_code,
        round(sum(people))::numeric as population,
        round(sum(people) filter (where any_facility_m > {{ walk }}))::numeric as people_over_5km,
        round(sum(people) filter (where health_centre_m > {{ walk }}))::numeric as people_over_5km_health_centre,
        round(sum(people) filter (where hospital_m > {{ hosp }}))::numeric as people_over_20km_hospital,
        round(sum(people) filter (where any_facility_m > {{ walk }}
                                    and coalesce(other_facility_m, 1e9) > {{ walk }}))::numeric as people_over_5km_any_listed,
        round((min(any_facility_m) filter (where cum_any >= total / 2) / 1000)::numeric, 2) as median_km_to_facility,
        round((min(hospital_m) filter (where cum_hosp >= total / 2) / 1000)::numeric, 1) as median_km_to_hospital
    from cells
    group by county_code
),
facilities as (
    select
        county_code,
        count(*) as public_facilities,
        count(*) filter (where tier_order >= 2) as health_centres_and_hospitals,
        count(*) filter (where tier_order = 3) as hospitals
    from {{ ref('int_public_facilities') }}
    group by county_code
)
select
    d.county_code,
    d.county_name,
    d.area_km2,
    a.population,
    round(a.population / d.area_km2, 1) as people_per_km2,
    f.public_facilities,
    f.health_centres_and_hospitals,
    f.hospitals,
    round(f.public_facilities * 10000.0 / a.population, 2) as facilities_per_10k,
    coalesce(a.people_over_5km, 0) as people_over_5km,
    round(coalesce(a.people_over_5km, 0) / a.population, 4) as share_over_5km,
    coalesce(a.people_over_5km_health_centre, 0) as people_over_5km_health_centre,
    round(coalesce(a.people_over_5km_health_centre, 0) / a.population, 4) as share_over_5km_health_centre,
    coalesce(a.people_over_20km_hospital, 0) as people_over_20km_hospital,
    round(coalesce(a.people_over_20km_hospital, 0) / a.population, 4) as share_over_20km_hospital,
    coalesce(a.people_over_5km_any_listed, 0) as people_over_5km_any_listed,
    a.median_km_to_facility,
    a.median_km_to_hospital
from {{ ref('dim_county') }} d
join access a using (county_code)
left join facilities f using (county_code)
