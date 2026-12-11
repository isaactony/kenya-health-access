-- Public-sector facilities from Maina et al. (2019), Kenya only.
select
    row_number() over (order by admin1, facility_n, lat, long) as facility_id,
    trim(facility_n) as facility_name,
    trim(facility_t) as facility_type,
    trim(ownership) as owner,
    trim(admin1) as stated_county,
    {{ county_code('admin1') }} as stated_county_code,
    nullif(trim(ll_source), '') as coordinate_source,
    lat::double precision as lat,
    long::double precision as lon,
    st_setsrid(st_makepoint(long::double precision, lat::double precision), 4326)::geometry(Point, 4326) as geom
from {{ source('raw', 'ssa_public_facilities') }}
