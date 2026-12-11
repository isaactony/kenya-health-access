{{ config(post_hook=["create index on {{ this }} using gist (geom)", "analyze {{ this }}"]) }}

-- Sub-county polygons cut into small pieces, which makes point-in-polygon tests on 12.8 million
-- cells fast.
select subcounty_pcode, county_code, st_subdivide(geom, 64) as geom
from {{ ref('stg_boundaries__subcounties') }}
