with date_spine as (
    select explode(sequence(
        to_date('2024-05-01'),
        to_date('2024-05-17'),
        interval 1 day
    )) as date
)

select
    date as date_key,
    year(date) as year,
    month(date) as month,
    day(date) as day,
    date_format(date, 'EEEE') as day_name
from date_spine