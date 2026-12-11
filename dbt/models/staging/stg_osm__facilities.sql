-- OpenStreetMap health features, reduced to one point each (a building's centre for polygons).
select
    id as osm_id,
    nullif(trim(name), '') as facility_name,
    nullif(amenity, '') as amenity,
    nullif(healthcare, '') as healthcare,
    nullif(operator_type, '') as operator_type,
    st_pointonsurface(st_geomfromtext(geometry_wkt, 4326))::geometry(Point, 4326) as geom
from {{ source('raw', 'osm_health_facilities') }}
where geometry_wkt is not null
