-- How the three facility lists compare, county by county.
with public_list as (
    select f.county_code,
           count(*) as public_list_facilities,
           count(*) filter (where f.sector = 'Government') as public_list_government,
           count(*) filter (where f.sector = 'Faith-based') as public_list_faith_based,
           count(*) filter (where m.is_match) as public_list_found_in_2017_list
    from {{ ref('int_public_facilities') }} f
    join {{ ref('int_facility_name_matches') }} m using (facility_id)
    group by 1
),
mfl as (
    select k.county_code,
           count(*) as mfl_2017_facilities,
           count(*) filter (where o.sector = 'Government') as mfl_2017_government,
           count(*) filter (where o.sector = 'Faith-based') as mfl_2017_faith_based,
           count(*) filter (where o.sector = 'Private') as mfl_2017_private
    from {{ ref('stg_kmhfl__facilities') }} k
    left join {{ ref('ownership') }} o on o.source = 'kmhfl_2017' and o.owner = k.owner
    group by 1
),
osm as (
    select c.county_code, count(*) as osm_facilities
    from {{ ref('int_other_facilities') }} o
    join {{ ref('stg_boundaries__counties') }} c on st_intersects(c.geom, o.geom)
    group by 1
)
select
    c.county_code,
    c.county_name,
    p.public_list_facilities,
    p.public_list_government,
    p.public_list_faith_based,
    p.public_list_found_in_2017_list,
    m.mfl_2017_facilities,
    m.mfl_2017_government,
    m.mfl_2017_faith_based,
    m.mfl_2017_private,
    coalesce(o.osm_facilities, 0) as osm_facilities
from {{ ref('counties') }} c
left join public_list p using (county_code)
left join mfl m using (county_code)
left join osm o using (county_code)
