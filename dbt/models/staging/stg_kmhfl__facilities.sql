-- The Ministry of Health's master facility list as exported in August 2017. It has no coordinates.
select
    code::integer as mfl_code,
    trim(name) as facility_name,
    nullif(regexp_replace(keph_level, '\D', '', 'g'), '')::integer as keph_level,
    trim(facility_type) as facility_type,
    trim(owner) as owner,
    trim(county) as stated_county,
    {{ county_code('county') }} as county_code,
    initcap(trim(sub_county)) as sub_county,
    initcap(trim(ward)) as ward,
    nullif(beds, 'None')::integer as beds,
    nullif(cots, 'None')::integer as cots,
    operation_status
from {{ source('raw', 'kmhfl_facilities_2017') }}
