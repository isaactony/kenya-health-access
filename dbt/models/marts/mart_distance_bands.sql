-- People by straight-line distance band to each kind of facility, per county.
with long as (
    select county_code, people, 'Any public facility' as facility_kind, 1 as kind_order, any_facility_m as distance_m
    from {{ ref('int_cell_access') }}
    union all
    select county_code, people, 'Health centre or hospital', 2, health_centre_m from {{ ref('int_cell_access') }}
    union all
    select county_code, people, 'Hospital', 3, hospital_m from {{ ref('int_cell_access') }}
),
banded as (
    select
        county_code, facility_kind, kind_order, people,
        width_bucket(distance_m, array[1000, 2000, 5000, 10000, 20000, 50000]) as band_order
    from long
    where county_code is not null
)
select
    b.county_code,
    c.county_name,
    b.facility_kind,
    b.kind_order,
    b.band_order,
    (array['Under 1 km', '1 to 2 km', '2 to 5 km', '5 to 10 km', '10 to 20 km', '20 to 50 km', 'Over 50 km'])[b.band_order + 1] as distance_band,
    round(sum(b.people)) as people
from banded b
join {{ ref('counties') }} c using (county_code)
group by 1, 2, 3, 4, 5
