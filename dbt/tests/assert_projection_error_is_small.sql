-- On about 2,000 cells, the projected distance to the nearest facility must be within 0.2% of the
-- geodesic distance on the WGS 84 ellipsoid.
select a.cell_id, a.any_facility_m,
       st_distance(st_transform(a.geom_laea, 4326)::geography, f.geom::geography) as geodesic_m
from {{ ref('int_cell_access') }} a
join {{ ref('int_public_facilities') }} f on f.facility_id = a.nearest_facility_id
where a.cell_id % 6421 = 0
  and a.any_facility_m > 100
  and abs(a.any_facility_m / st_distance(st_transform(a.geom_laea, 4326)::geography, f.geom::geography) - 1) > 0.002
