{{ config(severity='warn') }}
-- Facilities whose coordinates fall in a different county from the one the list gives. Reported on
-- every build and listed in mart_data_quality_issues, rather than failing it.
select facility_id, facility_name, stated_county_code, located_county_code
from {{ ref('int_public_facilities') }}
where located_county_code is distinct from stated_county_code
  and not (lat = 0 and lon = 0)
