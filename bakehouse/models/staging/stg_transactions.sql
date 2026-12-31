with source as (
    select * from {{ source('bronze', 'transactions') }}
),

deduped as (
    select
        transactionID,
        franchiseID,
        dateTime,
        quantity,
        totalPrice,
        _ingested_at,
        _source,
        row_number() over (
            partition by transactionID
            order by _ingested_at desc
        ) as rn
    from source
),

cleaned as (
    select
        transactionID,
        franchiseID,
        cast(dateTime as date) as transaction_date,
        quantity,
        totalPrice,
        _ingested_at,
        _source
    from deduped
    where rn = 1
      and transactionID is not null
      and franchiseID is not null
      and quantity > 0
      and totalPrice >= 0
)

select * from cleaned