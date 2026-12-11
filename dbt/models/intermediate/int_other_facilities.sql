{{ config(post_hook=["create index on {{ this }} using gist (geom_laea)", "analyze {{ this }}"]) }}

-- OpenStreetMap hospitals, clinics, health centres and doctors, used only as a sensitivity check
-- for places the public list leaves far from care. Pharmacies, dentists, laboratories and counselling
-- services are left out because they are not where people go for general care.
select
    osm_id,
    facility_name,
    coalesce(amenity, healthcare) as kind,
    operator_type,
    geom,
    st_transform(geom, {{ kenya_srid() }}) as geom_laea
from {{ ref('stg_osm__facilities') }}
where coalesce(amenity, '') in ('hospital', 'clinic', 'doctors')
   or coalesce(healthcare, '') in ('hospital', 'clinic', 'centre', 'dispensary', 'doctor')
