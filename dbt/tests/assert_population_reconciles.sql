-- Every person in the raster must reach the distance table, whether or not their cell is in a county.
select raster_total, access_total
from (select sum(people) as raster_total from {{ ref('stg_worldpop__cells') }}) r,
     (select sum(people) as access_total from {{ ref('int_cell_access') }}) a
where abs(raster_total - access_total) > 1
