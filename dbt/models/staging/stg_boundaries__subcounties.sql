-- Sub-counties of the 47 counties. The Ilemi Triangle has no sub-counties and is left out.
select
    b.pcode as subcounty_pcode,
    b.name as subcounty_name,
    c.county_code,
    st_multi(st_makevalid(st_geomfromtext(b.geometry_wkt, 4326)))::geometry(MultiPolygon, 4326) as geom
from {{ source('raw', 'admin_boundaries') }} b
join {{ ref('counties') }} c on c.pcode = b.parent_pcode
where b.admin_level = '2'
