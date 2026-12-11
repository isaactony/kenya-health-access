{{ config(post_hook=["create index on {{ this }} using gist (geom_laea)", "analyze {{ this }}"]) }}

-- Public facilities with their tier, sector, the county their point falls in, and a projected point
-- in metres for distance work.
select
    f.facility_id,
    f.facility_name,
    f.facility_type,
    t.keph_level,
    t.tier,
    t.tier_order,
    f.owner,
    o.sector,
    f.stated_county_code,
    located.county_code as located_county_code,
    coalesce(located.county_code, f.stated_county_code) as county_code,
    f.coordinate_source,
    f.lat,
    f.lon,
    f.geom,
    st_transform(f.geom, {{ kenya_srid() }}) as geom_laea
from {{ ref('stg_public__facilities') }} f
join {{ ref('facility_types') }} t on t.facility_type = f.facility_type
left join {{ ref('ownership') }} o on o.source = 'public_list' and o.owner = f.owner
left join lateral (
    select c.county_code from {{ ref('stg_boundaries__counties') }} c
    where st_intersects(c.geom, f.geom) order by c.county_code limit 1
) located on true
