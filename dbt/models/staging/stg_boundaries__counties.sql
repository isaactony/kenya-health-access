select
    c.county_code,
    c.county_name,
    b.pcode,
    st_multi(st_makevalid(st_geomfromtext(b.geometry_wkt, 4326)))::geometry(MultiPolygon, 4326) as geom
from {{ source('raw', 'admin_boundaries') }} b
join {{ ref('counties') }} c on c.pcode = b.pcode
where b.admin_level = '1'
