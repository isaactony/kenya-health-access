{{ config(
    pre_hook=["set max_parallel_workers_per_gather = 8", "set parallel_setup_cost = 0", "set parallel_tuple_cost = 0"],
    post_hook=["analyze {{ this }}"]) }}

-- Every populated cell with the sub-county and county it falls in. Cells on the coast, in lakes or in
-- the Ilemi Triangle fall in no sub-county and keep a null county, so the national total still adds up.
select
    c.cell_id,
    c.people,
    p.subcounty_pcode,
    p.county_code,
    st_transform(c.geom, {{ kenya_srid() }}) as geom_laea
from {{ ref('stg_worldpop__cells') }} c
left join lateral (
    select s.subcounty_pcode, s.county_code from {{ ref('int_subcounty_pieces') }} s
    where st_intersects(s.geom, c.geom) order by s.subcounty_pcode limit 1
) p on true
