{% macro register_kenya_laea() %}
insert into spatial_ref_sys (srid, auth_name, auth_srid, proj4text, srtext)
values ({{ kenya_srid() }}, 'local', {{ kenya_srid() }},
    '+proj=laea +lat_0=0.5 +lon_0=38 +datum=WGS84 +units=m +no_defs',
    'PROJCS["Kenya LAEA",GEOGCS["WGS 84",DATUM["WGS_1984",SPHEROID["WGS 84",6378137,298.257223563]],PRIMEM["Greenwich",0],UNIT["degree",0.0174532925199433]],PROJECTION["Lambert_Azimuthal_Equal_Area"],PARAMETER["latitude_of_center",0.5],PARAMETER["longitude_of_center",38],PARAMETER["false_easting",0],PARAMETER["false_northing",0],UNIT["metre",1]]')
on conflict (srid) do nothing
{% endmacro %}

{% macro kenya_srid() %}990038{% endmacro %}
