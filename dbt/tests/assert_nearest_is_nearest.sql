-- For about 300 cells, check by brute force against every public facility that the index found the
-- nearest one. Allows 0.2% for the projection.
with sample as (
    select cell_id, any_facility_m, st_transform(geom_laea, 4326)::geography as g
    from {{ ref('int_cell_access') }} where cell_id % 42737 = 0
)
select s.cell_id, s.any_facility_m, min(st_distance(s.g, f.geom::geography)) as brute_force_m
from sample s cross join {{ ref('int_public_facilities') }} f
group by s.cell_id, s.any_facility_m
having s.any_facility_m > min(st_distance(s.g, f.geom::geography)) * 1.002 + 1
