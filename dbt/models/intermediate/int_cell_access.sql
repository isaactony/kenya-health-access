{{ config(
    pre_hook=[
        "set max_parallel_workers_per_gather = 8", "set parallel_setup_cost = 0", "set parallel_tuple_cost = 0",
        "create or replace function {{ this.schema }}.nearest_public_facility(g geometry) returns bigint
            language sql stable parallel safe as $$
            select f.facility_id from {{ ref('int_public_facilities') }} f order by f.geom_laea <-> g limit 1 $$",
        "create or replace function {{ this.schema }}.nearest_public_distance(g geometry, min_tier int) returns double precision
            language sql stable parallel safe as $$
            select f.geom_laea <-> g from {{ ref('int_public_facilities') }} f where f.tier_order >= min_tier order by f.geom_laea <-> g limit 1 $$",
        "create or replace function {{ this.schema }}.nearest_other_distance(g geometry) returns double precision
            language sql stable parallel safe as $$
            select o.geom_laea <-> g from {{ ref('int_other_facilities') }} o order by o.geom_laea <-> g limit 1 $$"],
    post_hook=["analyze {{ this }}"]) }}

-- Straight-line distance from every populated cell to the nearest public facility, the nearest
-- health centre or hospital, and the nearest hospital. The lookups are wrapped in parallel-safe
-- functions so that Postgres runs them inside its parallel workers.
with nearest as (
    select
        c.cell_id,
        c.people,
        c.subcounty_pcode,
        c.county_code,
        c.geom_laea,
        {{ this.schema }}.nearest_public_facility(c.geom_laea) as nearest_facility_id,
        {{ this.schema }}.nearest_public_distance(c.geom_laea, 2) as health_centre_m,
        {{ this.schema }}.nearest_public_distance(c.geom_laea, 3) as hospital_m
    from {{ ref('int_cells_located') }} c
)
select
    n.cell_id,
    n.people,
    n.subcounty_pcode,
    n.county_code,
    n.nearest_facility_id,
    st_distance(n.geom_laea, f.geom_laea) as any_facility_m,
    n.health_centre_m,
    n.hospital_m,
    -- Only worth looking up where the public list leaves people far from care.
    case when st_distance(n.geom_laea, f.geom_laea) > {{ var('walk_threshold_m') }}
         then {{ this.schema }}.nearest_other_distance(n.geom_laea) end as other_facility_m,
    n.geom_laea
from nearest n
join {{ ref('int_public_facilities') }} f on f.facility_id = n.nearest_facility_id
