{{ config(materialized='table') }}

with date_spine as (
    select
        day as date_day
    from
        unnest(generate_date_array('2020-01-01', '2030-12-31', interval 1 day)) as day
)

select
    date_day,
    extract(year from date_day) as year,
    extract(quarter from date_day) as quarter,
    extract(month from date_day) as month,
    extract(day from date_day) as day,
    extract(dayofweek from date_day) as day_of_week,
    case when extract(dayofweek from date_day) in (1, 7) then true else false end as is_weekend
from date_spine