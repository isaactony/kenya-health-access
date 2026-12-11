{{ config(materialized='table', post_hook=[
    "create index on {{ this }} using gist (geom)",
    "analyze {{ this }}"]) }}

-- One row per populated 100 m cell. The cell id is its position in the WorldPop grid,
-- so it stays the same between loads of the same raster.
select
    (round((5.034166982529986 - lat::numeric) / 0.00083333333 - 0.5))::bigint * 100000
        + (round((lon::numeric - 33.90999914436) / 0.00083333333 - 0.5))::bigint as cell_id,
    lon::double precision as lon,
    lat::double precision as lat,
    people::double precision as people,
    st_setsrid(st_makepoint(lon::double precision, lat::double precision), 4326)::geometry(Point, 4326) as geom
from {{ source('raw', 'worldpop_cells_2025') }}
