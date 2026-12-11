-- Every problem found in the source data, one row per record affected.
select 'Facility point is outside its stated county' as issue, 'Public facility list' as source,
       f.facility_name || ' (' || cs.county_name || '): point falls in ' || coalesce(cl.county_name, 'no county') as detail
from {{ ref('int_public_facilities') }} f
join {{ ref('counties') }} cs on cs.county_code = f.stated_county_code
left join {{ ref('counties') }} cl on cl.county_code = f.located_county_code
where f.located_county_code is distinct from f.stated_county_code
  and not (f.lat = 0 and f.lon = 0)

union all
select 'Two or more facilities share one point', 'Public facility list',
       string_agg(facility_name, ', ' order by facility_name) || ' at ' || lat || ', ' || lon
from {{ ref('stg_public__facilities') }}
where not (lat = 0 and lon = 0)
group by lat, lon having count(*) > 1

union all
select 'No coordinates (recorded as 0, 0)', 'Public facility list', facility_name || ' (' || stated_county || ')'
from {{ ref('stg_public__facilities') }} where coordinate_source is null

union all
select 'County name spelt differently from the boundary file', source, spelling || ' (' || n || ' records)'
from (
    select 'Public facility list' as source, stated_county as spelling, count(*) as n
    from {{ ref('stg_public__facilities') }} f join {{ ref('county_aliases') }} a on a.alias_key = {{ county_key('f.stated_county') }}
    group by 1, 2
    union all
    select '2017 Ministry list', stated_county, count(*)
    from {{ ref('stg_kmhfl__facilities') }} k join {{ ref('county_aliases') }} a on a.alias_key = {{ county_key('k.stated_county') }}
    group by 1, 2
) s

union all
select 'Populated cells outside every sub-county', 'WorldPop 2025',
       count(*) || ' cells holding ' || round(sum(people)) || ' people'
from {{ ref('int_cell_access') }} where county_code is null
