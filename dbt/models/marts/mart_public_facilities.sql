-- Every public facility, with the number of people for whom it is the nearest public facility.
select
    f.facility_id,
    f.facility_name,
    f.facility_type,
    f.tier,
    f.keph_level,
    f.owner,
    f.sector,
    f.county_code,
    c.county_name,
    f.coordinate_source,
    case when f.lat = 0 and f.lon = 0 then null else f.lat end as lat,
    case when f.lat = 0 and f.lon = 0 then null else f.lon end as lon,
    coalesce(round(n.people), 0) as people_nearest,
    coalesce(round(n.people_over_5km), 0) as people_nearest_over_5km,
    m.mfl_code as matched_mfl_code,
    round(m.similarity::numeric, 2) as name_similarity,
    m.is_match as found_in_2017_list
from {{ ref('int_public_facilities') }} f
join {{ ref('counties') }} c on c.county_code = f.county_code
left join (
    select nearest_facility_id,
           sum(people) as people,
           sum(people) filter (where any_facility_m > {{ var('walk_threshold_m') }}) as people_over_5km
    from {{ ref('int_cell_access') }} group by 1
) n on n.nearest_facility_id = f.facility_id
left join {{ ref('int_facility_name_matches') }} m on m.facility_id = f.facility_id
