with source as (
    select * from {{ source('bronze', 'franchises') }}
),

deduped as (
    select
        franchiseID,
        name as franchiseName,
        city,
        _ingested_at,
        _source,
        row_number() over (
            partition by franchiseID
            order by _ingested_at desc
        ) as rn
    from source
)

select
    franchiseID,
    franchiseName,
    city,
    _ingested_at,
    _source
from deduped
where rn = 1
  and franchiseID is not null