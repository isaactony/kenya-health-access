-- Each public facility's closest name in the 2017 Ministry list for the same county, by trigram
-- similarity of the names with their type words removed. A similarity of 0.6 or more counts as a match.
with public_names as materialized (
    select facility_id, stated_county_code as county_code, {{ facility_name_key('facility_name') }} as name_key
    from {{ ref('stg_public__facilities') }}
),
mfl_names as materialized (
    select mfl_code, county_code, keph_level, owner, {{ facility_name_key('facility_name') }} as name_key
    from {{ ref('stg_kmhfl__facilities') }}
)
select
    p.facility_id,
    m.mfl_code,
    m.keph_level as mfl_keph_level,
    m.owner as mfl_owner,
    m.similarity,
    coalesce(m.similarity >= 0.6, false) as is_match
from public_names p
left join lateral (
    select k.mfl_code, k.keph_level, k.owner, similarity(k.name_key, p.name_key) as similarity
    from mfl_names k
    where k.county_code = p.county_code
    order by similarity(k.name_key, p.name_key) desc, k.mfl_code
    limit 1
) m on true
