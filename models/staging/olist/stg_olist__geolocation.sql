/*
    Raw geolocation has ~1M rows: many lat/lng points per zip prefix, exact
    duplicates, and some points that fall outside Brazil. Collapse to one
    representative point per zip prefix (centroid of in-bounds points).
    AVG is used rather than a median so the SQL runs unchanged on BigQuery.
*/
with source as (

    select
        lpad({{ clean_string('geolocation_zip_code_prefix') }}, 5, '0') as zip_code_prefix,
        {{ to_numeric('geolocation_lat') }}                             as latitude,
        {{ to_numeric('geolocation_lng') }}                             as longitude,
        upper({{ clean_string('geolocation_state') }})                  as state
    from {{ source('olist', 'geolocation') }}

),

in_brazil as (

    -- Brazil's bounding box. Drops obvious bad geocodes (e.g. points in Europe).
    select *
    from source
    where latitude  between -33.75 and 5.27
      and longitude between -73.99 and -34.79

)

select
    zip_code_prefix,
    avg(latitude)                                           as latitude,
    avg(longitude)                                          as longitude,
    count(*)                                                as raw_point_count
from in_brazil
group by zip_code_prefix
